"""Exercise the gateway with in-memory HTTP requests and simulated providers."""
import io
import json
import os
import unittest
from unittest.mock import patch
from urllib.error import HTTPError

import main


PAYLOAD = {"subject": "Thermodynamics", "lessonID": "heat", "practiceTopics": ["heat"], "topics": [{"id": "heat", "difficulty": 1}]}
DAILY = {
    "lesson": ("Why does a hot mug warm your hands? Predict which way energy flows before you touch it. "
               "Heat transfers from the warmer mug to your cooler hands by conduction. Cold does not move into the mug. "
               "For example, if the mug loses 50 J and the air takes 10 J, your hands gain 50 J − 10 J = 40 J. "
               "Check the energy budget: 40 J + 10 J equals the original 50 J. "
               "Remember that heat flows from a higher temperature to a lower temperature."),
    "questions": [{"conceptID": "heat", "difficulty": 1, "prompt": "Which unit measures heat?",
                   "choices": ["J", "K", "m", "s"], "correctIndex": 0,
                   "explanation": "Heat is energy transferred and is measured in joules."}],
}


def completion(content):
    return io.BytesIO(json.dumps({"choices": [{"message": {"content": json.dumps(content)},
                                              "finish_reason": "stop"}]}).encode())


class GatewayTests(unittest.TestCase):
    def setUp(self):
        env = patch.dict(os.environ, {"FREE_AI_API_KEY": "provider", "HEATLAB_TOKEN": "family",
                                                 "OPENAI_API_KEY": "other"}, clear=True)
        env.start()
        self.addCleanup(env.stop)
        provider = patch.object(main, "urlopen")
        self.urlopen = provider.start()
        self.addCleanup(provider.stop)
        self.handler = main.Handler.__new__(main.Handler)
        self.handler.path = "/daily"
        body = json.dumps(PAYLOAD).encode()
        self.handler.headers = {"Authorization": "Bearer family", "Content-Length": str(len(body))}
        self.handler.rfile = io.BytesIO(body)
        self.handler.reply = lambda status, data: (status, data)
        main._usage.update(day="", count=0)

    def test_daily(self):
        self.urlopen.return_value = completion(DAILY)
        self.assertEqual(self.handler.do_POST(), (200, DAILY))
        request = self.urlopen.call_args.args[0]
        self.assertEqual(request.full_url, "https://api.free.ai/v1/chat/")
        self.assertEqual(request.get_header("Authorization"), "Bearer provider")
        body = json.loads(request.data)
        self.assertEqual(body["model"], main.FREE_AI_MODEL)
        self.assertEqual(json.loads(body["messages"][1]["content"]), PAYLOAD)

    def raw_completion(self, text):
        return io.BytesIO(json.dumps({"choices": [{"message": {"content": text}, "finish_reason": "stop"}]}).encode())

    def test_fenced_and_prose_wrapped_replies(self):
        wrapped = "Here is the lesson:\n```json\n" + json.dumps(DAILY) + "\n```\nHope this helps."
        self.urlopen.return_value = self.raw_completion(wrapped)
        self.assertEqual(self.handler.do_POST(), (200, DAILY))

    def test_reply_without_json_is_rejected(self):
        self.urlopen.return_value = self.raw_completion("I cannot help with that.")
        self.assertEqual(self.handler.do_POST()[0], 502)

    def test_reply_that_is_not_an_object_is_rejected(self):
        self.urlopen.return_value = self.raw_completion("[1, 2, 3]")
        self.assertEqual(self.handler.do_POST()[0], 502)

    def test_extra_practice(self):
        payload = dict(PAYLOAD, practiceTopics=["heat"] * 3)
        body = json.dumps(payload).encode()
        self.handler.headers["Content-Length"] = str(len(body))
        self.handler.rfile = io.BytesIO(body)
        questions = DAILY["questions"] + [
            dict(DAILY["questions"][0], prompt="A hot spoon touches ice. Where does heat flow?",
                 choices=["To the ice", "To the spoon", "Neither way", "Both ways equally"],
                 explanation="Heat flows from the warmer spoon to the colder ice."),
            dict(DAILY["questions"][0], prompt="How much energy is transferred at 2 W for 3 seconds?",
                 choices=["1 J", "5 J", "6 J", "9 J"], correctIndex=2,
                 explanation="Multiply power by time to get 2 J/s times 3 s, or 6 J."),
        ]
        content = dict(DAILY, questions=questions)
        self.urlopen.return_value = completion(content)
        self.assertEqual(self.handler.do_POST(), (200, content))

    def test_lesson_quality_and_duplicate_prompts(self):
        with self.assertRaises(ValueError):
            self.urlopen.return_value = completion(dict(DAILY, lesson="Too short"))
            main.generate(PAYLOAD)
        repeated = dict(DAILY["questions"][0], prompt="  WHICH unit   measures heat? ")
        self.urlopen.return_value = completion(dict(DAILY, questions=DAILY["questions"] + [repeated] * 2))
        with self.assertRaises(ValueError):
            main.generate(dict(PAYLOAD, practiceTopics=["heat"] * 3))

    def test_daily_generation_limit(self):
        with patch.object(main, "DAILY_LIMIT", 1):
            self.urlopen.return_value = completion(DAILY)
            self.assertEqual(self.handler.do_POST()[0], 200)
            self.handler.rfile = io.BytesIO(json.dumps(PAYLOAD).encode())
            self.assertEqual(self.handler.do_POST(), (429, {"error": "Daily generation limit reached"}))
            self.assertEqual(self.urlopen.call_count, 1)
            # Requests rejected by validation do not use up the day's allowance.
            main._usage.update(day="", count=0)
            body = json.dumps(dict(PAYLOAD, practiceTopics="heat")).encode()
            self.handler.headers["Content-Length"] = str(len(body))
            self.handler.rfile = io.BytesIO(body)
            self.assertEqual(self.handler.do_POST()[0], 400)
            self.assertEqual(main._usage["count"], 0)

    def test_probe(self):
        self.handler.path = "/healthz"
        self.assertEqual(self.handler.do_GET(), (200, {"status": "ok"}))

    def test_health(self):
        self.handler.path = "/health"
        self.urlopen.return_value.__enter__.return_value.status = 200
        self.assertEqual(self.handler.do_GET()[0], 200)
        self.assertEqual(self.urlopen.call_args.args[0].full_url, "https://api.free.ai/v1/models")

    def test_token_rejection(self):
        self.handler.headers["Authorization"] = "Bearer wrong"
        self.assertEqual(self.handler.do_POST()[0], 401)
        self.urlopen.assert_not_called()

    def test_invalid_question(self):
        self.urlopen.return_value = completion(dict(DAILY, questions=[dict(DAILY["questions"][0], correctIndex=4)]))
        self.assertEqual(self.handler.do_POST()[0], 502)

    def test_invalid_subject(self):
        body = json.dumps(dict(PAYLOAD, subject="")).encode()
        self.handler.headers["Content-Length"] = str(len(body))
        self.handler.rfile = io.BytesIO(body)
        self.assertEqual(self.handler.do_POST()[0], 400)
        self.urlopen.assert_not_called()

    def test_empty_choices(self):
        self.urlopen.return_value = io.BytesIO(b'{"choices":[]}')
        self.assertEqual(self.handler.do_POST()[0], 502)

    def test_exhausted_allowance(self):
        self.urlopen.side_effect = HTTPError("https://api.free.ai", 402, "usage", {}, io.BytesIO())
        self.addCleanup(self.urlopen.side_effect.close)
        self.assertEqual(self.handler.do_POST()[0], 429)
        self.urlopen.assert_called_once()

    def test_openai_only(self):
        del os.environ["FREE_AI_API_KEY"]
        result = {"status": "completed", "output": [{"type": "message", "content": [
            {"type": "output_text", "text": json.dumps(DAILY)}]}]}
        self.urlopen.return_value = io.BytesIO(json.dumps(result).encode())
        self.assertEqual(self.handler.do_POST(), (200, DAILY))
        self.assertEqual(self.urlopen.call_args.args[0].full_url, "https://api.openai.com/v1/responses")

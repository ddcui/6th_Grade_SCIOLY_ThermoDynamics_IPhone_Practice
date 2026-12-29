"""Exercise the HTTP gateway with a local listener and a simulated provider."""
import io
import json
import os
import threading
import unittest
from http.client import HTTPConnection
from unittest.mock import patch
from urllib.error import HTTPError, URLError

import main

STUDY = {
    "day": "2026-12-27", "lessonID": "pilot", "practiceTopics": ["pilot"],
    "topics": [{"id": "pilot", "title": "Temperature", "lesson": "Compare particle motion.",
                "correct": 0, "total": 0, "difficulty": 1, "completed": False, "examples": []}],
}
QUESTION = {
    "conceptID": "pilot", "difficulty": 1, "prompt": "Which water sample is warmer?",
    "choices": ["10°C", "20°C", "30°C", "40°C"], "correctIndex": 3,
    "explanation": "40°C is the highest temperature.",
}


def provider_response(question):
    content = {"lesson": "Compare readings on the same temperature scale. For example, 20°C is warmer than 10°C.",
               "questions": [question]}
    message = {"type": "message", "content": [{"type": "output_text", "text": json.dumps(content)}]}
    return io.BytesIO(json.dumps({"status": "completed", "output": [message]}).encode())


class GatewayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = main.ThreadingHTTPServer(("127.0.0.1", 0), main.Handler)
        thread = threading.Thread(target=cls.server.serve_forever)
        thread.start()
        cls.addClassCleanup(cls.server.server_close)
        cls.addClassCleanup(thread.join)
        cls.addClassCleanup(cls.server.shutdown)

    def setUp(self):
        env = patch.dict(os.environ, HEATLAB_TOKEN="family", OPENAI_API_KEY="provider")
        env.start()
        self.addCleanup(env.stop)
        main._usage.update(day="", count=0)
        provider = patch.object(main, "urlopen")
        self.open = provider.start()
        self.addCleanup(provider.stop)

    def call(self, route, expected, body=None, token="family"):
        connection = HTTPConnection(*self.server.server_address, timeout=3)
        headers = {"Authorization": "Bearer " + token} if token else {}
        try:
            if body is None:
                connection.request("GET", route, headers=headers)
            else:
                connection.request("POST", route, json.dumps(body), headers)
            response = connection.getresponse()
            self.assertEqual(response.status, expected)
            return json.load(response)
        finally:
            connection.close()

    def test_probe_and_access(self):
        self.assertEqual(self.call("/healthz", 200, token=None), {"status": "ok"})
        self.call("/health", 401, token=None)
        self.call("/daily", 401, STUDY, token="wrong")
        self.open.assert_not_called()

    def test_connection(self):
        self.open.return_value.__enter__.return_value.status = 200
        self.assertEqual(self.call("/health", 200), {"status": "ready"})
        request = self.open.call_args.args[0]
        self.assertEqual(request.full_url, "https://api.openai.com/v1/models/" + main.quote(main.MODEL, safe=""))
        self.assertEqual(request.get_header("Authorization"), "Bearer provider")
        self.open.side_effect = URLError("offline")
        self.call("/health", 502)

    def test_bad_requests(self):
        for changes in ({"practiceTopics": "p"}, {"practiceTopics": ["unknown"]},
                        {"topics": [{"id": "pilot", "difficulty": 4}]}, {"topics": STUDY["topics"] * 2}):
            self.call("/daily", 400, {**STUDY, **changes})
        self.open.assert_not_called()

    def test_generate(self):
        self.open.return_value = provider_response(QUESTION)
        self.assertEqual(self.call("/daily", 200, STUDY)["questions"], [QUESTION])
        request = self.open.call_args.args[0]
        self.assertEqual(request.full_url, "https://api.openai.com/v1/responses")
        self.assertEqual(request.get_header("Authorization"), "Bearer provider")
        data = json.loads(request.data)
        self.assertEqual(json.loads(data["input"]), STUDY)
        self.assertEqual(data["model"], main.MODEL)
        self.assertFalse(data["store"])
        self.assertTrue(data["text"]["format"]["strict"])

    def test_daily_generation_limit(self):
        with patch.object(main, "DAILY_LIMIT", 2):
            self.open.return_value = provider_response(QUESTION)
            self.call("/daily", 200, STUDY)
            self.open.return_value = provider_response(QUESTION)
            self.call("/daily", 200, STUDY)
            self.assertEqual(self.open.call_count, 2)
            self.call("/daily", 429, STUDY)
            self.assertEqual(self.open.call_count, 2)
            # Requests rejected by validation do not use up the day's allowance.
            main._usage.update(day="", count=0)
            self.call("/daily", 400, {**STUDY, "practiceTopics": "p"})
            self.assertEqual(main._usage["count"], 0)

    def test_failures_and_retry(self):
        self.open.side_effect = [
            HTTPError("url", 429, "usage limited", {}, None), URLError("offline"),
            io.BytesIO(b'{"status":"incomplete"}'),
            provider_response(dict(QUESTION, choices=["a", "A ", "b", "c"])),
            provider_response(dict(QUESTION, correctIndex=4)),
            provider_response(dict(QUESTION, difficulty=2)),
            provider_response(dict(QUESTION, conceptID="other")),
            provider_response(QUESTION),
        ]
        for status in (429, 502, 502, 502, 502, 502, 502, 200):
            self.call("/daily", status, STUDY)

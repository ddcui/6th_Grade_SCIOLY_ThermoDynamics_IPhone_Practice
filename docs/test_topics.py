"""Validates every event catalog in Source/Storage/topics. Run from the repository root:
python3 -B docs/test_topics.py
"""
import json
import pathlib
import sys
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parent.parent
FOLDER = ROOT / "Source" / "Storage" / "topics"
EXPECTED_FILES = 31
MIN_UNITS, MIN_PROBLEMS = 4, 30
MIN_AI, MAX_AI = 95, 105
# Questions adapted from past competition tests keep their own source label.
PAST_TEST_PREFIXES = ("real-", "remote-sensing-uc25-", "anatomy-and-physiology-usc26-")


def check(condition, message, errors):
    if not condition:
        errors.append(message)


def validate(path):
    errors = []
    units = json.loads(path.read_text(encoding="utf-8"))
    check(isinstance(units, list) and units, "must be a non-empty list of units", errors)
    if errors:
        return errors, 0, 0
    concept_ids, card_ids, problem_ids = set(), set(), set()
    answers = Counter()
    problems = 0
    ai_bank = 0
    for unit in units:
        check(unit.get("id") and unit["id"] not in concept_ids, f"duplicate unit id {unit.get('id')}", errors)
        concept_ids.add(unit.get("id"))
        check(unit.get("title") and unit.get("lesson"), f"{unit.get('id')} needs a title and lesson", errors)
        cards = unit.get("cards", [])
        check(cards, f"{unit.get('id')} has no cards", errors)
        for card in cards:
            check(card.get("id") and card["id"] not in card_ids, f"duplicate card id {card.get('id')}", errors)
            card_ids.add(card.get("id"))
            check(card.get("front") and card.get("back"), f"{card.get('id')} needs front and back", errors)
            for problem in card.get("problems", []):
                problems += 1
                pid = problem.get("id")
                check(pid and pid not in problem_ids, f"duplicate problem id {pid}", errors)
                problem_ids.add(pid)
                choices = problem.get("choices", [])
                # Past-test questions may have three to five choices; HeatLab questions have four.
                allowed = (3, 4, 5) if str(pid).startswith(PAST_TEST_PREFIXES) else (4,)
                check(len(choices) in allowed and all(choices), f"{pid} has an invalid number of non-empty choices", errors)
                check(len(set(choices)) == len(choices), f"{pid} has duplicate choices", errors)
                index = problem.get("correctIndex")
                check(isinstance(index, int) and 0 <= index < len(choices), f"{pid} has an invalid correctIndex", errors)
                if isinstance(index, int):
                    answers[index] += 1
                check(problem.get("explanation"), f"{pid} needs an explanation", errors)
                check(problem.get("prompt"), f"{pid} needs a prompt", errors)
                check(problem.get("difficulty") in (1, 2, 3), f"{pid} difficulty must be 1, 2 or 3", errors)
                if str(pid).startswith("ai-bank-"):
                    check(problem.get("source") == "Cloud AI", f"{pid} source must be Cloud AI", errors)
                    ai_bank += 1
                elif str(pid).startswith(PAST_TEST_PREFIXES):
                    check(problem.get("source"), f"{pid} needs a source label", errors)
                else:
                    check(problem.get("source") == "HeatLab", f"{pid} source must be HeatLab", errors)
    check(len(units) >= MIN_UNITS, f"needs at least {MIN_UNITS} units, found {len(units)}", errors)
    check(problems >= MIN_PROBLEMS, f"needs at least {MIN_PROBLEMS} problems, found {problems}", errors)
    check(MIN_AI <= ai_bank <= MAX_AI, f"needs {MIN_AI}-{MAX_AI} AI-generated questions, found {ai_bank}", errors)
    # Avoid a catalog whose correct answers always sit in one position.
    if problems >= 12:
        check(all(answers[i] for i in range(4)), f"correct answers must use positions A to D, found {sorted(answers)}", errors)
    return errors, len(units), problems


def main():
    files = sorted(FOLDER.glob("*.json"))
    failed = 0
    if len(files) != EXPECTED_FILES:
        print(f"Expected {EXPECTED_FILES} event catalogs, found {len(files)}")
        failed += 1
    for path in files:
        errors, units, problems = validate(path)
        if errors:
            failed += 1
            for error in errors:
                print(f"{path.name}: {error}")
    if failed:
        sys.exit(1)
    print(f"Passed {len(files)} event catalogs with {sum(validate(p)[2] for p in files)} problems.")


if __name__ == "__main__":
    main()

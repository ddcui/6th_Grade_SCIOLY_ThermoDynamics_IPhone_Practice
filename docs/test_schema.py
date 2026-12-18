"""Run with python3 docs/test_schema.py from the repository root."""
from pathlib import Path
import sqlite3
import unittest


class SchemaTest(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        self.db.executescript((Path(__file__).parents[1] / "Source" / "Storage" / "schema.sql").read_text())
        self.db.executescript("""
            INSERT INTO concept VALUES ('t','Temperature',1,'Lesson',1);
            INSERT INTO card VALUES ('c','t','Front','Back',1);
            INSERT INTO problem VALUES ('p','c','Prompt','Why','["A","B"]',0,NULL,NULL,NULL,1);
            INSERT INTO problem VALUES ('n','c','Convert','Why',NULL,NULL,32,0.1,'F',1);
            INSERT INTO daily_item VALUES ('2026-12-17',1,'p');
        """)

    def test_retry_preserves_mistake(self):
        self.db.executescript("""
            INSERT INTO attempt VALUES ('2026-12-17',1,1,'1',0,100);
            INSERT INTO attempt VALUES ('2026-12-17',1,2,'0',1,110);
        """)
        for view in ('first_result', 'notebook'):
            self.assertEqual(self.db.execute(
                f'SELECT concept_id,correct FROM {view}').fetchall(), [('t', 0)])

    def test_constraints(self):
        for statement in [
            "INSERT INTO daily_item VALUES ('2026-12-17',2,'p')",
            "INSERT INTO daily_item VALUES ('2026-12-17',4,'n')",
            "INSERT INTO attempt VALUES ('2026-12-17',2,1,'0',1,100)",
            "INSERT INTO review VALUES ('missing','2026-12-18',1)",
            "UPDATE problem SET tolerance=-1 WHERE id='n'",
            "UPDATE problem SET answer=1 WHERE id='p'",
        ]:
            with self.subTest(statement=statement), self.assertRaises(sqlite3.IntegrityError):
                self.db.execute(statement)


if __name__ == '__main__':
    unittest.main()

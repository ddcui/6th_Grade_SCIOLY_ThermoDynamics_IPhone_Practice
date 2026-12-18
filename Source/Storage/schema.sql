-- Reference migration 1. Enable foreign keys on every connection.
PRAGMA foreign_keys = ON;
BEGIN;
CREATE TABLE concept (
  id TEXT PRIMARY KEY NOT NULL,
  title TEXT NOT NULL,
  position INTEGER NOT NULL UNIQUE,
  lesson TEXT NOT NULL,
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1))
);
CREATE TABLE card (
  id TEXT PRIMARY KEY NOT NULL,
  concept_id TEXT NOT NULL REFERENCES concept,
  front TEXT NOT NULL,
  back TEXT NOT NULL,
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1))
);
CREATE TABLE problem (
  id TEXT PRIMARY KEY NOT NULL,
  card_id TEXT NOT NULL REFERENCES card,
  prompt TEXT NOT NULL,
  explanation TEXT NOT NULL,
  choices_json TEXT,
  correct_index INTEGER,
  answer REAL,
  tolerance REAL,
  unit TEXT,
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
  CHECK (
    (choices_json IS NOT NULL AND correct_index IS NOT NULL AND correct_index >= 0
     AND answer IS NULL AND tolerance IS NULL AND unit IS NULL)
    OR (choices_json IS NULL AND correct_index IS NULL AND answer IS NOT NULL
     AND tolerance IS NOT NULL AND tolerance >= 0 AND unit IS NOT NULL)
  )
);
CREATE TABLE lesson_completion (
  concept_id TEXT PRIMARY KEY NOT NULL REFERENCES concept,
  completed_at INTEGER NOT NULL
);
CREATE TABLE review (
  card_id TEXT PRIMARY KEY NOT NULL REFERENCES card,
  due_day TEXT NOT NULL,
  step INTEGER NOT NULL CHECK(step BETWEEN 0 AND 5)
);
CREATE INDEX review_due ON review(due_day);
CREATE TABLE daily_item (
  day TEXT NOT NULL,
  slot INTEGER NOT NULL CHECK(slot BETWEEN 1 AND 3),
  problem_id TEXT NOT NULL REFERENCES problem,
  PRIMARY KEY(day,slot),
  UNIQUE(day,problem_id)
);
CREATE TABLE attempt (
  day TEXT NOT NULL,
  slot INTEGER NOT NULL,
  try_no INTEGER NOT NULL CHECK(try_no >= 1),
  response TEXT NOT NULL,
  correct INTEGER NOT NULL CHECK(correct IN (0,1)),
  submitted_at INTEGER NOT NULL,
  PRIMARY KEY(day,slot,try_no),
  FOREIGN KEY(day,slot) REFERENCES daily_item
);
CREATE VIEW first_result AS
SELECT a.day,a.slot,d.problem_id,c.concept_id,a.correct
FROM attempt a JOIN daily_item d USING(day,slot)
JOIN problem p ON p.id=d.problem_id JOIN card c ON c.id=p.card_id
WHERE a.try_no=1;
CREATE VIEW notebook AS
SELECT * FROM first_result WHERE correct=0;
PRAGMA user_version=1;
COMMIT;

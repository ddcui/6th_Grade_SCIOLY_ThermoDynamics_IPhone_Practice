import Foundation
import SQLite3

public enum StorageError: Error {
    case missingSchema, incompatibleVersion(Int32), invalidStore, sqlite(String)
}

public actor Database {
    private let handle: OpaquePointer
    private let topic: Topic
    private var catalogImported = false

    static func open(topic: Topic = .thermodynamics) throws -> Database {
        let base = try FileManager.default.url(for: .applicationSupportDirectory,
            in: .userDomainMask, appropriateFor: nil, create: true)
        let folder = base.appendingPathComponent("HeatLab", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete],
                                              ofItemAtPath: folder.path)
        #endif
        return try Database(path: folder.appendingPathComponent(topic.databaseName).path, topic: topic)
    }

    #if SWIFT_PACKAGE
    package static func testing(_ path: String, topic: Topic = .thermodynamics) throws -> Database {
        try Database(path: path, topic: topic)
    }
    package func execute(_ sql: String) throws { try Self.execute(handle, sql) }
    #endif
    init(path: String, topic: Topic = .thermodynamics) throws {
        self.topic = topic
        var db: OpaquePointer?
        guard sqlite3_open(path, &db) == SQLITE_OK, let db else {
            let reason = db.map { String(cString: sqlite3_errmsg($0)) } ?? "Cannot open database"
            sqlite3_close(db)
            throw StorageError.sqlite(reason)
        }
        do {
            sqlite3_busy_timeout(db, 3000)
            try Self.execute(db, "PRAGMA foreign_keys = ON")
            guard try Self.integer(db, "PRAGMA foreign_keys") == 1 else {
                throw StorageError.invalidStore
            }
            switch try Self.integer(db, "PRAGMA user_version") {
            case 0:
                #if SWIFT_PACKAGE
                let bundle = Bundle.module
                #else
                let bundle = Bundle.main
                #endif
                guard let file = bundle.url(forResource: "schema", withExtension: "sql")
                else { throw StorageError.missingSchema }
                try Self.execute(db, String(contentsOf: file, encoding: .utf8))
            case 1, 2, 3, 4, 5, 6: break
            case let version: throw StorageError.incompatibleVersion(version)
            }
            // Some version-two installations have daily items but lack the lesson table.
            if try Self.integer(db, "PRAGMA user_version") < 3 {
                try Self.execute(db, """
                    BEGIN IMMEDIATE;
                    CREATE TABLE IF NOT EXISTS daily_lesson (
                        day TEXT PRIMARY KEY NOT NULL,
                        concept_id TEXT NOT NULL REFERENCES concept
                    );
                    CREATE TABLE IF NOT EXISTS problem_metadata (
                        problem_id TEXT PRIMARY KEY REFERENCES problem,
                        difficulty INTEGER NOT NULL CHECK(difficulty BETWEEN 1 AND 3),
                        source TEXT NOT NULL
                    );
                    CREATE TABLE IF NOT EXISTS daily_content (
                        day TEXT PRIMARY KEY REFERENCES daily_lesson,
                        lesson TEXT,
                        finished INTEGER NOT NULL DEFAULT 0 CHECK(finished IN (0,1))
                    );
                    INSERT OR IGNORE INTO daily_content(day,finished)
                        SELECT d.day,1 FROM daily_lesson d JOIN lesson_completion l USING(concept_id)
                        WHERE d.day=date(l.completed_at,'unixepoch','localtime');
                    CREATE TABLE IF NOT EXISTS weekly_test (
                        week TEXT PRIMARY KEY, submitted INTEGER NOT NULL DEFAULT 0 CHECK(submitted IN (0,1))
                    );
                    CREATE TABLE IF NOT EXISTS weekly_item (
                        week TEXT NOT NULL REFERENCES weekly_test,
                        slot INTEGER NOT NULL, problem_id TEXT NOT NULL REFERENCES problem,
                        response INTEGER, PRIMARY KEY(week,slot), UNIQUE(week,problem_id)
                    );
                    PRAGMA user_version=3;
                    COMMIT;
                    """)
            }
            if try Self.integer(db, "PRAGMA user_version") < 4 {
                try Self.execute(db, """
                    BEGIN IMMEDIATE;
                    CREATE TABLE extra_practice (
                        day TEXT NOT NULL REFERENCES daily_lesson,
                        slot INTEGER NOT NULL CHECK(slot BETWEEN 1 AND 2),
                        problem_id TEXT NOT NULL REFERENCES problem,
                        response INTEGER CHECK(response BETWEEN 0 AND 3),
                        PRIMARY KEY(day,slot), UNIQUE(day,problem_id)
                    );
                    PRAGMA user_version=4;
                    COMMIT;
                    """)
            }
            if try Self.integer(db, "PRAGMA user_version") < 5 {
                // Rebuild both sides of the slot foreign key while keeping historical answers.
                try Self.execute(db, """
                    BEGIN IMMEDIATE;
                    DROP VIEW notebook;
                    DROP VIEW first_result;
                    ALTER TABLE daily_item RENAME TO old_daily_item;
                    ALTER TABLE attempt RENAME TO old_attempt;
                    CREATE TABLE daily_item (
                        day TEXT NOT NULL,
                        slot INTEGER NOT NULL CHECK(slot BETWEEN 1 AND 5),
                        problem_id TEXT NOT NULL REFERENCES problem,
                        PRIMARY KEY(day,slot), UNIQUE(day,problem_id)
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
                    INSERT INTO daily_item SELECT * FROM old_daily_item;
                    INSERT INTO attempt SELECT * FROM old_attempt;
                    DROP TABLE old_attempt;
                    DROP TABLE old_daily_item;
                    CREATE VIEW first_result AS
                        SELECT a.day,a.slot,d.problem_id,c.concept_id,a.correct
                        FROM attempt a JOIN daily_item d USING(day,slot)
                        JOIN problem p ON p.id=d.problem_id JOIN card c ON c.id=p.card_id
                        WHERE a.try_no=1;
                    CREATE VIEW notebook AS SELECT * FROM first_result WHERE correct=0;
                    PRAGMA user_version=5;
                    COMMIT;
                    """)
            }
            if try Self.integer(db, "PRAGMA user_version") < 6 {
                try Self.execute(db, """
                    BEGIN IMMEDIATE;
                    CREATE TABLE IF NOT EXISTS study_note (
                        id TEXT PRIMARY KEY NOT NULL,
                        document TEXT NOT NULL,
                        modified REAL NOT NULL
                    );
                    PRAGMA user_version=6;
                    COMMIT;
                    """)
            }
            _ = try Self.integer(db, "SELECT COUNT(*) FROM notebook")
            handle = db
        } catch {
            sqlite3_close(db)
            throw error
        }
    }

    deinit { sqlite3_close(handle) }

    public func conceptCount() throws -> Int {
        Int(try Self.integer(handle, "SELECT COUNT(*) FROM concept WHERE active=1"))
    }


    private static func execute(_ db: OpaquePointer, _ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            throw StorageError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
    }

    private static func integer(_ db: OpaquePointer, _ sql: String) throws -> Int32 {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW else {
            throw StorageError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
        return sqlite3_column_int(statement, 0)
    }
}

extension Database {
    @discardableResult
    private func query(_ sql: String, _ values: [String] = []) throws -> [[String]] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        func failure() -> StorageError { .sqlite(String(cString: sqlite3_errmsg(handle))) }
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else { throw failure() }
        for (index, value) in values.enumerated() {
            guard sqlite3_bind_text(statement, Int32(index + 1), value, -1,
                unsafeBitCast(-1, to: sqlite3_destructor_type.self)) == SQLITE_OK else { throw failure() }
        }
        var rows: [[String]] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_DONE: return rows
            case SQLITE_ROW:
                rows.append((0..<sqlite3_column_count(statement)).map { column in
                    sqlite3_column_text(statement, column).map { String(cString: $0) } ?? ""
                })
            default: throw failure()
            }
        }
    }

    func notes() throws -> [StudyNote] {
        try query("SELECT document FROM study_note ORDER BY modified DESC, rowid DESC").map {
            try JSONDecoder().decode(StudyNote.self, from: Data($0[0].utf8))
        }
    }

    func saveNote(_ note: StudyNote) throws {
        let document = String(decoding: try JSONEncoder().encode(note), as: UTF8.self)
        try query("""
            INSERT INTO study_note(id, document, modified) VALUES (?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET document=excluded.document, modified=excluded.modified
            """, [note.id.uuidString, document, String(Date().timeIntervalSince1970)])
    }

    func deleteNote(_ id: UUID) throws {
        try query("DELETE FROM study_note WHERE id=?", [id.uuidString])
    }

    #if SWIFT_PACKAGE
    package func study(_ action: Action, on date: Date = Date(), expectedDay: String? = nil) throws -> Study {
        try transact(action, on: date, expectedDay: expectedDay)
    }
    #else
    func study(_ action: Action, expectedDay: String? = nil) throws -> Study {
        try transact(action, on: Date(), expectedDay: expectedDay)
    }
    #endif

    private func importCatalog() throws {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let file = bundle.url(forResource: topic.catalog, withExtension: "json",
                                    subdirectory: topic.subdirectory) else {
            throw StorageError.invalidStore
        }
        let concepts = try JSONDecoder().decode([CatalogConcept].self, from: Data(contentsOf: file))
        var conceptIDs = Set<String>()
        var cardIDs = Set<String>()
        var problemIDs = Set<String>()
        for concept in concepts {
            guard !concept.id.isEmpty, conceptIDs.insert(concept.id).inserted,
                  !concept.title.isEmpty, !concept.lesson.isEmpty, !concept.cards.isEmpty else {
                throw StorageError.invalidStore
            }
            try query("""
                INSERT INTO concept(id,title,position,lesson)
                VALUES(?,?,(SELECT COALESCE(MAX(position),0)+1 FROM concept),?)
                ON CONFLICT(id) DO UPDATE SET lesson=excluded.lesson
                WHERE concept.lesson <> excluded.lesson
                """, [concept.id, concept.title, concept.lesson])
            for card in concept.cards {
                guard !card.id.isEmpty, cardIDs.insert(card.id).inserted,
                      !card.front.isEmpty, !card.back.isEmpty else { throw StorageError.invalidStore }
                try query("INSERT INTO card(id,concept_id,front,back) VALUES(?,?,?,?) ON CONFLICT(id) DO NOTHING",
                          [card.id, concept.id, card.front, card.back])
                for problem in card.problems {
                    guard !problem.id.isEmpty, problemIDs.insert(problem.id).inserted,
                          !problem.prompt.isEmpty, !problem.explanation.isEmpty,
                          problem.choices.count >= 2, problem.choices.allSatisfy({ !$0.isEmpty }),
                          Set(problem.choices).count == problem.choices.count,
                          problem.choices.indices.contains(problem.correctIndex) else {
                        throw StorageError.invalidStore
                    }
                    let choices = String(decoding: try JSONEncoder().encode(problem.choices), as: UTF8.self)
                    try query("""
                        INSERT INTO problem(id,card_id,prompt,explanation,choices_json,correct_index)
                        VALUES(?,?,?,?,?,?) ON CONFLICT(id) DO NOTHING
                        """, [problem.id, card.id, problem.prompt, problem.explanation, choices, String(problem.correctIndex)])
                    try query("INSERT OR IGNORE INTO problem_metadata VALUES(?,?,?)", [problem.id, String(problem.difficulty ?? 1), problem.source ?? "HeatLab"])
                }
            }
        }
    }

    private func lessons() throws -> [Lesson] {
        try query("""
            SELECT c.id,c.title,c.lesson,l.concept_id IS NOT NULL,
                   COUNT(f.correct),COALESCE(SUM(f.correct),0)
            FROM concept c LEFT JOIN lesson_completion l ON l.concept_id=c.id
            LEFT JOIN first_result f ON f.concept_id=c.id
            WHERE c.active=1 AND EXISTS (
                SELECT 1 FROM card a JOIN problem p ON p.card_id=a.id
                WHERE a.concept_id=c.id AND a.active=1 AND p.active=1 AND p.choices_json IS NOT NULL
            )
            GROUP BY c.id ORDER BY c.position
            """).map { row in
                Lesson(id: row[0], title: row[1], text: row[2], completed: row[3] == "1",
                       correct: Int(row[5]) ?? 0, total: Int(row[4]) ?? 0)
            }
    }

    private func createPlan(today: String, lessons: [Lesson]) throws -> String {
        if let existing = try query("SELECT concept_id FROM daily_lesson WHERE day=?", [today]).first {
            return existing[0]
        }
        // Existing version-one assignments retain their original lesson and questions.
        let saved = try query("""
            SELECT c.concept_id FROM daily_item d JOIN problem p ON p.id=d.problem_id
            JOIN card c ON c.id=p.card_id WHERE d.day=? ORDER BY d.slot LIMIT 1
            """, [today]).first?.first
        let weak = lessons.filter { $0.total > 0 }.min {
            Double($0.correct) / Double($0.total) < Double($1.correct) / Double($1.total)
        }
        // Rotate by assignment date. Opening a lesson never marks the unit complete.
        let previous = try query("""
            SELECT concept_id, MAX(day) FROM daily_lesson WHERE day < ?
            GROUP BY concept_id ORDER BY MAX(day) DESC
            """, [today])
        let lastAssigned = Dictionary(uniqueKeysWithValues: previous.map { ($0[0], $0[1]) })
        let last = previous.first?.first
        // Alternate the final unfinished unit with a review if it was just assigned.
        let options = lessons.filter { lessons.count == 1 || $0.id != last }
        let next = options.min { lhs, rhs in
            if lhs.completed != rhs.completed { return !lhs.completed }
            return (lastAssigned[lhs.id] ?? "") < (lastAssigned[rhs.id] ?? "")
        }
        guard let target = saved ?? next?.id
        else { throw StorageError.invalidStore }
        try query("INSERT INTO daily_lesson VALUES(?,?)", [today, target])
        if saved != nil {
            try query("INSERT OR IGNORE INTO daily_content(day,finished) SELECT ?,1 FROM lesson_completion WHERE concept_id=? AND date(completed_at,'unixepoch','localtime')=?", [today,target,today])
            return target
        }

        let recent = try query("""
            SELECT c.id FROM lesson_completion l JOIN concept c ON c.id=l.concept_id
            WHERE c.active=1 ORDER BY l.completed_at DESC,c.position DESC LIMIT 1
            """).first?.first
        let eligible = Set(lessons.filter { $0.completed || $0.id == target || $0.total > 0 }.map(\.id))
        // Keep the whole event bank available even when only one lesson has been opened.
        let candidates = try query("""
            SELECT p.id,c.concept_id,COALESCE(m.difficulty,1),MAX(d.day)
            FROM problem p JOIN card c ON c.id=p.card_id JOIN concept t ON t.id=c.concept_id
            LEFT JOIN problem_metadata m ON m.problem_id=p.id
            LEFT JOIN daily_item d ON d.problem_id=p.id AND d.day<?
            WHERE p.active=1 AND c.active=1 AND t.active=1 AND p.choices_json IS NOT NULL AND p.id NOT LIKE 'ai-%'
            GROUP BY p.id ORDER BY MAX(d.day), p.id LIKE 'wb-%' DESC, random()
            """, [today])
        var selected: [[String]] = []
        for preferred in [target, weak?.id ?? recent ?? target, recent ?? target] {
            let remaining = candidates.filter { candidate in !selected.contains { $0[0] == candidate[0] } }
            guard let oldest = remaining.first else { throw StorageError.invalidStore }
            // Exhaust unseen questions before recycling the least recently assigned ones.
            let pool = remaining.prefix { $0[3] == oldest[3] }
            let covered = Set(selected.map { $0[1] })
            let matched = pool.filter { $0[1] == preferred && !covered.contains(preferred) }
            let lesson = lessons.first { $0.id == preferred }
            let level = lesson?.difficulty ?? 1
            let adapted = (lesson?.total ?? 0) >= 3 ? matched.min { a, b in
                abs((Int(a[2]) ?? 1) - level) < abs((Int(b[2]) ?? 1) - level)
            } : matched.first
            let choice = adapted
                ?? pool.first { eligible.contains($0[1]) && !covered.contains($0[1]) }
                ?? pool.first { $0[1] == preferred }
                ?? pool.first { eligible.contains($0[1]) }
                ?? oldest
            selected.append(choice)
        }
        // Mix in two bank questions. Keep the final review slot available for cloud personalization.
        let bank = candidates.filter { candidate in !selected.contains { $0[0] == candidate[0] } }
        guard bank.count >= 2 else { throw StorageError.invalidStore }
        selected.insert(contentsOf: bank.prefix(2), at: 1)
        for (index, row) in selected.enumerated() {
            try query("INSERT INTO daily_item VALUES(?,?,?)", [today, String(index + 1), row[0]])
        }
        return target
    }

    private func transact(_ action: Action, on date: Date = Date(), expectedDay: String? = nil) throws -> Study {
        let calendar = Calendar(identifier: .gregorian)
        func day(_ offset: Int) -> String {
            let d = calendar.date(byAdding: .day, value: offset, to: date) ?? date
            return String(format: "%04d-%02d-%02d", calendar.component(.year, from: d),
                          calendar.component(.month, from: d), calendar.component(.day, from: d))
        }
        let today = day(0)
        let now = String(Int(date.timeIntervalSince1970))
        if let expectedDay, expectedDay != today {
            guard case .load = action else { throw StudyError.staleDay }
        }
        try query("BEGIN IMMEDIATE")
        do {
            if !catalogImported { try importCatalog() }
            if case .reset = action {
                for table in ["study_note", "extra_practice", "weekly_item", "weekly_test", "daily_content", "attempt", "daily_item", "daily_lesson", "review", "lesson_completion"] {
                    try query("DELETE FROM " + table)
                }
                try query("DELETE FROM problem_metadata WHERE problem_id LIKE 'ai-%'")
                try query("DELETE FROM problem WHERE id LIKE 'ai-%'")
            }
            var state = Study()
            state.day = today
            state.subject = topic.title
            state.lessonID = try createPlan(today: today, lessons: lessons())
            if case let .installDaily(request, generated) = action {
                try installDaily(request, generated, today: today, lessonID: state.lessonID)
            }
            let weekStart = Calendar(identifier: .iso8601).dateInterval(of: .weekOfYear, for: date)?.start ?? date
            let week = Self.dayKey(weekStart)
            if case .startWeekly = action { try createWeekly(week: week, lessonID: state.lessonID) }
            state.problems = try query("SELECT problem_id FROM daily_item WHERE day=? ORDER BY slot", [today]).map { $0[0] }
            // Saved three-question assignments stay intact on upgrade.
            guard [3, 5].contains(state.problems.count) else { throw StorageError.invalidStore }
            state.cardCatalog = try query("""
                SELECT c.id,c.concept_id,c.front,c.back FROM card c JOIN concept t ON t.id=c.concept_id
                WHERE c.active=1 AND t.active=1 ORDER BY t.position,c.id
                """).map { Card(id: $0[0], conceptID: $0[1], front: $0[2], back: $0[3]) }
            for row in try query("""
                SELECT p.id,p.card_id,c.concept_id,p.prompt,p.choices_json,p.correct_index,p.explanation,
                       COALESCE(m.difficulty,1),COALESCE(m.source,'HeatLab')
                FROM problem p JOIN card c ON c.id=p.card_id LEFT JOIN problem_metadata m ON m.problem_id=p.id
                WHERE p.choices_json IS NOT NULL
                """) {
                let choices = try JSONDecoder().decode([String].self, from: Data(row[4].utf8))
                guard let answer = Int(row[5]), choices.indices.contains(answer) else { throw StorageError.invalidStore }
                state.problemCatalog[row[0]] = Problem(id: row[0], cardID: row[1], conceptID: row[2],
                    question: row[3], choices: choices, answer: answer, why: row[6], difficulty: Int(row[7]) ?? 1, source: row[8])
            }
            guard state.problems.allSatisfy({ state.problemCatalog[$0] != nil }) else { throw StorageError.invalidStore }
            switch action {
            case .load, .reset, .installDaily, .startWeekly: break
            case .finish:
                try query("INSERT OR IGNORE INTO lesson_completion VALUES(?,?)", [state.lessonID, now])
                try query("INSERT INTO daily_content(day,finished) VALUES(?,1) ON CONFLICT(day) DO UPDATE SET finished=1", [today])
            case let .rate(id, rating):
                guard state.cardCatalog.contains(where: { $0.id == id }), (0...2).contains(rating) else { throw StudyError.invalidRequest }
                let previous = try query("SELECT step FROM review WHERE card_id=?", [id]).first.flatMap { Int($0[0]) } ?? 0
                let step = rating == 2 ? min(previous + 1, 5) : 0
                try query("INSERT OR REPLACE INTO review VALUES(?,?,?)", [id, day([1,1,3,7,14,30][step]), String(step)])
            case let .answer(id, choice, attempt):
                guard let slot = state.problems.firstIndex(of: id), let problem = state.problemCatalog[id],
                      problem.choices.indices.contains(choice), attempt > 0 else { throw StudyError.invalidRequest }
                let history = try query("SELECT response,correct FROM attempt WHERE day=? AND slot=? ORDER BY try_no",
                                        [today, String(slot + 1)])
                if attempt <= history.count {
                    guard history[attempt-1][0] == String(choice) else { throw StudyError.conflict }
                    break
                }
                guard attempt == history.count + 1, history.last?[1] != "1" else { throw StudyError.invalidRequest }
                let hit = problem.answer == choice
                try query("INSERT INTO attempt VALUES(?,?,?,?,?,?)", [today,String(slot+1),String(attempt),String(choice),hit ? "1":"0",now])
                if !hit && attempt == 1 {
                    try query("INSERT INTO review VALUES(?,?,0) ON CONFLICT(card_id) DO UPDATE SET due_day=min(due_day,excluded.due_day),step=0",
                              [problem.cardID, day(1)])
                }
            case let .answerExtra(id, choice):
                guard let problem = state.problemCatalog[id], problem.choices.indices.contains(choice),
                      let saved = try query("SELECT response FROM extra_practice WHERE day=? AND problem_id=?", [today,id]).first
                else { throw StudyError.invalidRequest }
                guard saved[0].isEmpty || saved[0] == String(choice) else { throw StudyError.conflict }
                try query("UPDATE extra_practice SET response=? WHERE day=? AND problem_id=?", [String(choice),today,id])
            case let .answerWeekly(id, choice):
                guard let item = state.problemCatalog[id], item.choices.indices.contains(choice),
                      try query("SELECT 1 FROM weekly_item JOIN weekly_test USING(week) WHERE week=? AND problem_id=? AND submitted=0", [week,id]).count == 1
                else { throw StudyError.invalidRequest }
                try query("UPDATE weekly_item SET response=? WHERE week=? AND problem_id=?", [String(choice),week,id])
            case .submitWeekly:
                guard try query("SELECT 1 FROM weekly_test WHERE week=? AND submitted=0", [week]).count == 1,
                      try query("SELECT 1 FROM weekly_item WHERE week=? AND response IS NULL", [week]).isEmpty
                else { throw StudyError.invalidRequest }
                try query("UPDATE weekly_test SET submitted=1 WHERE week=?", [week])
            }
            state.lessons = try lessons()
            if let content = try query("SELECT lesson,finished FROM daily_content WHERE day=?", [today]).first {
                state.generatedLesson = content[0].isEmpty ? nil : content[0]
                state.dailyFinished = content[1] == "1"
            }
            // Older plans and offline lessons use bundled questions once the lesson is finished.
            if state.dailyFinished, try query("SELECT 1 FROM extra_practice WHERE day=?", [today]).isEmpty {
                let extras = try query("""
                    SELECT p.id FROM problem p JOIN card c ON c.id=p.card_id
                    LEFT JOIN problem_metadata m ON m.problem_id=p.id
                    WHERE c.concept_id=? AND p.active=1 AND c.active=1 AND p.choices_json IS NOT NULL
                      AND p.id NOT LIKE 'ai-%' AND p.id NOT IN (SELECT problem_id FROM daily_item WHERE day=?)
                    ORDER BY ABS(COALESCE(m.difficulty,1)-?),
                             (SELECT MAX(day) FROM extra_practice WHERE problem_id=p.id),p.id LIMIT 2
                    """, [state.lessonID,today,String(state.currentLesson?.difficulty ?? 1)])
                for (index,row) in extras.enumerated() {
                    try query("INSERT INTO extra_practice(day,slot,problem_id) VALUES(?,?,?)", [today,String(index+1),row[0]])
                }
            }
            for row in try query("SELECT problem_id,response FROM extra_practice WHERE day=? ORDER BY slot", [today]) {
                state.extraProblems.append(row[0])
                state.extraResponses[row[0]] = Int(row[1])
            }
            state.weekly = try weekly(week: week)
            state.weeklyHistory = try query("""
                SELECT t.week, SUM(i.response=p.correct_index), COUNT(*) FROM weekly_test t
                JOIN weekly_item i USING(week) JOIN problem p ON p.id=i.problem_id
                WHERE t.submitted=1 GROUP BY t.week ORDER BY t.week DESC
                """).map { WeeklyResult(week: $0[0], correct: Int($0[1]) ?? 0, total: Int($0[2]) ?? 0) }
            state.cards = try query("""
                SELECT c.id FROM card c JOIN concept t ON t.id=c.concept_id
                LEFT JOIN review r ON c.id=r.card_id LEFT JOIN lesson_completion l ON l.concept_id=t.id
                WHERE c.active=1 AND t.active=1 AND
                    (r.due_day<=? OR (r.card_id IS NULL AND (t.id=? OR l.concept_id IS NOT NULL)))
                ORDER BY r.due_day IS NULL,r.due_day,t.position,c.id
                """, [today, state.lessonID]).map { $0[0] }
            for row in try query("SELECT d.problem_id,a.response FROM daily_item d JOIN attempt a USING(day,slot) WHERE day=? ORDER BY a.try_no", [today]) {
                guard let choice = Int(row[1]), let problem = state.problemCatalog[row[0]],
                      problem.choices.indices.contains(choice) else { throw StorageError.invalidStore }
                state.responses[row[0], default: []].append(choice)
            }
            state.mistakes = try query("SELECT problem_id FROM notebook GROUP BY problem_id ORDER BY MAX(day) DESC,problem_id").map { $0[0] }
            let stats = try query("SELECT count(*),coalesce(sum(correct),0) FROM first_result")[0]
            state.total = Int(stats[0]) ?? 0
            state.correct = Int(stats[1]) ?? 0
            try query("COMMIT")
            catalogImported = true
            return state
        } catch {
            _ = try? query("ROLLBACK")
            throw error
        }
    }
}


extension Database {
    private static func dayKey(_ date: Date) -> String {
        let calendar = Calendar(identifier: .gregorian)
        return String(format: "%04d-%02d-%02d", calendar.component(.year, from: date), calendar.component(.month, from: date), calendar.component(.day, from: date))
    }

    private func installDaily(_ request: DailyRequest, _ generated: GeneratedDaily, today: String, lessonID: String) throws {
        try generated.validate(for: request)
        guard request.day == today, request.lessonID == lessonID,
              try query("SELECT 1 FROM daily_content WHERE day=? AND (lesson IS NOT NULL OR finished=1)", [today]).isEmpty,
              try query("SELECT 1 FROM attempt WHERE day=?", [today]).isEmpty else { throw CloudStudyError.alreadyStarted }
        let slot = try query("SELECT d.slot,c.concept_id FROM daily_item d JOIN problem p ON p.id=d.problem_id JOIN card c ON c.id=p.card_id WHERE day=? ORDER BY slot DESC LIMIT 1", [today]).first
        guard let slot, request.practiceTopics == [slot[1], lessonID, lessonID] else {
            throw CloudStudyError.invalidContent
        }
        for (index, question) in generated.questions.enumerated() {
            guard let card = try query("SELECT id FROM card WHERE concept_id=? AND active=1 ORDER BY id LIMIT 1", [question.conceptID]).first?.first
            else { throw CloudStudyError.invalidContent }
            let id = "ai-" + UUID().uuidString
            let choices = String(decoding: try JSONEncoder().encode(question.choices), as: UTF8.self)
            try query("INSERT INTO problem(id,card_id,prompt,explanation,choices_json,correct_index) VALUES(?,?,?,?,?,?)",
                      [id,card,question.prompt,question.explanation,choices,String(question.correctIndex)])
            try query("INSERT INTO problem_metadata VALUES(?,?,?)", [id,String(question.difficulty),"Cloud AI"])
            if index == 0 {
                try query("UPDATE daily_item SET problem_id=? WHERE day=? AND slot=?", [id,today,slot[0]])
            } else {
                try query("INSERT INTO extra_practice(day,slot,problem_id) VALUES(?,?,?)", [today,String(index),id])
            }
        }
        try query("INSERT INTO daily_content(day,lesson) VALUES(?,?) ON CONFLICT(day) DO UPDATE SET lesson=excluded.lesson", [today,generated.lesson])
    }

    private func createWeekly(week: String, lessonID: String) throws {
        guard try query("SELECT 1 FROM weekly_test WHERE week=?", [week]).isEmpty else { return }
        let allTopics = try lessons()
        var topics = allTopics.filter { $0.completed || $0.id == lessonID || $0.total > 0 }
        let rows = try query("""
            SELECT p.id,c.concept_id,COALESCE(m.difficulty,1),COALESCE(m.source,'HeatLab') FROM problem p
            JOIN card c ON c.id=p.card_id LEFT JOIN problem_metadata m ON m.problem_id=p.id
            WHERE p.active=1 AND c.active=1 AND p.choices_json IS NOT NULL AND p.id NOT LIKE 'ai-%'
            ORDER BY (SELECT MAX(i.week) FROM weekly_item i WHERE i.problem_id=p.id),
                     CASE WHEN p.id LIKE 'sample-%' THEN 0 ELSE 1 END,p.id
            """)
        // A new event has one started unit (9 questions), so widen to every unit when short of ten.
        if rows.filter({ row in topics.contains { $0.id == row[1] } }).count < 10 { topics = allTopics }
        var pools = topics.map { topic in
            rows.filter { $0[1] == topic.id }.sorted { a,b in
                let distanceA = abs((Int(a[2]) ?? 1) - topic.difficulty)
                let distanceB = abs((Int(b[2]) ?? 1) - topic.difficulty)
                if distanceA != distanceB { return distanceA < distanceB }
                return false
            }
        }
        var selected: [String] = []
        while selected.count < 10 && pools.contains(where: { !$0.isEmpty }) {
            for index in pools.indices where !pools[index].isEmpty && selected.count < 10 {
                selected.append(pools[index].removeFirst()[0])
            }
        }
        guard !selected.isEmpty else { throw StorageError.invalidStore }
        try query("INSERT INTO weekly_test(week) VALUES(?)", [week])
        for (index,id) in selected.enumerated() {
            try query("INSERT INTO weekly_item(week,slot,problem_id) VALUES(?,?,?)", [week,String(index+1),id])
        }
    }

    private func weekly(week: String) throws -> WeeklyTest? {
        guard let header = try query("SELECT submitted FROM weekly_test WHERE week=?", [week]).first else { return nil }
        let rows = try query("SELECT i.problem_id,i.response,p.correct_index FROM weekly_item i JOIN problem p ON p.id=i.problem_id WHERE week=? ORDER BY slot", [week])
        let answers = Dictionary(uniqueKeysWithValues: rows.compactMap { row in Int(row[1]).map { (row[0],$0) } })
        return WeeklyTest(week: week, problems: rows.map { $0[0] }, responses: answers, submitted: header[0] == "1", score: rows.filter { !$0[1].isEmpty && $0[1] == $0[2] }.count)
    }
}

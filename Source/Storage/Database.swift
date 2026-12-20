import Foundation
import SQLite3

public enum StorageError: Error {
    case missingSchema, incompatibleVersion(Int32), invalidStore, sqlite(String)
}

public actor Database {
    private let handle: OpaquePointer
    private var catalogImported = false

    static func open() throws -> Database {
        let base = try FileManager.default.url(for: .applicationSupportDirectory,
            in: .userDomainMask, appropriateFor: nil, create: true)
        let folder = base.appendingPathComponent("HeatLab", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete],
                                              ofItemAtPath: folder.path)
        #endif
        return try Database(path: folder.appendingPathComponent("study.sqlite").path)
    }

    #if SWIFT_PACKAGE
    package static func testing(_ path: String) throws -> Database { try Database(path: path) }
    package func execute(_ sql: String) throws { try Self.execute(handle, sql) }
    #endif
    init(path: String) throws {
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
            case 1, 2: break
            case let version: throw StorageError.incompatibleVersion(version)
            }
            if try Self.integer(db, "PRAGMA user_version") == 1 {
                try Self.execute(db, """
                    BEGIN IMMEDIATE;
                    CREATE TABLE IF NOT EXISTS daily_lesson (
                        day TEXT PRIMARY KEY NOT NULL,
                        concept_id TEXT NOT NULL REFERENCES concept
                    );
                    PRAGMA user_version=2;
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
        guard let file = bundle.url(forResource: "catalog", withExtension: "json") else {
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
                ON CONFLICT(id) DO NOTHING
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
        guard let target = saved ?? lessons.first(where: { !$0.completed })?.id ?? weak?.id ?? lessons.first?.id
        else { throw StorageError.invalidStore }
        try query("INSERT INTO daily_lesson VALUES(?,?)", [today, target])
        if saved != nil { return target }

        let recent = try query("""
            SELECT c.id FROM lesson_completion l JOIN concept c ON c.id=l.concept_id
            WHERE c.active=1 ORDER BY l.completed_at DESC,c.position DESC LIMIT 1
            """).first?.first
        let eligible = Set(lessons.filter { $0.completed || $0.id == target || $0.total > 0 }.map(\.id))
        let candidates = try query("""
            SELECT p.id,c.concept_id
            FROM problem p JOIN card c ON c.id=p.card_id JOIN concept t ON t.id=c.concept_id
            LEFT JOIN daily_item d ON d.problem_id=p.id AND d.day<?
            WHERE p.active=1 AND c.active=1 AND t.active=1 AND p.choices_json IS NOT NULL
            GROUP BY p.id ORDER BY MAX(d.day),p.id
            """, [today]).filter { eligible.contains($0[1]) }
        var selected: [[String]] = []
        // New lesson, weak area, then an older topic. Prefer unused questions within each area.
        for preferred in [target, weak?.id ?? recent ?? target, recent ?? target] {
            let remaining = candidates.filter { candidate in !selected.contains { $0[0] == candidate[0] } }
            let covered = Set(selected.map { $0[1] })
            let older = remaining.first { !covered.contains($0[1]) }
            let choice = remaining.first { $0[1] == preferred && !covered.contains(preferred) }
                ?? older ?? remaining.first { $0[1] == preferred } ?? remaining.first
            guard let choice else { throw StorageError.invalidStore }
            selected.append(choice)
        }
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
                for table in ["attempt", "daily_item", "daily_lesson", "review", "lesson_completion"] {
                    try query("DELETE FROM " + table)
                }
            }
            var state = Study()
            state.day = today
            state.lessonID = try createPlan(today: today, lessons: lessons())
            state.problems = try query("SELECT problem_id FROM daily_item WHERE day=? ORDER BY slot", [today]).map { $0[0] }
            guard state.problems.count == 3 else { throw StorageError.invalidStore }
            state.cardCatalog = try query("""
                SELECT c.id,c.concept_id,c.front,c.back FROM card c JOIN concept t ON t.id=c.concept_id
                WHERE c.active=1 AND t.active=1 ORDER BY t.position,c.id
                """).map { Card(id: $0[0], conceptID: $0[1], front: $0[2], back: $0[3]) }
            for row in try query("""
                SELECT p.id,p.card_id,c.concept_id,p.prompt,p.choices_json,p.correct_index,p.explanation
                FROM problem p JOIN card c ON c.id=p.card_id WHERE p.choices_json IS NOT NULL
                """) {
                let choices = try JSONDecoder().decode([String].self, from: Data(row[4].utf8))
                guard let answer = Int(row[5]), choices.indices.contains(answer) else { throw StorageError.invalidStore }
                state.problemCatalog[row[0]] = Problem(id: row[0], cardID: row[1], conceptID: row[2],
                    question: row[3], choices: choices, answer: answer, why: row[6])
            }
            guard state.problems.allSatisfy({ state.problemCatalog[$0] != nil }) else { throw StorageError.invalidStore }
            switch action {
            case .load, .reset: break
            case .finish:
                try query("INSERT OR IGNORE INTO lesson_completion VALUES(?,?)", [state.lessonID, now])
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
            }
            state.lessons = try lessons()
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

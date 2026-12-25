import Foundation
import SQLite3

public enum StorageError: Error {
    case missingSchema, incompatibleVersion(Int32), invalidStore, sqlite(String)
}

public actor Database {
    private let handle: OpaquePointer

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
                try Self.execute(db, Self.migrationToVersion2)
            case 1:
                try Self.execute(db, Self.migrationToVersion2)
            case 2: break
            case let version: throw StorageError.incompatibleVersion(version)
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

    /// Migration 2: test corrections written by the learner and graded by the AI proxy.
    static let migrationToVersion2 = """
    BEGIN;
    CREATE TABLE correction (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      problem_id TEXT NOT NULL REFERENCES problem,
      response TEXT NOT NULL,
      verdict TEXT NOT NULL CHECK(verdict IN ('correct','partial','incorrect')),
      feedback TEXT NOT NULL,
      submitted_at INTEGER NOT NULL
    );
    CREATE INDEX correction_problem ON correction(problem_id, id);
    PRAGMA user_version=2;
    COMMIT;
    """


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

    /// Stores one graded test correction for a problem in the learner's notebook.
    func recordCorrection(problem index: Int, response: String, verdict: String, feedback: String, on date: Date = Date()) throws {
        try query("BEGIN IMMEDIATE")
        do {
            let known = try query("SELECT 1 FROM notebook WHERE problem_id=?", ["heat-\(index)"])
            guard !known.isEmpty else { throw StudyError.invalidRequest }
            try query("INSERT INTO correction(problem_id,response,verdict,feedback,submitted_at) VALUES(?,?,?,?,?)",
                      ["heat-\(index)", response, verdict, feedback, String(Int(date.timeIntervalSince1970))])
            try query("COMMIT")
        } catch {
            _ = try? query("ROLLBACK")
            throw error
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
            if try query("SELECT id FROM concept WHERE id='pilot'").isEmpty {
                try query("INSERT INTO concept(id,title,position,lesson) VALUES('pilot','Temperature and thermal energy',(SELECT COALESCE(MAX(position),0)+1 FROM concept),?)", [lesson])
            }
            // Append newly bundled questions to existing stores without changing saved IDs.
            let existing = Set(try query("SELECT id FROM problem").map { $0[0] })
            for (i, item) in deck.enumerated() where !existing.contains("heat-\(i)") {
                let id = "heat-\(i)"
                try query("INSERT INTO card(id,concept_id,front,back) VALUES(?,'pilot',?,?)", [id,item.front,item.back])
                let choices = String(decoding: try JSONEncoder().encode(item.choices), as: UTF8.self)
                try query("INSERT INTO problem(id,card_id,prompt,explanation,choices_json,correct_index) VALUES(?,?,?,?,?,?)",
                          [id,id,item.question,item.why,choices,String(item.answer)])
            }
            if case .reset = action {
                for table in ["correction", "attempt", "daily_item", "review", "lesson_completion"] {
                    try query("DELETE FROM " + table)
                }
            }
            if try query("SELECT slot FROM daily_item WHERE day=?", [today]).isEmpty {
                try query("""
                    INSERT INTO daily_item(day,slot,problem_id)
                    SELECT ?,row_number() OVER (ORDER BY MAX(d.day),CAST(substr(p.id,6) AS INTEGER)),p.id
                    FROM problem p JOIN card c ON c.id=p.card_id LEFT JOIN daily_item d ON d.problem_id=p.id
                    WHERE c.concept_id='pilot' AND p.active=1 GROUP BY p.id ORDER BY MAX(d.day),CAST(substr(p.id,6) AS INTEGER) LIMIT 3
                    """, [today])
            }
            var state = Study()
            state.day = today
            func index(_ id: String) throws -> Int {
                guard let i = Int(id.dropFirst(5)), deck.indices.contains(i), id == "heat-\(i)" else { throw StorageError.invalidStore }
                return i
            }
            state.problems = try query("SELECT problem_id FROM daily_item WHERE day=? ORDER BY slot",[today]).map { try index($0[0]) }
            guard state.problems.count == 3 else { throw StorageError.invalidStore }
            switch action {
            case .load, .reset: break
            case .finish:
                try query("INSERT OR IGNORE INTO lesson_completion VALUES('pilot',?)",[now])
            case let .rate(i, rating):
                guard deck.indices.contains(i), (0...2).contains(rating) else { throw StudyError.invalidRequest }
                let id = "heat-\(i)"
                let previous = try query("SELECT step FROM review WHERE card_id=?", [id]).first.flatMap { Int($0[0]) } ?? 0
                let step = rating == 2 ? min(previous + 1, 5) : 0
                try query("INSERT OR REPLACE INTO review VALUES(?,?,?)",[id,day([1,1,3,7,14,30][step]),String(step)])
            case let .answer(i, choice, attempt):
                guard let slot = state.problems.firstIndex(of: i), deck[i].choices.indices.contains(choice), attempt > 0 else { throw StudyError.invalidRequest }
                let history = try query("SELECT response,correct FROM attempt WHERE day=? AND slot=? ORDER BY try_no",
                                        [today, String(slot+1)])
                if attempt <= history.count {
                    guard history[attempt-1][0] == String(choice) else { throw StudyError.conflict }
                    break
                }
                guard attempt == history.count + 1, history.last?[1] != "1" else { throw StudyError.invalidRequest }
                let hit = deck[i].answer == choice
                try query("INSERT INTO attempt VALUES(?,?,?,?,?,?)",[today,String(slot+1),String(attempt),String(choice),hit ? "1":"0",now])
                if !hit && attempt == 1 {
                    try query("INSERT INTO review VALUES(?,?,0) ON CONFLICT(card_id) DO UPDATE SET due_day=min(due_day,excluded.due_day),step=0",["heat-\(i)",day(1)])
                }
            }
            state.completed = try !query("SELECT 1 FROM lesson_completion WHERE concept_id='pilot'").isEmpty
            // Overdue cards first; unseen cards only after the concept's lesson is complete.
            state.cards = try query("""
                SELECT c.id FROM card c LEFT JOIN review r ON c.id=r.card_id
                WHERE c.concept_id='pilot' AND (r.due_day<=?
                  OR (r.due_day IS NULL AND EXISTS(SELECT 1 FROM lesson_completion l WHERE l.concept_id='pilot')))
                ORDER BY r.due_day IS NULL,r.due_day,c.id
                """,[today]).map { try index($0[0]) }
            for row in try query("SELECT d.problem_id,a.response FROM daily_item d JOIN attempt a USING(day,slot) WHERE day=? ORDER BY a.try_no",[today]) {
                let problemIndex = try index(row[0])
                guard let choice = Int(row[1]), deck[problemIndex].choices.indices.contains(choice) else { throw StorageError.invalidStore }
                state.responses[problemIndex, default: []].append(choice)
            }
            state.mistakes = try query("SELECT problem_id FROM notebook WHERE concept_id='pilot' GROUP BY problem_id ORDER BY MAX(day) DESC").map { try index($0[0]) }
            for row in try query("SELECT problem_id,response,verdict,feedback FROM correction ORDER BY id") {
                state.corrections[try index(row[0])] = Correction(response: row[1], verdict: row[2], feedback: row[3])
            }
            let stats = try query("SELECT count(*),coalesce(sum(correct),0) FROM first_result WHERE concept_id='pilot'")[0]
            state.total = Int(stats[0]) ?? 0
            state.correct = Int(stats[1]) ?? 0
            try query("COMMIT")
            return state
        } catch {
            _ = try? query("ROLLBACK")
            throw error
        }
    }
}

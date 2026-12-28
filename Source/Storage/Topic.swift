import Foundation

/// One Science Olympiad event with its own catalog and its own SQLite study store.
/// Thermodynamics keeps the original files so existing progress is unchanged.
public struct Topic: Sendable, Hashable, Identifiable {
    public let id: String
    public let title: String
    /// Base name of the bundled catalog JSON file.
    public let catalog: String
    /// Bundle subdirectory holding the catalog, or nil for the bundle root.
    public let subdirectory: String?
    /// File name of the SQLite database inside Application Support/HeatLab.
    public let databaseName: String

    public init(id: String, title: String, catalog: String, subdirectory: String?, databaseName: String) {
        self.id = id
        self.title = title
        self.catalog = catalog
        self.subdirectory = subdirectory
        self.databaseName = databaseName
    }

    public static let thermodynamics = Topic(id: "thermodynamics", title: "Thermodynamics",
                                             catalog: "catalog", subdirectory: nil, databaseName: "study.sqlite")

    /// Event topics read from Source/Storage/topics/<slug>.json, one file per event for both divisions.
    public static func event(_ title: String) -> Topic {
        let slug = slug(for: title)
        if slug == thermodynamics.id { return thermodynamics }
        return Topic(id: slug, title: title, catalog: slug, subdirectory: "topics", databaseName: "\(slug).sqlite")
    }

    static func slug(for title: String) -> String {
        title.lowercased().replacingOccurrences(of: " ", with: "-")
    }
}

// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HeatLabStorage",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "HeatLabStorage", targets: ["HeatLabStorage"])],
    targets: [
        .target(name: "HeatLabStorage", path: "Source/Storage",
                resources: [.copy("schema.sql"), .copy("catalog.json"), .copy("topics")], linkerSettings: [.linkedLibrary("sqlite3")]),
        .executableTarget(name: "StorageChecks", dependencies: ["HeatLabStorage"], path: "Tests")
    ]
)

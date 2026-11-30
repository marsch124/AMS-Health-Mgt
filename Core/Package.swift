// swift-tools-version: 5.9
// The rules of AMS Health Mgt: what a record is, how two copies of the file become one, how a Swedish
// lab value is read, when a vaccine dose is due, and the published formulas (SCORE2, Life's Essential 8,
// PhenoAge). No screens here, so `swift test --package-path Core` runs anywhere in seconds.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented people.
import PackageDescription

let package = Package(
    name: "HealthCore",
    defaultLocalization: "sv",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "HealthCore", targets: ["HealthCore"])],
    targets: [
        .target(name: "HealthCore", resources: [.process("Resources")]),
        .testTarget(name: "HealthCoreTests", dependencies: ["HealthCore"], resources: [.copy("Fixtures")]),
    ]
)

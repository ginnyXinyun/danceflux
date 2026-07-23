// swift-tools-version: 6.0
// The core analysis engine ("backend") for Danceflux — a headless, Xcode-free Swift Package.
import PackageDescription

let package = Package(
    name: "DancefluxCore",
    platforms: [
        // Vision + AVFoundation live on both platforms; macOS lets us build/test headless (no simulator).
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(name: "DancefluxCore", targets: ["DancefluxCore"]),
    ],
    targets: [
        .target(
            name: "DancefluxCore",
            resources: [
                // Loaded at runtime via Bundle.module (see PhraseBank).
                .process("Resources"),
            ],
            swiftSettings: [
                // Keep the analysis engine in Swift 5 language mode for now; the pipeline is
                // mostly pure value types and we don't want strict-concurrency noise blocking builds.
                .swiftLanguageMode(.v5),
            ]
        ),
        .testTarget(
            name: "DancefluxCoreTests",
            dependencies: ["DancefluxCore"],
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)

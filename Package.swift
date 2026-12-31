// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PlanetEarth",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "AtlasCore", targets: ["AtlasCore"]),
        .executable(name: "PlanetEarth", targets: ["PlanetEarthApp"])
    ],
    dependencies: [],
    targets: [
        .target(
            name: "AtlasCore",
            dependencies: [],
            path: "Sources/AtlasCore",
            resources: [
                .copy("Resources")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .executableTarget(
            name: "PlanetEarthApp",
            dependencies: ["AtlasCore"],
            path: "Sources/PlanetEarthApp",
            resources: [
                .copy("Rendering/GlobeShaders.metal")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "AtlasCoreTests",
            dependencies: ["AtlasCore"],
            path: "Tests/AtlasCoreTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)

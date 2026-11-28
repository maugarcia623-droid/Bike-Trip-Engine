// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CadenceMap",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
    ],
    products: [
        .library(
            name: "CadenceMap",
            targets: ["CadenceMap"]
        ),
    ],
    dependencies: [
        .package(path: "../CadenceCore"),
        .package(path: "../CadenceServices"),
        .package(url: "https://github.com/maplibre/maplibre-gl-native-distribution", from: "6.0.0"),
    ],
    targets: [
        .target(
            name: "CadenceMap",
            dependencies: [
                .product(name: "CadenceCore", package: "CadenceCore"),
                .product(name: "CadenceServices", package: "CadenceServices"),
                .product(
                    name: "MapLibre",
                    package: "maplibre-gl-native-distribution",
                    condition: .when(platforms: [.iOS])
                ),
            ],
            resources: [
                .process("Resources"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "CadenceMapTests",
            dependencies: [
                "CadenceMap",
                .product(name: "CadenceCore", package: "CadenceCore"),
                .product(name: "CadenceServices", package: "CadenceServices"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
    ]
)

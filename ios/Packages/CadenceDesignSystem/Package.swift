// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CadenceDesignSystem",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
    ],
    products: [
        .library(
            name: "CadenceDesignSystem",
            targets: ["CadenceDesignSystem"]
        ),
    ],
    dependencies: [
        .package(path: "../CadenceCore"),
    ],
    targets: [
        .target(
            name: "CadenceDesignSystem",
            dependencies: [
                .product(name: "CadenceCore", package: "CadenceCore"),
            ],
            resources: [
                .process("Resources"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "CadenceDesignSystemTests",
            dependencies: [
                "CadenceDesignSystem",
                .product(name: "CadenceCore", package: "CadenceCore"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
    ]
)

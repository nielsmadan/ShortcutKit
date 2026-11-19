// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "ShortcutKit",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(name: "ShortcutKit", targets: ["ShortcutKit"]),
        .library(name: "ShortcutKitUI", targets: ["ShortcutKitUI"]),
        .library(name: "ShortcutKitGlobal", targets: ["ShortcutKitGlobal"]),
        .library(name: "ShortcutKitCommands", targets: ["ShortcutKitCommands"]),
    ],
    dependencies: [
        .package(url: "https://github.com/nielsmadan/ShortcutField", from: "2.5.0"),
        .package(url: "https://github.com/LebJe/TOMLKit", from: "0.6.0"),
        .package(url: "https://github.com/akira-toriyama/swift-toml-edit", exact: "3.0.1"),
        // Enables `swift package generate-documentation`; not linked into the libraries.
        .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.0.0"),
    ],
    targets: [
        .target(
            name: "ShortcutKit",
            dependencies: [
                .product(name: "ShortcutField", package: "ShortcutField"),
                .product(name: "TOMLKit", package: "TOMLKit"),
                .product(name: "Toml", package: "swift-toml-edit"),
            ]
        ),
        .target(
            name: "ShortcutKitUI",
            dependencies: [
                "ShortcutKit",
                .product(name: "ShortcutField", package: "ShortcutField"),
            ],
            resources: [.process("Resources")]
        ),
        .target(
            name: "ShortcutKitGlobal",
            dependencies: ["ShortcutKit"],
            linkerSettings: [.linkedFramework("Carbon")]
        ),
        .target(
            name: "ShortcutKitCommands",
            dependencies: [
                "ShortcutKit",
                .product(name: "ShortcutField", package: "ShortcutField"),
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "ShortcutKitCommandsTests",
            dependencies: ["ShortcutKitCommands", "ShortcutKit"]
        ),
        .testTarget(
            name: "ShortcutKitTests",
            dependencies: ["ShortcutKit"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "ShortcutKitUITests",
            dependencies: ["ShortcutKitUI", "ShortcutKit"],
            path: "Tests/ShortcutKitUITests"
        ),
        .testTarget(name: "ShortcutKitGlobalTests", dependencies: ["ShortcutKitGlobal"]),
    ]
)

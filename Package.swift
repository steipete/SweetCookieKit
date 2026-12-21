// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "SweetCookieKit",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(
            name: "SweetCookieKit",
            targets: ["SweetCookieKit"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-docc-plugin.git", from: "1.5.0"),
    ],
    targets: [
        .target(
            name: "SweetCookieKit",
            resources: [
                .process("Documentation.docc"),
            ],
            linkerSettings: [
                .linkedLibrary("sqlite3"),
            ]
        ),
        .testTarget(
            name: "SweetCookieKitTests",
            dependencies: ["SweetCookieKit"]
        ),
    ]
)

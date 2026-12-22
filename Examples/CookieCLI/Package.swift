// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SweetCookieCLI",
    platforms: [
        .macOS(.v13),
    ],
    dependencies: [
        .package(name: "SweetCookieKit", path: "../.."),
    ],
    targets: [
        .executableTarget(
            name: "SweetCookieCLI",
            dependencies: [
                .product(name: "SweetCookieKit", package: "SweetCookieKit"),
            ],
            linkerSettings: [
                .linkedLibrary("sqlite3"),
            ]),
        .testTarget(name: "SweetCookieCLITests", dependencies: ["SweetCookieCLI"]),
    ])

// swift-tools-version: 6.0
import PackageDescription

// AdigaCupertino: Apple-style widgets for Adiga (E20-S3). A separate package in this repository, built on the Adiga
// package one level up. Build it with `swift build` inside Packages/AdigaCupertino.
let package = Package(
    name: "AdigaCupertino",
    platforms: [.macOS("15")],
    products: [
        .library(name: "AdigaCupertino", targets: ["AdigaCupertino"]),
    ],
    dependencies: [
        .package(path: "../.."),
        // The same revision the Adiga package pins, so both packages resolve one Swift Testing.
        .package(url: "https://github.com/swiftlang/swift-testing.git",
                 revision: "288a2328ff846444543d58054a9dec00b1a91efc"),
    ],
    targets: [
        .target(
            name: "AdigaCupertino",
            dependencies: [.product(name: "Adiga", package: "AdigaUI")]
        ),
        .testTarget(
            name: "AdigaCupertinoTests",
            dependencies: [
                "AdigaCupertino",
                .product(name: "AdigaTesting", package: "AdigaUI"),
                .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
            ]
        ),
    ]
)

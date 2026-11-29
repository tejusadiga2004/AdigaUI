// swift-tools-version: 6.0
import PackageDescription

// AdigaGallery: a sample app that shows the core, Material and Cupertino widgets together (E21-S2-T4).
// A separate package, so it can depend on AdigaMaterial and AdigaCupertino, which themselves depend on the Adiga
// package. Build and run it with `swift run GalleryApp` inside Packages/AdigaGallery.
let package = Package(
    name: "AdigaGallery",
    platforms: [.macOS("15")],
    dependencies: [
        .package(path: "../.."),
        .package(path: "../AdigaMaterial"),
        .package(path: "../AdigaCupertino"),
    ],
    targets: [
        .executableTarget(
            name: "GalleryApp",
            dependencies: [
                .product(name: "Adiga", package: "AdigaUI"),
                .product(name: "AdigaFramework", package: "AdigaUI"),
                .product(name: "AdigaFoundation", package: "AdigaUI"),
                .product(name: "AdigaPlatform", package: "AdigaUI"),
                .product(name: "AdigaSkia", package: "AdigaUI"),
                .product(name: "AdigaMacOS", package: "AdigaUI"),
                .product(name: "AdigaMaterial", package: "AdigaMaterial"),
                .product(name: "AdigaCupertino", package: "AdigaCupertino"),
            ]
        ),
    ]
)

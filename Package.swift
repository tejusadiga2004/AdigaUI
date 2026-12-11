// swift-tools-version: 6.0
// Adiga UI framework.
// Module layout follows Adiga-Design.md §3. Only the M0 modules are present;
// AdigaText, AdigaFramework, AdigaWidgets, AdigaSkia and the embedders arrive in later milestones.
//
// Dependencies are the open-source Swift packages, pinned to the swift-6.4.3-RELEASE commits
// (toolchain 6.4.x). Bump the revisions together with the toolchain.

import PackageDescription

let package = Package(
    name: "Adiga",
    platforms: [
        // Apple platforms use the SDK Foundation; FoundationEssentials (open-source swift-foundation) is used on Linux and Windows only.
        .macOS("15")
    ],
    products: [
        .library(name: "AdigaFoundation", targets: ["AdigaFoundation"]),
        .library(name: "AdigaGraphics", targets: ["AdigaGraphics"]),
        .library(name: "AdigaRenderer", targets: ["AdigaRenderer"]),
        .library(name: "AdigaSoftware", targets: ["AdigaSoftware"]),
        .library(name: "AdigaPlatform", targets: ["AdigaPlatform"]),
        .library(name: "AdigaTesting", targets: ["AdigaTesting"]),
        .library(name: "AdigaFramework", targets: ["AdigaFramework"]),
        .library(name: "AdigaSkia", targets: ["AdigaSkia"]),
        .library(name: "AdigaWayland", targets: ["AdigaWayland"]),
        .library(name: "AdigaMacOS", targets: ["AdigaMacOS"]),
        .library(name: "Adiga", targets: ["Adiga"]),
        .executable(name: "Counter", targets: ["CounterApp"]),
        .executable(name: "ScrollDemo", targets: ["ScrollDemoApp"]),
        .executable(name: "InputDemo", targets: ["InputDemoApp"]),
        .executable(name: "TextDemo", targets: ["TextDemoApp"]),
        .executable(name: "TodoDemo", targets: ["TodoDemoApp"]),
        .executable(name: "MultiWindowDemo", targets: ["MultiWindowDemoApp"]),
        .executable(name: "NativeLayerDemo", targets: ["NativeLayerDemoApp"]),
        .executable(name: "adiga", targets: ["AdigaCLI"]),
    ],
    dependencies: [
        // Open-source Swift Foundation: FoundationEssentials (Data, URL, FileManager, Date, ProcessInfo).
        .package(
            url: "https://github.com/swiftlang/swift-foundation.git",
            revision: "5fa10afe2b806f979c8a888e8bdeef0b321bf33c"),
        // Open-source Swift Testing: test framework used by every test target.
        .package(
            url: "https://github.com/swiftlang/swift-testing.git",
            revision: "ba0861fb203553caf2e21dd0479d2c0169307021"),
        // Command-line DocC builds: `swift package generate-documentation` (E21-S2-T1). Build-time only, not linked.
        .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.4.0"),
    ],
    targets: [
        // Prebuilt Skia m144 (JetBrains skia-pack), packaged as a static-library artifact bundle.
        // Apple platforms only for now; see ThirdParty/skia/README.md for provenance.
        .binaryTarget(name: "CSkiaBinary", path: "ThirdParty/skia/CSkiaBinary.artifactbundle"),
        .target(
            name: "CSkia",
            dependencies: [.target(name: "CSkiaBinary", condition: .when(platforms: [.macOS]))],
            path: "Sources/CSkia",
            // ADIGA_SKIA_ENABLED turns on the Skia code in the shim. Metal parts are compiled only on Apple.
            // macOS: headers come from the artifact bundle. Windows: headers and import libraries come from
            // ThirdParty/skia/windows-shared (a local Skia Shared build, DLLs loaded at run time).
            cxxSettings: [
                .define("ADIGA_SKIA_ENABLED", .when(platforms: [.macOS, .windows, .linux])),
                .headerSearchPath(
                    "../../ThirdParty/skia/CSkiaBinary.artifactbundle/CSkiaBinary", .when(platforms: [.macOS])),
                .headerSearchPath("../../ThirdParty/skia/windows-shared", .when(platforms: [.windows])),
                // Milestone 161 headers, committed as the Linux/ tree (include/, modules/, lib/).
                .headerSearchPath("../../ThirdParty/skia/Linux", .when(platforms: [.linux])),
                // The Shared Skia headers (milestone 160) need C++20; the m144 bundle headers build as C++17.
                .unsafeFlags(["-std=c++20"], .when(platforms: [.windows, .linux])),
            ],
            linkerSettings: [
                // Absolute, from the framework's own location: a relative path would resolve against the app that uses
                // the framework, not against this package.
                .unsafeFlags(["-L\(Context.packageDirectory)/ThirdParty/skia/windows-shared/lib"], .when(platforms: [.windows])),
                .linkedLibrary("skia", .when(platforms: [.windows])),
                .linkedLibrary("skshaper", .when(platforms: [.windows])),
                .linkedLibrary("skunicode_core", .when(platforms: [.windows])),
                .linkedLibrary("skparagraph", .when(platforms: [.windows])),
                .linkedLibrary("skunicode_icu", .when(platforms: [.windows])),
                // Linux: the milestone 161 libraries in ThirdParty/skia/Linux/lib. The run-time search path is set
                // absolute so test and app binaries find them without LD_LIBRARY_PATH.
                .unsafeFlags(
                    ["-L\(Context.packageDirectory)/ThirdParty/skia/Linux/lib",
                     "-Xlinker", "-rpath", "-Xlinker", "\(Context.packageDirectory)/ThirdParty/skia/Linux/lib"],
                    .when(platforms: [.linux])),
                .linkedLibrary("skia", .when(platforms: [.linux])),
                .linkedLibrary("skshaper", .when(platforms: [.linux])),
                .linkedLibrary("skunicode_core", .when(platforms: [.linux])),
                .linkedLibrary("skunicode_icu", .when(platforms: [.linux])),
                .linkedLibrary("skparagraph", .when(platforms: [.linux])),
                .linkedLibrary("fontconfig", .when(platforms: [.linux])),
                // Direct3D 12 presentation (adiga_d3d_presenter_*) and the DXGI swap chain.
                .linkedLibrary("d3d12", .when(platforms: [.windows])),
                .linkedLibrary("dxgi", .when(platforms: [.windows])),
                // DirectComposition: native visuals beneath the framework's own (adiga_dcomp_*).
                .linkedLibrary("dcomp", .when(platforms: [.windows])),
                // Skia's Ganesh Metal backend (E10-S2-T1) references Objective-C Metal classes in libSkiaAll.a.
                .linkedFramework("Metal", .when(platforms: [.macOS])),
                .linkedFramework("CoreFoundation", .when(platforms: [.macOS])),
                .linkedFramework("CoreGraphics", .when(platforms: [.macOS])),
                .linkedFramework("CoreText", .when(platforms: [.macOS])),
                .linkedFramework("ApplicationServices", .when(platforms: [.macOS])),
                .linkedLibrary("c++", .when(platforms: [.macOS])),
            ]
        ),
        .target(
            name: "AdigaFoundation",
            dependencies: [
                .product(
                    name: "FoundationEssentials", package: "swift-foundation",
                    condition: .when(platforms: [.linux, .windows]))
            ]
        ),
        .target(name: "AdigaGraphics", dependencies: ["AdigaFoundation"]),
        .target(name: "AdigaRenderer", dependencies: ["AdigaFoundation", "AdigaGraphics"]),
        .target(name: "AdigaSoftware", dependencies: ["AdigaFoundation", "AdigaGraphics", "AdigaRenderer"]),
        .target(
            name: "AdigaPlatform",
            dependencies: ["AdigaFoundation"]
        ),
        .target(
            name: "AdigaTesting",
            dependencies: [
                "AdigaFoundation", "AdigaGraphics", "AdigaRenderer", "AdigaSoftware", "AdigaPlatform", "AdigaFramework",
                .product(
                    name: "FoundationEssentials", package: "swift-foundation",
                    condition: .when(platforms: [.linux, .windows])),
            ]
        ),

        .target(
            name: "AdigaFramework",
            dependencies: ["AdigaFoundation", "AdigaGraphics", "AdigaRenderer", "AdigaPlatform"]
        ),
        // Umbrella: `import Adiga` gives an app every public framework module. Test-only and app modules are not included.
        .target(
            name: "Adiga",
            dependencies: [
                "AdigaFoundation", "AdigaGraphics", "AdigaFramework", "AdigaPlatform", "AdigaSkia",
                .target(name: "AdigaMacOS", condition: .when(platforms: [.macOS])),
                .target(name: "AdigaWin32", condition: .when(platforms: [.windows])),
                .target(name: "AdigaWayland", condition: .when(platforms: [.linux])),
            ]
        ),
        .target(
            name: "AdigaSkia",
            dependencies: [
                "AdigaFoundation", "AdigaGraphics", "AdigaRenderer",
                .target(name: "CSkia", condition: .when(platforms: [.macOS, .windows, .linux])),
            ]
        ),

        // Linux Wayland client library and xkbcommon, found with pkg-config (E17-S0-T2). Used on Linux only.
        .systemLibrary(
            name: "CWaylandClient",
            pkgConfig: "wayland-client",
            providers: [.apt(["libwayland-dev"])]),
        // Cursor themes for the fallback that sets the pointer image (wl_cursor), found with pkg-config (wayland-cursor).
        .systemLibrary(
            name: "CWaylandCursor",
            pkgConfig: "wayland-cursor",
            providers: [.apt(["libwayland-dev"])]),
        .systemLibrary(
            name: "CXkbcommon",
            pkgConfig: "xkbcommon",
            providers: [.apt(["libxkbcommon-dev"])]),
        // GDBus, for the AT-SPI accessibility bridge (E18-S2-T5). Found with pkg-config (gio-2.0). Used on Linux only.
        .systemLibrary(
            name: "CGio",
            pkgConfig: "gio-2.0",
            providers: [.apt(["libglib2.0-dev"])]),
        // Window decorations (titlebar and buttons) through libdecor, found with pkg-config (libdecor-0). Used on Linux only.
        .systemLibrary(
            name: "CLibdecor",
            pkgConfig: "libdecor-0",
            providers: [.apt(["libdecor-0-dev"])]),
        // C glue for the vendored Wayland protocols (E17-S0-T1). Generated files come from
        // scripts/wayland/generate.sh. Compiled only on Linux.
        .target(
            name: "CWayland",
            dependencies: [
                .target(name: "CWaylandClient", condition: .when(platforms: [.linux])),
                .target(name: "CXkbcommon", condition: .when(platforms: [.linux])),
            ],
            path: "Sources/CWayland",
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("include")]
        ),
        // Linux Wayland embedder (E17). Empty on other platforms.
        .target(
            name: "AdigaWayland",
            dependencies: [
                "AdigaRenderer",
                "AdigaPlatform",
                .target(name: "CWayland", condition: .when(platforms: [.linux])),
                .target(name: "CLibdecor", condition: .when(platforms: [.linux])),
                .target(name: "CWaylandCursor", condition: .when(platforms: [.linux])),
                .target(name: "CGio", condition: .when(platforms: [.linux])),
            ],
            path: "Sources/AdigaWayland"
        ),

        .testTarget(
            name: "AdigaWaylandTests",
            dependencies: [
                "AdigaWayland",
                .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
            ]
        ),

        // macOS embedder: window, display-link vsync, mouse input and CPU presentation into a CALayer (E11, M1 subset).
        // The module is empty on other platforms.
        .target(
            name: "AdigaMacOS",
            dependencies: [
                "AdigaFoundation", "AdigaGraphics", "AdigaPlatform", "AdigaRenderer", "AdigaFramework", "AdigaSkia",
            ]
        ),
        // Windows embedder: window, message loop, DwmFlush vsync, mouse input and CPU presentation (E16-S1, M1 subset).
        // The module is empty on other platforms.
        // UI Automation provider for the Win32 window (E18 on Windows). Windows only; the sources compile to nothing elsewhere.
        .target(
            name: "CWin32UIA",
            path: "Sources/CWin32UIA",
            cxxSettings: [
                .unsafeFlags(["-std=c++20"], .when(platforms: [.windows])),
            ],
            linkerSettings: [
                .linkedLibrary("uiautomationcore", .when(platforms: [.windows])),
                .linkedLibrary("ole32", .when(platforms: [.windows])),
                .linkedLibrary("oleaut32", .when(platforms: [.windows])),
                .linkedLibrary("user32", .when(platforms: [.windows])),
            ]
        ),
        .target(
            name: "AdigaWin32",
            dependencies: [
                "AdigaFoundation", "AdigaPlatform", "AdigaRenderer", "AdigaSkia",
                .target(name: "CWin32UIA", condition: .when(platforms: [.windows])),
            ],
            linkerSettings: [
                .linkedLibrary("user32", .when(platforms: [.windows])),
                .linkedLibrary("gdi32", .when(platforms: [.windows])),
                .linkedLibrary("dwmapi", .when(platforms: [.windows])),
                .linkedLibrary("advapi32", .when(platforms: [.windows])),
                .linkedLibrary("imm32", .when(platforms: [.windows])),
            ]
        ),
        // M1 exit app: a counter driven by pointer taps (Examples/Counter). macOS only in practice; compiles elsewhere.
        .executableTarget(
            name: "CounterApp",
            dependencies: [
                .target(name: "AdigaWayland", condition: .when(platforms: [.linux])),
                .target(name: "CWayland", condition: .when(platforms: [.linux])),
                "AdigaFoundation", "AdigaFramework", "AdigaGraphics", .target(name: "AdigaMacOS", condition: .when(platforms: [.macOS])), "AdigaPlatform", "AdigaRenderer",
                "AdigaSkia", "AdigaWin32",
            ],
            path: "Examples/Counter"
        ),
        // E14-S2-T4 drag-direction check (Examples/ScrollDemo). macOS only in practice.
        .executableTarget(
            name: "ScrollDemoApp",
            dependencies: [
                .target(name: "AdigaWayland", condition: .when(platforms: [.linux])),
                .target(name: "CWayland", condition: .when(platforms: [.linux])),
                "AdigaFoundation", "AdigaFramework", .target(name: "AdigaMacOS", condition: .when(platforms: [.macOS])), "AdigaPlatform", "AdigaSkia",
            ],
            path: "Examples/ScrollDemo"
        ),
        // E13 on-screen checks: hover, cursor, tap, double tap, long press, pinch, focus, Tab and shortcuts.
        .executableTarget(
            name: "InputDemoApp",
            dependencies: [
                .target(name: "AdigaWayland", condition: .when(platforms: [.linux])),
                .target(name: "CWayland", condition: .when(platforms: [.linux])),
                "AdigaFoundation", "AdigaFramework", .target(name: "AdigaMacOS", condition: .when(platforms: [.macOS])), "AdigaPlatform", "AdigaSkia",
            ],
            path: "Examples/InputDemo"
        ),
        // E12 on-screen check: wrapped text, DefaultTextStyle inheritance, bold italic runs and empty text.
        .executableTarget(
            name: "TextDemoApp",
            dependencies: [
                .target(name: "AdigaWayland", condition: .when(platforms: [.linux])),
                .target(name: "CWayland", condition: .when(platforms: [.linux])),
                "AdigaFoundation", "AdigaFramework", "AdigaGraphics", .target(name: "AdigaMacOS", condition: .when(platforms: [.macOS])), "AdigaPlatform", "AdigaSkia",
            ],
            path: "Examples/TextDemo"
        ),
        // M2 exit app: a todo list with add, toggle, delete, and detail screens through the navigator (E13 to E15).
        .target(
            name: "AdigaTodo",
            dependencies: ["AdigaFoundation", "AdigaFramework", "AdigaGraphics"]
        ),
        .executableTarget(
            name: "TodoDemoApp",
            dependencies: [
                "AdigaTodo", "Adiga",
            ],
            path: "Examples/TodoDemo"
        ),
        // E19-S2, S4: the adiga command (run, watch with restart on change). Development tool, not part of the framework.
        .target(
            name: "AdigaDevTools",
            dependencies: [
                .product(
                    name: "FoundationEssentials", package: "swift-foundation",
                    condition: .when(platforms: [.linux, .windows])),
            ],
            path: "Tools/AdigaDevTools"
        ),
        .executableTarget(
            name: "AdigaCLI",
            dependencies: ["AdigaDevTools"],
            path: "Tools/AdigaCLI"
        ),
        .testTarget(
            name: "AdigaDevToolsTests",
            dependencies: [
                "AdigaDevTools",
                .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
            ]
        ),
        // E16 pointer rules (leave tracking, wheel points). The tests compile only on Windows; the module is empty elsewhere.
        .testTarget(
            name: "AdigaWin32Tests",
            dependencies: [
                "AdigaWin32",
                .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
            ]
        ),
        // E22-S1 check: several windows, each running its own widget.
        .executableTarget(
            name: "MultiWindowDemoApp",
            dependencies: [
                "AdigaFoundation", "AdigaFramework", "AdigaPlatform", "AdigaSkia",
                .target(name: "AdigaMacOS", condition: .when(platforms: [.macOS])),
                .target(name: "AdigaWin32", condition: .when(platforms: [.windows])),
                .target(name: "AdigaWayland", condition: .when(platforms: [.linux])),
            ],
            path: "Examples/MultiWindowDemo"
        ),

        // Prototype: Adiga widgets over a native Core Animation layer (macOS only).
        .executableTarget(
            name: "NativeLayerDemoApp",
            dependencies: [
                "AdigaFoundation", "AdigaGraphics", "AdigaFramework", "AdigaPlatform", "AdigaSkia",
                .target(name: "AdigaMacOS", condition: .when(platforms: [.macOS])),
            ],
            path: "Examples/NativeLayerDemo"
        ),

        .testTarget(
            name: "AdigaFrameworkTests",
            dependencies: [
                "Adiga", "AdigaFramework", "AdigaTesting", "AdigaPlatform", "AdigaRenderer", "AdigaSoftware", "AdigaSkia",
                .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
            ],
            exclude: ["Goldens"]
        ),
        .testTarget(
            name: "AdigaSkiaTests",
            dependencies: [
                "AdigaSkia", "AdigaSoftware", "AdigaGraphics", "AdigaRenderer",
                .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
            ]
        ),
        .testTarget(
            name: "AdigaFoundationTests",
            dependencies: [
                "AdigaFoundation", .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
                .product(
                    name: "FoundationEssentials", package: "swift-foundation",
                    condition: .when(platforms: [.linux, .windows])),
            ]
        ),
        .testTarget(
            name: "AdigaGraphicsTests",
            dependencies: [
                "AdigaGraphics", .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
                .product(
                    name: "FoundationEssentials", package: "swift-foundation",
                    condition: .when(platforms: [.linux, .windows])),
            ]
        ),
        .testTarget(
            name: "AdigaSoftwareTests",
            dependencies: [
                "AdigaSoftware", "AdigaTesting", "CSkia", .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
                .product(
                    name: "FoundationEssentials", package: "swift-foundation",
                    condition: .when(platforms: [.linux, .windows])),
            ]
        ),
        .testTarget(
            name: "AdigaTestingTests",
            dependencies: [
                "AdigaTesting", "AdigaFramework", "AdigaSoftware", "AdigaPlatform",
                .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
                .product(
                    name: "FoundationEssentials", package: "swift-foundation",
                    condition: .when(platforms: [.linux, .windows])),
            ],
            exclude: ["Goldens"]
        ),
        .testTarget(
            name: "AdigaTodoTests",
            dependencies: [
                "AdigaTodo", "AdigaFoundation", "AdigaFramework", "AdigaGraphics", "AdigaPlatform", "AdigaRenderer",
                "AdigaSkia", "AdigaSoftware", "AdigaTesting",
                .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
            ],
            exclude: ["Goldens"]
        ),
        .testTarget(
            name: "AdigaMacOSTests",
            dependencies: [
                "AdigaMacOS", "AdigaFoundation", "AdigaGraphics", "AdigaRenderer", "AdigaSkia",
                .product(name: "Testing", package: "swift-testing", condition: .when(platforms: [.macOS, .linux])),
            ]
        ),
    ],
    swiftLanguageModes: [.v6],
    cxxLanguageStandard: .cxx17
)

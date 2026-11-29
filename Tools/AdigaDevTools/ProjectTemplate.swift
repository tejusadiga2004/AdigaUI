import Foundation

/// Where a new app gets the Adiga framework from.
public enum FrameworkSource: Equatable, Sendable {
    /// A local checkout of the framework repository (source; the app builds the framework itself).
    case path(String)
    /// A git repository and a branch.
    case git(url: String, branch: String)
    /// An installed, prebuilt framework: the compiled libraries and modules described by its adiga.json.
    case prebuilt(PrebuiltFramework)
}

/// The contents of a prebuilt framework's `adiga.json`, written by `scripts/repo.py release`. The app links against
/// these files; no source is needed.
public struct PrebuiltFramework: Codable, Equatable, Sendable {
    public var format: Int
    public var version: String
    public var platform: String
    public var swift: String
    public var swiftModules: [String]
    public var cModules: [String]
    public var includeDirectories: [String]
    public var libraryDirectories: [String]
    public var libraries: [String]
    public var systemLibraries: [String]
    public var frameworks: [String]
    /// The framework folder on this machine (the folder that holds adiga.json). Set when the file is read.
    public var root: String = ""

    /// `root` is not in the file: it is the folder the file was read from.
    enum CodingKeys: String, CodingKey {
        case format, version, platform, swift, swiftModules, cModules, includeDirectories, libraryDirectories
        case libraries, systemLibraries, frameworks
    }

    /// Reads `adiga.json` from `folder`. Returns nil when there is none or it is not a format this `adiga` understands.
    public static func read(from folder: String) -> PrebuiltFramework? {
        let file = URL(fileURLWithPath: folder).appendingPathComponent("adiga.json")
        guard let data = try? Data(contentsOf: file),
              var framework = try? JSONDecoder().decode(PrebuiltFramework.self, from: data),
              framework.format == 1
        else { return nil }
        framework.root = URL(fileURLWithPath: folder).standardizedFileURL.path
        return framework
    }

    /// The Swift and C include folders, absolute, with forward slashes (for Package.swift).
    var includePaths: [String] {
        includeDirectories.map { Self.manifestPath(root, $0) }
    }

    var libraryPaths: [String] {
        libraryDirectories.map { Self.manifestPath(root, $0) }
    }

    static func manifestPath(_ root: String, _ relative: String) -> String {
        "\(root)/\(relative)".replacingOccurrences(of: "\\", with: "/")
    }
}

/// The files of a new Adiga app, written by `adiga create` (E19). Pure text, so it can be tested without writing files.
public enum ProjectTemplate {
    /// The framework repository used when `adiga create` is given no `--framework` or `--git`.
    public static let defaultGitURL = "https://github.com/tejusadiga2004/AdigaUI.git"

    /// Whether `name` can name a Swift target and a folder: an ASCII letter first, then letters, digits or underscores.
    public static func isValidName(_ name: String) -> Bool {
        guard let first = name.first, first.isASCII, first.isLetter else { return false }
        return name.allSatisfy { character in
            character.isASCII && (character.isLetter || character.isNumber || character == "_")
        }
    }

    /// A local checkout of the framework, for `adiga create` to use instead of git. It is searched for from `start`
    /// upwards, and next to the running `adiga` (in a release bundle the framework is in `framework/`, beside `bin/`).
    /// Returns nil when there is none.
    public static func localFramework(start: URL, executable: URL?) -> String? {
        candidateFolders(start: start, executable: executable).first(where: isFrameworkPackage)?.path
    }

    /// The Adiga framework installed next to the running `adiga`, the way the flutter tool finds its SDK: the install
    /// layout is <prefix>/bin/adiga and <prefix>/framework/, so the framework is at ../framework from the executable.
    /// The current folder plays no part. Returns nil when there is no readable adiga.json there.
    public static func installedFramework(executable: URL?) -> PrebuiltFramework? {
        guard let executable else { return nil }
        let prefix = executable.resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent()
        return PrebuiltFramework.read(from: prefix.appendingPathComponent("framework").path)
    }

    /// The folders searched for a framework: `start` and its parents, then, for the running program, the framework next to
    /// it (a release bundle keeps the framework in framework/, beside bin/) and the parents of the program.
    static func candidateFolders(start: URL, executable: URL?) -> [URL] {
        var candidates: [URL] = []
        var folder = start.standardizedFileURL
        for _ in 0..<16 {
            candidates.append(folder)
            let parent = folder.deletingLastPathComponent()
            if parent.path == folder.path { break }
            folder = parent
        }
        if let executable {
            // Next to the program, and upwards from it (a build in the checkout runs from .build/, inside the checkout).
            let bundle = executable.standardizedFileURL.deletingLastPathComponent().deletingLastPathComponent()
            candidates.append(bundle.appendingPathComponent("framework"))
            var above = executable.standardizedFileURL.deletingLastPathComponent()
            for _ in 0..<16 {
                candidates.append(above)
                let parent = above.deletingLastPathComponent()
                if parent.path == above.path { break }
                above = parent
            }
        }
        return candidates
    }

    /// Whether `folder` is the Adiga framework's package: its manifest names the package Adiga and it has Sources/Adiga.
    public static func isFrameworkPackage(_ folder: URL) -> Bool {
        let manifest = folder.appendingPathComponent("Package.swift")
        guard let text = try? String(contentsOf: manifest, encoding: .utf8) else { return false }
        return text.contains("name: \"Adiga\",")
            && FileManager.default.fileExists(atPath: folder.appendingPathComponent("Sources/Adiga").path)
    }

    /// The package identity SwiftPM gives the framework: the last folder or repository name, lowercased, without `.git`.
    /// The generated app names the framework's product through this identity.
    public static func packageIdentity(for framework: FrameworkSource) -> String {
        let location: String
        switch framework {
        case .path(let path): location = path
        case .git(let url, _): location = url
        case .prebuilt(let installed): location = installed.root
        }
        var last = location.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? location
        if last.hasSuffix(".git") {
            last.removeLast(4)
        }
        return last.lowercased()
    }

    /// The files of the app, keyed by their path relative to the app folder.
    public static func files(name: String, framework: FrameworkSource) -> [String: String] {
        [
            "Package.swift": packageSwift(name: name, framework: framework),
            "Sources/\(name)/main.swift": mainSwift(name: name, material: usesMaterial(framework)),
            "README.md": readme(name: name, framework: framework),
            ".gitignore": ".build/\n.swiftpm/\n",
        ]
    }

    /// Whether the app uses AdigaMaterial (its MaterialButton). Only a local checkout contains the Material package
    /// (Packages/AdigaMaterial), so git and installed frameworks keep the core button.
    static func usesMaterial(_ framework: FrameworkSource) -> Bool {
        if case .path = framework { return true }
        return false
    }

    /// Writes the app's files under `folder`, creating the folders they need.
    public static func write(name: String, framework: FrameworkSource, to folder: String) throws {
        let manager = FileManager()
        for (relative, text) in files(name: name, framework: framework) {
            let path = "\(folder)/\(relative)"
            let parent = URL(fileURLWithPath: path).deletingLastPathComponent().path
            try manager.createDirectory(atPath: parent, withIntermediateDirectories: true)
            try text.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }

    /// `text` as the body of a Swift string literal: backslashes and double quotes are escaped, so Windows paths work.
    static func swiftStringBody(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }

    /// The `platforms:` line of the app's manifest. It names macOS 15 only where the app is built on macOS, which is
    /// where a macOS deployment target means something. On Windows the line is left out.
    static var platformsEntry: String {
        #if os(macOS)
        return "platforms: [.macOS(.v15)],"
        #else
        return ""
        #endif
    }

    static func packageSwift(name: String, framework: FrameworkSource) -> String {
        if case .prebuilt(let installed) = framework {
            return prebuiltPackageSwift(name: name, framework: installed)
        }
        let dependency: String
        switch framework {
        case .path(let path):
            // A named dependency: the framework's package is called Adiga whatever its folder is called. The Material
            // package sits inside the checkout, so the app depends on it there too.
            dependency = ".package(name: \"Adiga\", path: \"\(swiftStringBody(path))\"),\n"
                + "        .package(path: \"\(swiftStringBody(path))/Packages/AdigaMaterial\")"
        case .git(let url, let branch):
            dependency = ".package(url: \"\(swiftStringBody(url))\", branch: \"\(swiftStringBody(branch))\")"
        case .prebuilt:
            dependency = ""
        }
        let identity: String
        switch framework {
        case .path: identity = "Adiga"
        case .git, .prebuilt: identity = packageIdentity(for: framework)
        }
        let targetDependencies: String
        if usesMaterial(framework) {
            targetDependencies = "[.product(name: \"Adiga\", package: \"\(identity)\"), "
                + ".product(name: \"AdigaMaterial\", package: \"AdigaMaterial\")]"
        } else {
            targetDependencies = "[.product(name: \"Adiga\", package: \"\(identity)\")]"
        }
        return """
            // swift-tools-version: 6.0
            import PackageDescription

            let package = Package(
                name: "\(name)",
                \(platformsEntry)
                dependencies: [
                    \(dependency),
                ],
                targets: [
                    .executableTarget(
                        name: "\(name)",
                        dependencies: \(targetDependencies),
                        path: "Sources/\(name)"),
                ]
            )

            """
    }

    /// The app's manifest for an installed prebuilt framework. The framework is not a package dependency: the app compiles
    /// against its modules and links its static libraries directly, with the paths of the installed bundle.
    static func prebuiltPackageSwift(name: String, framework: PrebuiltFramework) -> String {
        // The folders are written relative to `adigaFramework`, the variable the manifest sets from ADIGA_HOME. In the
        // generated Swift, "\\(adigaFramework)" is the interpolation.
        let includeFlags = framework.includeDirectories.map { "\"-I\", \"\\(adigaFramework)/\(swiftStringBody($0))\"" }
            .joined(separator: ", ")
        let libraryFlags = framework.libraryDirectories.map { "\"-L\", \"\\(adigaFramework)/\(swiftStringBody($0))\"" }
            .joined(separator: ", ")
        // One entry per library, system library and framework, each on its own line in the linker settings.
        let entries = framework.libraries.map { ".linkedLibrary(\"\(swiftStringBody($0))\")" }
            + framework.systemLibraries.map { ".linkedLibrary(\"\(swiftStringBody($0))\")" }
            + framework.frameworks.map { ".linkedFramework(\"\(swiftStringBody($0))\")" }
        let linkEntries = entries.map { "                        \($0)," }.joined(separator: "\n")
        // The framework is found through ADIGA_HOME, which the installer sets. The install this app was created from is
        // only the fallback, so moving the install means updating ADIGA_HOME, not every app.
        let fallback = swiftStringBody(framework.root.replacingOccurrences(of: "\\", with: "/"))
        return """
            // swift-tools-version: 6.0
            // Built against the installed prebuilt Adiga framework (\(framework.version), \(framework.platform)).
            import Foundation
            import PackageDescription

            let adigaFramework = (ProcessInfo.processInfo.environment["ADIGA_HOME"].map { $0 + "/framework" }
                ?? "\(fallback)").replacingOccurrences(of: "\\\\", with: "/")

            let package = Package(
                name: "\(name)",
                \(platformsEntry)
                targets: [
                    .executableTarget(
                        name: "\(name)",
                        path: "Sources/\(name)",
                        swiftSettings: [
                            .unsafeFlags([\(includeFlags)]),
                        ],
                        linkerSettings: [
                            .unsafeFlags([\(libraryFlags)]),
            \(linkEntries)
                        ]),
                ]
            )

            """
    }

    static func mainSwift(name: String, material: Bool = false) -> String {
        let imports = material ? "import Adiga\nimport AdigaMaterial" : "import Adiga"
        // The tap button: Material's filled button in a local checkout, else a core label with a tap handler.
        let tapButtonCode = material
            ? "MaterialButton(\"Tap\", style: .filled, onPressed: increment)\n                    .positioned(right: 16, bottom: 16)"
            : "Text(\"Tap\", style: TextStyle(fontSize: 16, color: .white))\n"
                + "                    .padding(EdgeInsets.symmetric(horizontal: 20, vertical: 12))\n"
                + "                    .background(Color(value: 0xFF1E_88E5))\n"
                + "                    .clipped(cornerRadius: 22)\n"
                + "                    .onTap(increment)\n"
                + "                    .positioned(right: 16, bottom: 16)"
        return """
        \(imports)

        // The app's root widget. Replace its body with your own widgets.
        @MainActor
        struct AppRoot: ComponentWidget {
            @State var count = 0

            func build(context: any BuildContext) -> any Widget {
                let increment: @MainActor () -> Void = { [self] in count += 1 }

                // The app bar: a full-width row with the project title on a blue background.
                let appBar = Row {
                    Text("\(name)", style: TextStyle(fontSize: 18, weight: .bold, color: .white))
                }
                .padding(EdgeInsets.symmetric(horizontal: 16, vertical: 14))
                .background(Color(value: 0xFF1E_88E5))

                // The counter, centred in the body.
                let counter = Text("Count: \\(count)", style: TextStyle(fontSize: 32, weight: .bold))
                    .centered()

                // The tap button, in the bottom right corner of the body.
                let tapButton = \(tapButtonCode)

                let body = Stack {
                    counter
                    tapButton
                }
                .expanded()

                // Fills the window: the column is given tight constraints, so the app bar spans the full width.
                return Stack {
                    Column {
                        appBar
                        body
                    }
                    .positioned(left: 0, top: 0, right: 0, bottom: 0)
                }
            }
        }

        #if os(macOS)
        let host = MacHost(config: WindowConfig(title: "\(name)", width: 480, height: 320), presentation: .metal)
        #elseif os(Windows)
        let host = Win32Host(config: WindowConfig(title: "\(name)", width: 480, height: 320), presentation: .d3d12)
        #else
        #error("This app runs on macOS and Windows. Linux is not built yet.")
        #endif

        let runtime = runApp(AppRoot(), host: host.primary, surface: host.primary.surface, backend: SkiaBackend())
        withExtendedLifetime(runtime) {
            host.run()
        }

        """
    }

    static func readme(name: String, framework: FrameworkSource) -> String {
        let source: String
        switch framework {
        case .path(let path):
            source = "the framework at `\(path)`"
        case .git(let url, let branch):
            source = "the framework from `\(url)` (branch `\(branch)`)"
        case .prebuilt(let installed):
            source = "the installed Adiga \(installed.version) framework at `\(installed.root)`"
        }
        return """
            # \(name)

            An Adiga app, using \(source).

            Build and run:

            ```sh
            swift run \(name)
            ```

            On Windows, the Skia DLLs must be on `PATH` first. They are in the framework's `ThirdParty/skia/windows-shared/bin`
            folder.

            Edit `Sources/\(name)/main.swift` to change the app.

            """
    }
}

import Foundation

/// Where a new app gets the Adiga framework from.
public enum FrameworkSource: Equatable, Sendable {
    /// A local checkout of the framework repository.
    case path(String)
    /// A git repository and a branch.
    case git(url: String, branch: String)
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

    /// The package identity SwiftPM gives the framework: the last folder or repository name, lowercased, without `.git`.
    /// The generated app names the framework's product through this identity.
    public static func packageIdentity(for framework: FrameworkSource) -> String {
        let location: String
        switch framework {
        case .path(let path): location = path
        case .git(let url, _): location = url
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
            "Sources/\(name)/main.swift": mainSwift(name: name),
            "README.md": readme(name: name, framework: framework),
            ".gitignore": ".build/\n.swiftpm/\n",
        ]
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

    static func packageSwift(name: String, framework: FrameworkSource) -> String {
        let dependency: String
        switch framework {
        case .path(let path):
            dependency = ".package(path: \"\(swiftStringBody(path))\")"
        case .git(let url, let branch):
            dependency = ".package(url: \"\(swiftStringBody(url))\", branch: \"\(swiftStringBody(branch))\")"
        }
        let identity = packageIdentity(for: framework)
        return """
            // swift-tools-version: 6.0
            import PackageDescription

            let package = Package(
                name: "\(name)",
                platforms: [.macOS(.v15)],
                dependencies: [
                    \(dependency),
                ],
                targets: [
                    .executableTarget(
                        name: "\(name)",
                        dependencies: [.product(name: "Adiga", package: "\(identity)")],
                        path: "Sources/\(name)"),
                ]
            )

            """
    }

    static func mainSwift(name: String) -> String {
        """
        import Adiga

        // The app's root widget. Replace its body with your own widgets.
        @MainActor
        struct AppRoot: ComponentWidget {
            @State var count = 0

            func build(context: any BuildContext) -> any Widget {
                Padding(
                    padding: .all(16),
                    child: Column(children: [
                        Text("Count: \\(count)", style: TextStyle(fontSize: 24, weight: .bold)),
                        SizedBox(height: 16),
                        SizedBox(
                            height: 44,
                            child: GestureDetector(
                                onTap: { count += 1 },
                                child: ColoredBox(
                                    color: Color(value: 0xFF1E_88E5),
                                    child: Text("Tap me", style: TextStyle(fontSize: 16, color: .white))))),
                    ]))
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

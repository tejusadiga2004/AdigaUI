import Foundation
import Testing

@testable import AdigaDevTools

@Suite("adiga create: project template (E19)")
struct ProjectTemplateTests {
    @Test func validNamesStartWithALetter() {
        #expect(ProjectTemplate.isValidName("Todo"))
        #expect(ProjectTemplate.isValidName("my_app2"))
        #expect(!ProjectTemplate.isValidName(""))
        #expect(!ProjectTemplate.isValidName("2fast"))
        #expect(!ProjectTemplate.isValidName("my app"))
        #expect(!ProjectTemplate.isValidName("app-name"))
        #expect(!ProjectTemplate.isValidName("café"))
    }

    @Test func packageIdentityIsTheLowercasedLastComponent() {
        #expect(ProjectTemplate.packageIdentity(for: .path("D:\\Workspace\\AdigaUI")) == "adigaui")
        #expect(ProjectTemplate.packageIdentity(for: .path("/src/AdigaUI-windows/")) == "adigaui-windows")
        #expect(
            ProjectTemplate.packageIdentity(for: .git(url: "https://github.com/x/AdigaUI.git", branch: "main"))
                == "adigaui")
    }

    @Test func aNewAppHasTheExpectedFiles() {
        let files = ProjectTemplate.files(name: "Hello", framework: .path("/src/AdigaUI"))
        #expect(Set(files.keys) == ["Package.swift", "Sources/Hello/main.swift", "README.md", ".gitignore"])
    }

    @Test func thePackageDependsOnTheLocalFrameworkThroughTheProductAdiga() throws {
        let package = try #require(ProjectTemplate.files(name: "Hello", framework: .path("/src/AdigaUI"))["Package.swift"])
        #expect(package.contains("// swift-tools-version: 6.0"))
        #expect(package.contains(".package(name: \"Adiga\", path: \"/src/AdigaUI\")"))
        #expect(package.contains(".product(name: \"Adiga\", package: \"Adiga\")"))
        #expect(package.contains("path: \"Sources/Hello\""))
    }

    /// A folder that looks like the framework's package: a manifest naming Adiga, and Sources/Adiga.
    private func makeFrameworkFolder(_ root: URL) throws {
        let fileManager = FileManager()
        try fileManager.createDirectory(at: root.appendingPathComponent("Sources/Adiga"), withIntermediateDirectories: true)
        try "let package = Package(\n    name: \"Adiga\",\n)\n".write(
            to: root.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)
    }

    @Test func aLocalFrameworkIsFoundFromANestedFolder() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("adiga-local-\(UUID().uuidString)")
        try makeFrameworkFolder(root)
        let nested = root.appendingPathComponent("some/deep/folder")
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        let found = ProjectTemplate.localFramework(start: nested, executable: nil)
        #expect(found == root.standardizedFileURL.path)
    }

    @Test func aLocalFrameworkIsFoundNextToTheExecutableBundle() throws {
        let bundle = FileManager.default.temporaryDirectory.appendingPathComponent("adiga-bundle-\(UUID().uuidString)")
        try makeFrameworkFolder(bundle.appendingPathComponent("framework"))
        let executable = bundle.appendingPathComponent("bin/adiga.exe")
        let found = ProjectTemplate.localFramework(start: bundle.appendingPathComponent("elsewhere"), executable: executable)
        #expect(found == bundle.appendingPathComponent("framework").standardizedFileURL.path)
    }

    @Test func noLocalFrameworkIsFoundInAnEmptyFolder() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("adiga-none-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #expect(ProjectTemplate.localFramework(start: folder, executable: nil) == nil)
    }

    @Test func windowsPathsAreEscapedInTheSwiftSource() throws {
        let package = try #require(
            ProjectTemplate.files(name: "Hello", framework: .path("D:\\Workspace\\AdigaUI"))["Package.swift"])
        #expect(package.contains(".package(name: \"Adiga\", path: \"D:\\\\Workspace\\\\AdigaUI\")"))
    }

    @Test func theGitDependencyNamesTheBranch() throws {
        let source = FrameworkSource.git(url: "https://github.com/x/AdigaUI.git", branch: "dev")
        let package = try #require(ProjectTemplate.files(name: "Hello", framework: source)["Package.swift"])
        #expect(package.contains(".package(url: \"https://github.com/x/AdigaUI.git\", branch: \"dev\")"))
    }

    @Test func theMainFileImportsTheUmbrellaAndRunsAnAppOnEachPlatform() throws {
        let main = try #require(ProjectTemplate.files(name: "Hello", framework: .path("/src/AdigaUI"))["Sources/Hello/main.swift"])
        #expect(main.contains("import Adiga"))
        #expect(main.contains("struct AppRoot: ComponentWidget"))
        #expect(main.contains("MaterialTheme(colorScheme: .blue()"))
        #expect(main.contains("MacHost(config: WindowConfig(title: \"Hello\""))
        #expect(main.contains("Win32Host(config: WindowConfig(title: \"Hello\""))
        #expect(main.contains("runApp(AppRoot(), host: host.primary"))
        #expect(!main.contains("\\(name)"))  // the app name is filled in, not left as a placeholder
    }

    /// A prebuilt framework as `scripts/repo.py release` writes it, for a folder called `root`.
    private func prebuilt(_ root: String) -> PrebuiltFramework {
        PrebuiltFramework(
            format: 1, version: "v1.0-test", platform: "windows", swift: "6.4.2",
            swiftModules: ["Adiga"], cModules: ["CSkia"],
            includeDirectories: ["modules", "modules/CSkia"], libraryDirectories: ["lib"],
            libraries: ["Adiga", "CSkia", "skia"], systemLibraries: ["d3d12"], frameworks: [],
            root: root)
    }

    /// An install layout as the release installer writes it: <prefix>/bin/adiga and <prefix>/framework/adiga.json.
    private func makeInstall(_ prefix: URL) throws -> URL {
        let fileManager = FileManager()
        let bin = prefix.appendingPathComponent("bin")
        let framework = prefix.appendingPathComponent("framework")
        try fileManager.createDirectory(at: bin, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: framework, withIntermediateDirectories: true)
        let manifest = """
            {"format": 1, "version": "v1.0-test", "platform": "windows", "swift": "6.4.2",
             "swiftModules": ["Adiga"], "cModules": ["CSkia"], "includeDirectories": ["modules"],
             "libraryDirectories": ["lib"], "libraries": ["Adiga"], "systemLibraries": [], "frameworks": []}
            """
        try manifest.write(to: framework.appendingPathComponent("adiga.json"), atomically: true, encoding: .utf8)
        return bin.appendingPathComponent("adiga.exe")
    }

    @Test func theInstalledFrameworkIsFoundNextToTheExecutable() throws {
        let prefix = FileManager.default.temporaryDirectory.appendingPathComponent("adiga-install-\(UUID().uuidString)")
        let executable = try makeInstall(prefix)
        let found = try #require(ProjectTemplate.installedFramework(executable: executable))
        #expect(found.root == prefix.appendingPathComponent("framework").standardizedFileURL.path)
        #expect(found.libraries == ["Adiga"])
    }

    @Test func theInstalledFrameworkIsNotLookedForInTheCurrentFolder() throws {
        let prefix = FileManager.default.temporaryDirectory.appendingPathComponent("adiga-cwd-\(UUID().uuidString)")
        _ = try makeInstall(prefix)
        // A program run from elsewhere, with no install beside it, finds nothing even when the folder has a framework.
        let elsewhere = FileManager.default.temporaryDirectory.appendingPathComponent("adiga-empty-\(UUID().uuidString)/bin/adiga.exe")
        #expect(ProjectTemplate.installedFramework(executable: elsewhere) == nil)
        #expect(ProjectTemplate.installedFramework(executable: nil) == nil)
    }

    @Test func thePrebuiltAppLinksTheBundleWithoutAPackageDependency() throws {
        let root = "D:\\Workspace\\Adiga\\framework"
        let package = try #require(
            ProjectTemplate.files(name: "Hello", framework: .prebuilt(prebuilt(root)))["Package.swift"])
        #expect(!package.contains(".package("))  // no package dependency: the app links the bundle's libraries directly
        // The framework is found through ADIGA_HOME; the install path is only the fallback.
        #expect(package.contains("ProcessInfo.processInfo.environment[\"ADIGA_HOME\"]"))
        // The lookup uses ADIGA_HOME only when its framework has an adiga.json; otherwise the install path is returned.
        #expect(package.contains("FileManager.default.fileExists(atPath: home + \"/framework/adiga.json\")"))
        #expect(package.contains("return \"D:/Workspace/Adiga/framework\""))
        #expect(package.contains("\"-I\", \"\\(adigaFramework)/modules\""))
        #expect(package.contains("\"-I\", \"\\(adigaFramework)/modules/CSkia\""))
        #expect(package.contains("\"-L\", \"\\(adigaFramework)/lib\""))
        #expect(package.contains(".linkedLibrary(\"Adiga\")"))
        #expect(package.contains(".linkedLibrary(\"d3d12\")"))
        #expect(package.contains("path: \"Sources/Hello\""))
        #if os(macOS)
        #expect(package.contains("platforms: [.macOS(.v15)]"))
        #else
        #expect(!package.contains("platforms:"))  // a Windows app does not name macOS
        #endif
    }

    @Test func aLocalAppUsesTheMaterialButtonAndDependsOnAdigaMaterial() throws {
        let files = ProjectTemplate.files(name: "Hello", framework: .path("/src/AdigaUI"))
        let package = try #require(files["Package.swift"])
        let main = try #require(files["Sources/Hello/main.swift"])
        #expect(package.contains(".package(path: \"/src/AdigaUI/Packages/AdigaMaterial\")"))
        #expect(package.contains(".product(name: \"AdigaMaterial\", package: \"AdigaMaterial\")"))
        #expect(main.contains("import AdigaMaterial"))
        #expect(main.contains("Button(\"Tap\")"))
        #expect(main.contains(".buttonStyle(.filled)"))
        #expect(main.contains(".onTap { [self] in count += 1 }"))
    }

    @Test func everyAppUsesTheMaterialButtonFromAdigaMaterial() throws {
        let main = try #require(ProjectTemplate.files(name: "Hello", framework: .path("/src/AdigaUI"))["Sources/Hello/main.swift"])
        #expect(main.contains("import AdigaMaterial"))
        #expect(main.contains("Button(\"Tap\")"))
        #expect(!main.contains("onTap(increment)"))
        #expect(!main.contains("TextStyle("))
    }
}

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
        #expect(package.contains(".package(path: \"/src/AdigaUI\")"))
        #expect(package.contains(".product(name: \"Adiga\", package: \"adigaui\")"))
        #expect(package.contains("path: \"Sources/Hello\""))
    }

    @Test func windowsPathsAreEscapedInTheSwiftSource() throws {
        let package = try #require(
            ProjectTemplate.files(name: "Hello", framework: .path("D:\\Workspace\\AdigaUI"))["Package.swift"])
        #expect(package.contains(".package(path: \"D:\\\\Workspace\\\\AdigaUI\")"))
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
        #expect(main.contains("MacHost(config: WindowConfig(title: \"Hello\""))
        #expect(main.contains("Win32Host(config: WindowConfig(title: \"Hello\""))
        #expect(main.contains("runApp(AppRoot(), host: host.primary"))
        #expect(!main.contains("\\(name)"))  // the app name is filled in, not left as a placeholder
    }
}

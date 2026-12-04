import Foundation
import Testing

@testable import AdigaDevTools

@Suite("adiga doctor (E19-S2-T4)") struct DoctorTests {
    private func framework() -> PrebuiltFramework {
        PrebuiltFramework(
            format: 1, version: "0.1", platform: "windows", swift: "6.4.2", swiftModules: [], cModules: [],
            includeDirectories: [], libraryDirectories: [], libraries: [], systemLibraries: [], frameworks: [],
            root: "C:/Users/me/.adiga/framework")
    }

    @Test func aCompleteInstallPassesEveryCheck() {
        let checks = Doctor.checks(
            swiftVersion: "Swift version 6.4.2", framework: framework(), runtimeHasICUData: true, hasPackage: true)
        #expect(checks.allSatisfy { $0.level == .ok })
        #expect(Doctor.hasFailure(checks) == false)
    }

    @Test func aMissingSwiftIsAFailure() {
        let checks = Doctor.checks(
            swiftVersion: nil, framework: framework(), runtimeHasICUData: nil, hasPackage: true)
        #expect(Doctor.hasFailure(checks))
        #expect(checks.first { $0.name == "swift" }?.level == .failure)
    }

    @Test func withoutPkgConfigTheLinuxCheckFails() {
        let checks = Doctor.linuxChecks(pkgConfigFound: false) { _ in true }
        #expect(Doctor.hasFailure(checks))
    }

    @Test func aCompleteLinuxInstallPasses() {
        let checks = Doctor.linuxChecks(pkgConfigFound: true) { _ in true }
        #expect(checks.allSatisfy { $0.level == .ok })
    }

    @Test func missingLinuxPackagesAreAWarningWithTheAptLine() {
        // Only the Wayland client is missing; the packages are listed once each, in one apt command.
        let checks = Doctor.linuxChecks(pkgConfigFound: true) { $0.module != "wayland-client" && $0.module != "wayland-cursor" }
        #expect(Doctor.hasFailure(checks) == false)
        #expect(checks.first?.level == .warning)
        #expect(checks.first?.fix == "sudo apt install libwayland-dev")
    }

    @Test func aMissingFrameworkIsOnlyAWarning() {
        let checks = Doctor.checks(
            swiftVersion: "Swift version 6.4.2", framework: nil, runtimeHasICUData: nil, hasPackage: true)
        #expect(Doctor.hasFailure(checks) == false)
        #expect(checks.first { $0.name == "framework" }?.level == .warning)
    }

    @Test func missingRuntimeFilesAreAWarningOnWindowsOnly() {
        let missing = Doctor.checks(
            swiftVersion: "Swift version 6.4.2", framework: framework(), runtimeHasICUData: false, hasPackage: true)
        #expect(missing.first { $0.name == "runtime" }?.level == .warning)
        // On platforms that need no runtime files the check is not listed at all.
        let skipped = Doctor.checks(
            swiftVersion: "Swift version 6.4.2", framework: framework(), runtimeHasICUData: nil, hasPackage: true)
        #expect(skipped.contains { $0.name == "runtime" } == false)
    }

    @Test func aFolderWithoutPackageIsAWarning() {
        let checks = Doctor.checks(
            swiftVersion: "Swift version 6.4.2", framework: framework(), runtimeHasICUData: nil, hasPackage: false)
        #expect(checks.first { $0.name == "package" }?.level == .warning)
        #expect(Doctor.hasFailure(checks) == false)
    }
}

@Suite("adiga build packaging (E19-S2-T3)") struct PackagingTests {
    private func temporaryFolder() throws -> String {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("adiga-packaging-\(UUID().uuidString)").path
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        return folder
    }

    private func write(_ text: String, to path: String) throws {
        try text.write(toFile: path, atomically: true, encoding: .utf8)
    }

    @Test func runtimeFilesAreTheDLLsAndICUData() throws {
        let runtime = try temporaryFolder()
        try write("a", to: "\(runtime)/skia.dll")
        try write("b", to: "\(runtime)/icudtl.dat")
        try write("c", to: "\(runtime)/readme.txt")
        #expect(AppPackage.runtimeFileNames(in: runtime) == ["icudtl.dat", "skia.dll"])
        #expect(AppPackage.runtimeFileNames(in: "\(runtime)/missing").isEmpty)
    }

    @Test func buildCopiesTheProgramAndItsRuntimeFiles() throws {
        let work = try temporaryFolder()
        let runtime = try temporaryFolder()
        try write("program", to: "\(work)/TodoDemo.exe")
        try write("dll", to: "\(runtime)/skia.dll")
        try write("icu", to: "\(runtime)/icudtl.dat")
        let dist = "\(work)/dist/TodoDemo"
        let copied = try AppPackage.copy(
            executable: "\(work)/TodoDemo.exe", runtimeFolders: [runtime], to: dist)
        #expect(copied == ["TodoDemo.exe", "icudtl.dat", "skia.dll"])
        #expect(try String(contentsOfFile: "\(dist)/skia.dll", encoding: .utf8) == "dll")
    }

    @Test func aSecondBuildReplacesTheCopies() throws {
        let work = try temporaryFolder()
        try write("first", to: "\(work)/App.exe")
        let dist = "\(work)/dist/App"
        _ = try AppPackage.copy(executable: "\(work)/App.exe", runtimeFolders: [], to: dist)
        try write("second", to: "\(work)/App.exe")
        let copied = try AppPackage.copy(executable: "\(work)/App.exe", runtimeFolders: [], to: dist)
        #expect(copied == ["App.exe"])
        #expect(try String(contentsOfFile: "\(dist)/App.exe", encoding: .utf8) == "second")
    }

    @Test func theRuntimeFolderSitsBesideTheFrameworkFolder() {
        let installed = PrebuiltFramework(
            format: 1, version: "0.1", platform: "windows", swift: "6.4.2", swiftModules: [], cModules: [],
            includeDirectories: [], libraryDirectories: [], libraries: [], systemLibraries: [], frameworks: [],
            root: "C:/Users/me/.adiga/framework")
        #expect(installed.runtimeFolder == "C:/Users/me/.adiga/runtime")
    }
}

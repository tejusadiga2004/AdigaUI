import AdigaDevTools
import Foundation

// `adiga create <name>` writes a new app folder in the current folder (E19). `adiga run <product>` builds and runs the
// product once. `adiga watch <product>` also rebuilds and restarts it whenever a Swift file under Sources/ or Examples/
// changes (E19-S2, S4). Restart is the reload: state in the app starts over, so this is not state-preserving hot reload.
// `adiga build <product>` makes a release build in dist/ (E19-S2-T3). `adiga test` runs `swift test` (E19-S2-T5), and
// `adiga doctor` checks the tools and the installed framework (E19-S2-T4).

/// The version of the adiga command and the framework it ships with.
let adigaVersion = "0.1"

let about = """
    Copyright (c) Entropy Labs
    Tejus Adiga M
    """

let usage = """
    usage: adiga create <name>
           adiga run <product>
           adiga watch <product>
           adiga build <product>
           adiga test [swift test arguments]
           adiga doctor
           adiga --version
           adiga --about
    create writes a new app in the current folder, using the installed Adiga release: the folder ADIGA_HOME names, or the
    release next to this command.
    run, watch, build and test work from the package directory. <product> is an executable product in Package.swift, such
    as TodoDemo. build writes the release program and the runtime files it needs to dist/<product>/.
    """

/// `adiga create`: writes the app's files into a new folder named after the app. Returns the exit status.
func createProject(_ args: [String]) -> Int32 {
    var name: String?
    var index = 0
    while index < args.count {
        let argument = args[index]
        switch argument {
        default:
            guard name == nil, !argument.hasPrefix("--") else {
                print(usage)
                return 2
            }
            name = argument
            index += 1
        }
    }
    guard let name else {
        print(usage)
        return 2
    }
    guard ProjectTemplate.isValidName(name) else {
        print("[adiga] the app name must start with a letter and use only letters, digits and underscores")
        return 2
    }
    // The framework is the installed release: the one ADIGA_HOME names, else the release next to this command. The
    // AdigaUI source is never used here, because it is not present on a customer's machine.
    let source: FrameworkSource
    if let installed = ProjectTemplate.installedFramework(home: ProcessInfo.processInfo.environment["ADIGA_HOME"]) {
        source = .prebuilt(installed)
        print("[adiga] using the installed framework \(installed.version) at \(installed.root) (ADIGA_HOME)")
    } else if let installed = ProjectTemplate.installedFramework(executable: Bundle.main.executableURL) {
        source = .prebuilt(installed)
        print("[adiga] using the installed framework \(installed.version) at \(installed.root)")
    } else {
        print("[adiga] no installed Adiga framework found. Set ADIGA_HOME to the installed release folder.")
        return 1
    }
    let folder = "\(FileManager().currentDirectoryPath)/\(name)"
    guard !FileManager().fileExists(atPath: folder) else {
        print("[adiga] \(name) already exists in this folder")
        return 1
    }
    do {
        try ProjectTemplate.write(name: name, framework: source, to: folder)
    } catch {
        print("[adiga] could not write \(name): \(error)")
        return 1
    }
    print("[adiga] created \(name)")
    print("[adiga] next: cd \(name), then adiga run \(name)")
    return 0
}

/// The installed framework: the one ADIGA_HOME names, else the release next to this command. Nil when there is none.
func installedFramework() -> PrebuiltFramework? {
    ProjectTemplate.installedFramework(home: ProcessInfo.processInfo.environment["ADIGA_HOME"])
        ?? ProjectTemplate.installedFramework(executable: Bundle.main.executableURL)
}

/// Runs a tool found on PATH with its output discarded, and reports whether it exited with status 0.
func succeeds(_ tool: String, _ arguments: String...) -> Bool {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = [tool] + arguments
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    do {
        try process.run()
    } catch {
        return false
    }
    process.waitUntilExit()
    return process.terminationStatus == 0
}

/// `adiga doctor`: prints each check and exits with status 1 when a required tool is missing.
func runDoctor() -> Int32 {
    let directory = FileManager().currentDirectoryPath
    let framework = installedFramework()
    var runtimeHasICUData: Bool?
    #if os(Windows)
    if let framework {
        runtimeHasICUData = FileManager().fileExists(atPath: "\(framework.runtimeFolder)/icudtl.dat")
    } else {
        runtimeHasICUData = false
    }
    #endif
    var checks = Doctor.checks(
        swiftVersion: AppProcess.swiftVersion(),
        framework: framework,
        runtimeHasICUData: runtimeHasICUData,
        hasPackage: FileManager().fileExists(atPath: "\(directory)/Package.swift"))
    #if os(Linux)
    checks += Doctor.linuxChecks(pkgConfigFound: succeeds("pkg-config", "--version")) { dependency in
        succeeds("pkg-config", "--exists", dependency.module)
    }
    #endif
    for check in checks {
        let label: String
        switch check.level {
        case .ok: label = "ok"
        case .warning: label = "warning"
        case .failure: label = "failure"
        }
        print("[adiga] \(label): \(check.name): \(check.detail)")
        if let fix = check.fix {
            print("[adiga]   run: \(fix)")
        }
    }
    if Doctor.hasFailure(checks) {
        print("[adiga] doctor found a problem that must be fixed first")
        return 1
    }
    print("[adiga] doctor: no required tool is missing")
    return 0
}

/// Whether the current folder is an app package (it has a Package.swift). Prints a message when it is not.
func inPackageFolder(_ directory: String) -> Bool {
    guard FileManager().fileExists(atPath: "\(directory)/Package.swift") else {
        print("[adiga] no Package.swift in this folder. Run this command from the app's package folder.")
        return false
    }
    return true
}

/// `adiga test [args]`: runs `swift test` with the arguments given, and returns its exit status.
func runTests(_ args: [String]) -> Int32 {
    let directory = FileManager().currentDirectoryPath
    guard inPackageFolder(directory) else { return 1 }
    return AppProcess.runSwift(["test"] + args, in: directory)
}

/// `adiga build <product>`: a release build, copied with the runtime files it needs to dist/<product>/.
func runBuild(_ args: [String]) -> Int32 {
    guard args.count == 1, !args[0].hasPrefix("-") else {
        print(usage)
        return 2
    }
    let product = args[0]
    let directory = FileManager().currentDirectoryPath
    guard inPackageFolder(directory) else { return 1 }
    print("[adiga] building \(product) for release")
    guard AppProcess.runSwift(["build", "-c", "release", "--product", product], in: directory) == 0 else {
        print("[adiga] release build failed")
        return 1
    }
    let executable = AppProcess.executablePath(product: product, in: directory, configuration: "release")
    let folder = "\(directory)/dist/\(product)"
    // The program needs the Skia DLLs (from the installed release) and the Swift runtime DLLs (from the toolchain), so
    // dist/ runs on a machine without the Swift toolchain.
    var runtimeFolders: [String] = []
    #if os(Windows)
    if let runtime = installedFramework()?.runtimeFolder {
        runtimeFolders.append(runtime)
    } else {
        print("[adiga] no installed framework, so the Skia runtime files were not copied. Run it from a release install.")
    }
    if let swiftRuntime = AppPackage.swiftRuntimeFolder() {
        runtimeFolders.append(swiftRuntime)
    } else {
        print("[adiga] the Swift runtime DLLs were not found on PATH, so they were not copied.")
    }
    #endif
    #if os(Linux)
    let linux = AppPackage.linuxLibraries(executable: executable)
    if !linux.missing.isEmpty {
        print("[adiga] libraries not found, so the build cannot be copied: \(linux.missing.joined(separator: ", "))")
        return 1
    }
    #endif
    do {
        let copied = try AppPackage.copy(executable: executable, runtimeFolders: runtimeFolders, to: folder)
        print("[adiga] wrote \(copied.count) files to \(folder): \(copied.joined(separator: ", "))")
        #if os(Linux)
        let libraries = try AppPackage.copyLinuxLibraries(executable: executable, to: folder)
        print("[adiga] copied \(libraries.count) libraries: \(libraries.joined(separator: ", "))")
        #endif
    } catch {
        print("[adiga] could not copy the build to \(folder): \(error)")
        return 1
    }
    return 0
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments == ["--version"] {
    print("adiga \(adigaVersion)")
    exit(0)
}
if arguments == ["--about"] {
    print(about)
    exit(0)
}
if arguments.first == "create" {
    exit(createProject(Array(arguments.dropFirst())))
}
if arguments == ["doctor"] {
    exit(runDoctor())
}
if arguments.first == "test" {
    exit(runTests(Array(arguments.dropFirst())))
}
if arguments.first == "build" {
    exit(runBuild(Array(arguments.dropFirst())))
}
guard arguments.count == 2, ["run", "watch"].contains(arguments[0]) else {
    print(usage)
    exit(arguments.first == "help" ? 0 : 2)
}
let command = arguments[0]
let product = arguments[1]
let directory = FileManager().currentDirectoryPath
let binary = AppProcess.executablePath(product: product, in: directory)
let roots = ["\(directory)/Sources", "\(directory)/Examples"]

let app = AppProcess()
let stateFile = AppProcess.stateFilePath(product: product, in: directory)

@MainActor
func buildAndLaunch() {
    print("[adiga] building \(product)")
    guard AppProcess.build(product: product, in: directory) else {
        print("[adiga] build failed; waiting for the next change")
        return
    }
    do {
        // `watch` keeps the app's `@State` across restarts; `run` starts fresh.
        let environment = command == "watch" ? ["ADIGA_STATE_FILE": stateFile] : [:]
        try app.launch(executablePath: binary, in: directory, environment: environment)
        print("[adiga] running \(product)")
    } catch {
        print("[adiga] could not launch \(binary): \(error)")
    }
}

if command == "run" {
    buildAndLaunch()
    app.waitUntilExit()
    exit(0)
}

// A new watch session starts with no saved state; restarts inside it keep theirs.
try? FileManager().removeItem(atPath: stateFile)
var snapshot = SourceSnapshot.take(roots: roots)
buildAndLaunch()
while true {
    Thread.sleep(forTimeInterval: 1)
    let next = SourceSnapshot.take(roots: roots)
    let changed = snapshot.changes(to: next)
    guard !changed.isEmpty else { continue }
    snapshot = next
    print("[adiga] changed: \(changed.map { ($0 as NSString).lastPathComponent }.joined(separator: ", "))")
    app.stop()
    buildAndLaunch()
}

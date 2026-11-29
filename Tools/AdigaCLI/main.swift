import AdigaDevTools
import Foundation

// `adiga create <name>` writes a new app folder in the current folder (E19). `adiga run <product>` builds and runs the
// product once. `adiga watch <product>` also rebuilds and restarts it whenever a Swift file under Sources/ or Examples/
// changes (E19-S2, S4). Restart is the reload: state in the app starts over, so this is not state-preserving hot reload.

/// The version of the adiga command and the framework it ships with.
let adigaVersion = "0.1"

let about = """
    Copyright (c) Entropy Labs
    Tejus Adiga M
    """

let usage = """
    usage: adiga create <name>
           adiga --version
           adiga --about
           adiga run <product>
           adiga watch <product>
    create writes a new app in the current folder, using the installed Adiga release: the folder ADIGA_HOME names, or the
    release next to this command.
    run and watch work from the package directory. <product> is an executable product in Package.swift, such as TodoDemo.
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

@MainActor
func buildAndLaunch() {
    print("[adiga] building \(product)")
    guard AppProcess.build(product: product, in: directory) else {
        print("[adiga] build failed; waiting for the next change")
        return
    }
    do {
        try app.launch(executablePath: binary, in: directory)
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

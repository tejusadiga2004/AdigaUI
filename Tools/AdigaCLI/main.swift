import AdigaDevTools
import Foundation

// `adiga run <product>` builds and runs the product once. `adiga watch <product>` also rebuilds and restarts it
// whenever a Swift file under Sources/ or Examples/ changes (E19-S2, S4). Restart is the reload: state in the app
// starts over, so this is not state-preserving hot reload.

let usage = """
    usage: adiga run <product>
           adiga watch <product>
    Run from the package directory. <product> is an executable product in Package.swift, such as TodoDemo.
    """

let arguments = Array(CommandLine.arguments.dropFirst())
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

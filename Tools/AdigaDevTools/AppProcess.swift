import Foundation

/// Builds and runs an Adiga app from the package in `directory` (E19-S2, S4). `swift build` and the built product run
/// as child processes, so the CLI can stop a running app and start a new build.
public final class AppProcess {
    private var child: Process?

    /// Creates a runner with no child running.
    public init() {}

    /// Runs `swift build --product <product>` in `directory`. Returns true when the build succeeds.
    public static func build(product: String, in directory: String) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["swift", "build", "--product", product]
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        do {
            try process.run()
        } catch {
            return false
        }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    /// The built executable of `product`, under the package's debug build folder.
    public static func executablePath(product: String, in directory: String) -> String {
        "\(directory)/.build/debug/\(product)"
    }

    /// Starts the executable at `path`, with `directory` as its working folder. Its output goes to this terminal.
    public func launch(executablePath path: String, in directory: String) throws {
        stop()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        try process.run()
        child = process
    }

    /// Stops the running child, if any, and waits for it to exit.
    public func stop() {
        guard let child, child.isRunning else {
            child = nil
            return
        }
        child.terminate()
        child.waitUntilExit()
        self.child = nil
    }

    /// `true` while a launched child is still running.
    public var isRunning: Bool {
        child?.isRunning ?? false
    }

    /// Blocks until the launched child exits. Returns at once when nothing is running.
    public func waitUntilExit() {
        child?.waitUntilExit()
    }
}

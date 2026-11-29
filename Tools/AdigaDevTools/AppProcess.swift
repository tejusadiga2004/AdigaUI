import Foundation

/// Builds and runs an Adiga app from the package in `directory` (E19-S2, S4). `swift build` and the built product run
/// as child processes, so the CLI can stop a running app and start a new build.
public final class AppProcess {
    private var child: Process?

    /// Creates a runner with no child running.
    public init() {}

    /// Runs `swift build --product <product>` in `directory`. Returns true when the build succeeds.
    public static func build(product: String, in directory: String) -> Bool {
        guard let swift = swiftExecutable() else {
            print("[adiga] swift was not found on PATH. Install the Swift toolchain, then try again.")
            return false
        }
        let process = Process()
        process.executableURL = swift
        process.arguments = ["build", "--product", product]
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        do {
            try process.run()
        } catch {
            print("[adiga] could not start swift: \(error)")
            return false
        }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    /// The `swift` command, found by searching PATH. `/usr/bin/env` is not used: it does not exist on Windows.
    public static func swiftExecutable() -> URL? {
        #if os(Windows)
        let separator: Character = ";"
        let name = "swift.exe"
        #else
        let separator: Character = ":"
        let name = "swift"
        #endif
        let environment = ProcessInfo.processInfo.environment
        // Windows keeps the variable's name in whatever case it was set with ("Path"), so the lookup ignores case.
        let path = environment.first { $0.key.uppercased() == "PATH" }?.value ?? ""
        for folder in path.split(separator: separator) where !folder.isEmpty {
            let candidate = URL(fileURLWithPath: String(folder)).appendingPathComponent(name)
            if FileManager.default.isExecutableFile(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }

    /// The built executable of `product`, under the package's debug build folder.
    public static func executablePath(product: String, in directory: String) -> String {
        #if os(Windows)
        return "\(directory)/.build/debug/\(product).exe"
        #else
        return "\(directory)/.build/debug/\(product)"
        #endif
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

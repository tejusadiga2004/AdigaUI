import Foundation

/// Builds and runs an Adiga app from the package in `directory` (E19-S2, S4). `swift` and the built product run as
/// child processes, so the CLI can stop a running app and start a new build.
public final class AppProcess {
    private var child: Process?

    /// Creates a runner with no child running.
    public init() {}

    /// Runs `swift build --product <product>` in `directory`. Returns true when the build succeeds.
    public static func build(product: String, in directory: String) -> Bool {
        runSwift(["build", "--product", product], in: directory) == 0
    }

    /// Runs `swift <arguments>` in `directory`, with its output going to this terminal. Returns the exit status, or a
    /// non-zero status when swift cannot be found or started.
    public static func runSwift(_ arguments: [String], in directory: String) -> Int32 {
        guard let swift = swiftExecutable() else {
            print("[adiga] swift was not found on PATH. Install the Swift toolchain, then try again.")
            return 127
        }
        let process = Process()
        process.executableURL = swift
        process.arguments = arguments
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        do {
            try process.run()
        } catch {
            print("[adiga] could not start swift: \(error)")
            return 1
        }
        process.waitUntilExit()
        return process.terminationStatus
    }

    /// The first line of `swift --version`, or nil when swift cannot be found or run.
    public static func swiftVersion() -> String? {
        guard let swift = swiftExecutable() else { return nil }
        let process = Process()
        let output = Pipe()
        process.executableURL = swift
        process.arguments = ["--version"]
        process.standardOutput = output
        process.standardError = Pipe()
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        let text = String(decoding: data, as: UTF8.self)
        return text.split(whereSeparator: \.isNewline).first.map { $0.trimmingCharacters(in: .whitespaces) }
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

    /// The built executable of `product`, under the package's build folder for `configuration` (debug or release).
    public static func executablePath(product: String, in directory: String, configuration: String = "debug") -> String {
        #if os(Windows)
        return "\(directory)/.build/\(configuration)/\(product).exe"
        #else
        return "\(directory)/.build/\(configuration)/\(product)"
        #endif
    }

    /// Where `adiga watch` keeps the saved `@State` of `product`, so a rebuilt app can restore it.
    public static func stateFilePath(product: String, in directory: String) -> String {
        "\(directory)/.build/adiga-state/\(product).json"
    }

    /// Starts the executable at `path`, with `directory` as its working folder. Its output goes to this terminal.
    /// `environment` is added to this process's environment for the child.
    public func launch(
        executablePath path: String, in directory: String, environment: [String: String] = [:]
    ) throws {
        stop()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        if !environment.isEmpty {
            process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }
        }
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

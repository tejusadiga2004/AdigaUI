import Foundation

extension PrebuiltFramework {
    /// The runtime folder of an installed release: <prefix>/runtime, beside <prefix>/framework (see the installer).
    /// Built from the text of `root`, not from `URL`: a Windows path such as `C:/…` is not absolute on macOS, so a
    /// URL would prefix the current folder. The separator used in `root` is kept.
    public var runtimeFolder: String {
        var trimmed = Substring(root)
        while trimmed.count > 1, let last = trimmed.last, last == "/" || last == "\\" {
            trimmed.removeLast()
        }
        guard let separator = trimmed.lastIndex(where: { $0 == "/" || $0 == "\\" }) else {
            return "runtime"
        }
        return String(trimmed[..<separator]) + String(trimmed[separator]) + "runtime"
    }
}

/// `adiga build` (E19-S2-T3): copies a release build of an app, and the runtime files it needs, into one folder.
public enum AppPackage {
    /// The files a program needs beside it at run time: the Skia DLLs and icudtl.dat (Windows only), as names, sorted.
    /// Empty when the folder does not exist.
    public static func runtimeFileNames(in folder: String) -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        return names.filter { $0.lowercased().hasSuffix(".dll") || $0 == "icudtl.dat" }.sorted()
    }

    /// The folder of the Swift runtime DLLs, found through PATH by `swiftCore.dll` (Windows). A program built with the
    /// toolchain loads these, so they are copied with it. Nil when no such folder is on PATH, or on other platforms.
    public static func swiftRuntimeFolder() -> String? {
        #if os(Windows)
        let path = ProcessInfo.processInfo.environment.first { $0.key.uppercased() == "PATH" }?.value ?? ""
        for folder in path.split(separator: ";") where !folder.isEmpty {
            let candidate = URL(fileURLWithPath: String(folder)).appendingPathComponent("swiftCore.dll")
            if FileManager.default.fileExists(atPath: candidate.path) {
                return String(folder)
            }
        }
        #endif
        return nil
    }

    /// The libraries a Linux program loads from outside the system (Skia, the Swift runtime, Foundation), found with
    /// `ldd` on the build tree (E19-S2-T3). The system libraries under /lib, /lib64 and /usr/lib stay on the target
    /// machine. `missing` names the libraries `ldd` could not find.
    public static func linuxLibraries(executable: String) -> (libraries: [(name: String, path: String)], missing: [String]) {
        #if os(Linux)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ldd")
        process.arguments = [executable]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        guard (try? process.run()) != nil else { return ([], []) }
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()

        var libraries: [(name: String, path: String)] = []
        var missing: [String] = []
        for line in text.split(separator: "\n") {
            // Lines look like `libskia.so => /path/libskia.so (0x...)`. The linux-vdso and loader lines have no `=>`.
            let parts = line.components(separatedBy: " => ")
            guard parts.count == 2 else { continue }
            let name = parts[0].trimmingCharacters(in: .whitespaces)
            let target = parts[1].components(separatedBy: " (").first?.trimmingCharacters(in: .whitespaces) ?? ""
            if target == "not found" {
                missing.append(name)
            } else if target.hasPrefix("/"), !["/lib/", "/lib64/", "/usr/lib/"].contains(where: { target.hasPrefix($0) }) {
                libraries.append((name: name, path: target))
            }
        }
        return (libraries, missing)
        #else
        return ([], [])
        #endif
    }

    /// Copies the Linux libraries of `executable` into `folder` under the names the program loads them by (E19-S2-T3).
    public static func copyLinuxLibraries(executable: String, to folder: String) throws -> [String] {
        let fileManager = FileManager.default
        var copied: [String] = []
        for library in linuxLibraries(executable: executable).libraries {
            let destination = "\(folder)/\(library.name)"
            if fileManager.fileExists(atPath: destination) {
                try fileManager.removeItem(atPath: destination)
            }
            // Copy the file the path resolves to, not a link to it, so the folder stands alone.
            let source = URL(fileURLWithPath: library.path).resolvingSymlinksInPath().path
            try fileManager.copyItem(atPath: source, toPath: destination)
            copied.append(library.name)
        }
        return copied
    }

    /// Copies `executable` and the DLLs of each runtime folder into `folder`, replacing older copies. Returns the names
    /// of the files copied, the executable first.
    public static func copy(executable: String, runtimeFolders: [String], to folder: String) throws -> [String] {
        let fileManager = FileManager.default
        try fileManager.createDirectory(atPath: folder, withIntermediateDirectories: true)
        var sources = [executable]
        for runtimeFolder in runtimeFolders {
            sources += runtimeFileNames(in: runtimeFolder).map { "\(runtimeFolder)/\($0)" }
        }
        var copied: [String] = []
        for source in sources {
            let name = URL(fileURLWithPath: source).lastPathComponent
            let destination = "\(folder)/\(name)"
            if fileManager.fileExists(atPath: destination) {
                try fileManager.removeItem(atPath: destination)
            }
            try fileManager.copyItem(atPath: source, toPath: destination)
            copied.append(name)
        }
        return copied
    }
}

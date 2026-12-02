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

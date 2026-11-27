import Foundation

/// The modification dates of the Swift files under some folders, taken to detect edits (E19-S2, S4).
/// The canonical path of `path`, with every symlink resolved (macOS `/var` is `/private/var`). Returns `path` unchanged
/// when it does not exist.
func canonicalPath(_ path: String) -> String {
    #if os(Windows)
    // The Windows C library has no `realpath`. The path is used as given; symlinks are not resolved on Windows.
    return path
    #else
    guard let resolved = realpath(path, nil) else { return path }
    defer { free(resolved) }
    return String(cString: resolved)
    #endif
}

public struct SourceSnapshot: Equatable, Sendable {
    /// The modification date of each Swift file, by path.
    public let modified: [String: Date]

    /// Creates a snapshot from known dates.
    public init(modified: [String: Date]) {
        self.modified = modified
    }

    /// Reads the modification date of every `.swift` file under each root. Missing roots contribute nothing.
    public static func take(roots: [String]) -> SourceSnapshot {
        let fileManager = FileManager()
        var result: [String: Date] = [:]
        for root in roots {
            collect(directory: canonicalPath(root), into: &result, fileManager: fileManager)
        }
        return SourceSnapshot(modified: result)
    }

    /// Walks `directory` and records each `.swift` file. Hidden entries are skipped. This uses `contentsOfDirectory`
    /// rather than `FileManager.enumerator`, which returns nothing for these roots on Windows (FoundationEssentials).
    /// A path that is not a directory has no contents, so it is treated as a file.
    private static func collect(directory: String, into result: inout [String: Date], fileManager: FileManager) {
        guard let names = try? fileManager.contentsOfDirectory(atPath: directory) else { return }
        for name in names where !name.hasPrefix(".") {
            let path = directory.hasSuffix("/") ? directory + name : directory + "/" + name
            if name.hasSuffix(".swift") {
                let date = (try? URL(fileURLWithPath: path).resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate
                result[path] = date ?? .distantPast
            } else {
                collect(directory: path, into: &result, fileManager: fileManager)
            }
        }
    }

    /// The paths added, removed or modified between this snapshot and `later`, sorted.
    public func changes(to later: SourceSnapshot) -> [String] {
        let paths = Set(modified.keys).union(later.modified.keys)
        return paths.filter { modified[$0] != later.modified[$0] }.sorted()
    }
}

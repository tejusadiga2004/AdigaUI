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
            guard
                let enumerator = fileManager.enumerator(
                    at: URL(fileURLWithPath: canonicalPath(root)),
                    includingPropertiesForKeys: [.contentModificationDateKey],
                    options: [.skipsHiddenFiles])
            else { continue }
            for case let url as URL in enumerator where url.pathExtension == "swift" {
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                result[url.path] = date ?? .distantPast
            }
        }
        return SourceSnapshot(modified: result)
    }

    /// The paths added, removed or modified between this snapshot and `later`, sorted.
    public func changes(to later: SourceSnapshot) -> [String] {
        let paths = Set(modified.keys).union(later.modified.keys)
        return paths.filter { modified[$0] != later.modified[$0] }.sorted()
    }
}

import Foundation
import Testing

@testable import AdigaDevTools

/// A temporary folder that the test fills and removes.
private func makeScratchFolder() throws -> String {
    let folder = FileManager().temporaryDirectory
        .appendingPathComponent("adiga-snapshot-\(UUID().uuidString)")
    try FileManager().createDirectory(at: folder, withIntermediateDirectories: true)
    // The snapshot reports canonical paths (/private/var, not /var), so the expected paths must be canonical too.
    return canonicalPath(folder.path)
}

private func write(_ text: String, to path: String) throws {
    try text.write(toFile: path, atomically: true, encoding: .utf8)
}

@Suite struct SourceSnapshotTests {
    @Test func anUnchangedFolderHasNoChanges() throws {
        let folder = try makeScratchFolder()
        try write("let a = 1", to: "\(folder)/a.swift")
        let first = SourceSnapshot.take(roots: [folder])
        let second = SourceSnapshot.take(roots: [folder])
        #expect(first.changes(to: second).isEmpty)
    }

    @Test func aModifiedFileIsReported() throws {
        let folder = try makeScratchFolder()
        let path = "\(folder)/a.swift"
        try write("let a = 1", to: path)
        let before = SourceSnapshot.take(roots: [folder])
        try FileManager().setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: 60)], ofItemAtPath: path)
        let after = SourceSnapshot.take(roots: [folder])
        #expect(before.changes(to: after) == [path])
    }

    @Test func anAddedFileIsReported() throws {
        let folder = try makeScratchFolder()
        let before = SourceSnapshot.take(roots: [folder])
        let path = "\(folder)/new.swift"
        try write("let b = 2", to: path)
        #expect(before.changes(to: SourceSnapshot.take(roots: [folder])) == [path])
    }

    @Test func aRemovedFileIsReported() throws {
        let folder = try makeScratchFolder()
        let path = "\(folder)/gone.swift"
        try write("let c = 3", to: path)
        let before = SourceSnapshot.take(roots: [folder])
        try FileManager().removeItem(atPath: path)
        #expect(before.changes(to: SourceSnapshot.take(roots: [folder])) == [path])
    }

    @Test func nonSwiftFilesAreIgnored() throws {
        let folder = try makeScratchFolder()
        let before = SourceSnapshot.take(roots: [folder])
        try write("notes", to: "\(folder)/notes.txt")
        #expect(before.changes(to: SourceSnapshot.take(roots: [folder])).isEmpty)
    }

    @Test func aMissingRootIsSkipped() {
        #expect(SourceSnapshot.take(roots: ["/nonexistent-adiga-root"]).modified.isEmpty)
    }
}

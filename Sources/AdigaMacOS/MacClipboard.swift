#if canImport(AppKit)
import AppKit
import AdigaPlatform

/// The macOS plain-text clipboard, backed by an `NSPasteboard`. The general pasteboard is the system clipboard.
/// Pass another pasteboard to keep tests away from the user's clipboard.
@MainActor
public final class MacClipboard: Clipboard {
    private let pasteboard: NSPasteboard

    /// Creates a clipboard over `pasteboard`, which defaults to the system clipboard.
    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    /// The plain text on the pasteboard, or `nil` when it holds none.
    public func string() -> String? {
        pasteboard.string(forType: .string)
    }

    /// Clears the pasteboard and writes `value` as plain text.
    public func setString(_ value: String) {
        pasteboard.clearContents()
        pasteboard.setString(value, forType: .string)
    }
}
#endif

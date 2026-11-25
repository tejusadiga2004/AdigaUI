import AdigaFoundation

/// The platform's plain-text clipboard. Main thread only.
///
/// Not part of `PlatformHost` yet: the framework has no consumer until text input (E12). Embedders expose it directly.
@MainActor
public protocol Clipboard: AnyObject {
    /// The plain text on the clipboard, or `nil` when it holds no text.
    func string() -> String?
    /// Replaces the clipboard contents with `value`.
    func setString(_ value: String)
}

/// Cursor shapes an embedder can show. Each embedder maps a case to its own system cursor.
public enum CursorShape: Hashable, Sendable {
    case arrow
    case pointingHand
    case iBeam
    case crosshair
    case resizeHorizontal
    case resizeVertical
    case notAllowed
}

/// A host that can set the cursor shape directly, for hover (`MouseRegion`). Hosts that cannot set it do not conform,
/// and hover then leaves the cursor alone. Main thread only.
@MainActor
public protocol CursorSetting: AnyObject {
    /// Shows `shape` until the next call.
    func setCursor(_ shape: CursorShape)
}

/// A rectangle that shows `shape` while the pointer is inside it. Coordinates are logical points, origin at the top left.
public struct CursorRegion: Hashable, Sendable {
    public var rect: Rect
    public var shape: CursorShape

    public init(rect: Rect, shape: CursorShape) {
        self.rect = rect
        self.shape = shape
    }
}

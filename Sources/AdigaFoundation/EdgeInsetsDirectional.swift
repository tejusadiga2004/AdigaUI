/// The reading direction of text and layout (Flutter's TextDirection).
public enum TextDirection: Hashable, Sendable {
    /// Left to right. The start edge is the left.
    case ltr
    /// Right to left. The start edge is the right.
    case rtl
}

/// Insets given by reading order rather than by side: `start` and `end` swap sides in a right-to-left layout
/// (Flutter's EdgeInsetsDirectional). Resolve to `EdgeInsets` with `resolve(_:)`.
public struct EdgeInsetsDirectional: Hashable, Sendable {
    public var top: Double
    /// The inset at the start of the line: left in `ltr`, right in `rtl`.
    public var start: Double
    public var bottom: Double
    /// The inset at the end of the line: right in `ltr`, left in `rtl`.
    public var end: Double

    /// Zero on every side.
    public static let zero = EdgeInsetsDirectional(top: 0, start: 0, bottom: 0, end: 0)

    public init(top: Double, start: Double, bottom: Double, end: Double) {
        self.top = top
        self.start = start
        self.bottom = bottom
        self.end = end
    }

    /// The same inset on all four sides.
    public static func all(_ value: Double) -> EdgeInsetsDirectional {
        EdgeInsetsDirectional(top: value, start: value, bottom: value, end: value)
    }

    /// The side insets for `direction`.
    public func resolve(_ direction: TextDirection) -> EdgeInsets {
        switch direction {
        case .ltr:
            EdgeInsets(top: top, left: start, bottom: bottom, right: end)
        case .rtl:
            EdgeInsets(top: top, left: end, bottom: bottom, right: start)
        }
    }
}

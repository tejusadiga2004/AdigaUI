import Foundation

/// The storage box behind a widget's property wrapper (Design §4.7). Framework use only.
///
/// A box holds the value. A box that was created by a widget update forwards to the persistent box
/// that its element adopted at mount, so closures captured from any build read and write the same value.
@MainActor
internal protocol DynamicBox: AnyObject {
    /// The element that is marked dirty when the value changes. Weak. Set on the persistent box at mount.
    var owner: Element? { get set }

    /// The persistent box that holds the value: this box, or the box it forwards to.
    var root: any DynamicBox { get }

    /// Makes this box read and write the value held by `persistent`. Called on each widget update.
    /// Forwarding to itself is a no-op.
    func forward(to persistent: any DynamicBox)

    /// The value as JSON, when it can be saved (`Codable`), otherwise nil.
    func encodeSnapshot() -> Data?

    /// Replaces the value with one decoded from `data`, without marking the owner dirty. Returns false when the data does
    /// not decode or the box cannot be restored.
    func restoreSnapshot(_ data: Data) -> Bool
}

extension DynamicBox {
    func encodeSnapshot() -> Data? { nil }
    func restoreSnapshot(_ data: Data) -> Bool { false }
}

/// A property wrapper declared on a widget (Design §4.7). Framework use only.
@MainActor
internal protocol DynamicProperty {
    /// The box this wrapper value holds.
    var dynamicBox: any DynamicBox { get }
}

/// The `DynamicProperty` values stored in `widget`, in declaration order.
@MainActor
internal func dynamicProperties(of widget: any Widget) -> [any DynamicProperty] {
    reflectedFields(of: widget).compactMap { $0 as? any DynamicProperty }
}

/// The `ObservableModel` references stored directly in `widget`, in declaration order.
@MainActor
internal func observableModels(of widget: any Widget) -> [any ObservableModel] {
    reflectedFields(of: widget).compactMap { $0 as? any ObservableModel }
}

/// Stored field values of `widget`, read with `Mirror`. Reads only: nothing is written back into the widget.
/// Optional fields are unwrapped one level. Fields nested deeper are not visited.
@MainActor
private func reflectedFields(of widget: any Widget) -> [Any] {
    Mirror(reflecting: widget).children.map { child in
        let mirror = Mirror(reflecting: child.value)
        if mirror.displayStyle == .optional, let wrapped = mirror.children.first {
            return wrapped.value
        }
        return child.value
    }
}

import Foundation

/// Saved `@State` values, so a restarted app can pick up where the last run stopped (hot reload that keeps state).
///
/// Only `@State` whose value is `Codable` is saved. Each value is stored under the path of its element: the type of
/// every component from the root down, with each one's position among its siblings, and the index of the `@State`
/// within the component. After a code change, a component that is still at the same path with the same type gets its
/// value back. A value that no longer decodes (its type changed) is dropped, and the component starts fresh.
///
/// `AppRuntime` loads and writes the file named by the `ADIGA_STATE_FILE` environment variable. `adiga watch` sets it.
/// Not saved: `@State` of other types, `@Observable` models, `@Environment`, focus and scroll positions.
@MainActor
public final class StateRestoration {
    /// The environment variable that names the file holding the saved state.
    public static let environmentKey = "ADIGA_STATE_FILE"

    /// The values waiting to be restored, by path.
    public private(set) var saved: [String: Data]

    /// Creates a store holding `saved`.
    public init(saved: [String: Data] = [:]) {
        self.saved = saved
    }

    /// Reads the saved values from `data`, a JSON object from `encode(_:)`. Returns an empty store when the data is not
    /// that, so a damaged file never stops the app.
    public static func decode(_ data: Data) -> StateRestoration {
        let values = (try? JSONDecoder().decode([String: Data].self, from: data)) ?? [:]
        return StateRestoration(saved: values)
    }

    /// The JSON for `values`, with sorted keys so equal states give equal bytes.
    public static func encode(_ values: [String: Data]) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(values)
    }

    /// The path of the `index`th `@State` of `element`.
    static func path(of element: Element, index: Int) -> String {
        var parts: [String] = []
        var current: Element? = element
        while let node = current {
            let type = String(describing: Swift.type(of: node.widget))
            parts.append(node.slot.map { "\(type)[\($0)]" } ?? type)
            current = node.parent
        }
        return parts.reversed().joined(separator: "/") + "#\(index)"
    }

    /// Gives the saved value for each box of `element` that has one. Called when the element mounts, before it builds.
    func restore(_ boxes: [any DynamicBox], into element: Element) {
        guard !saved.isEmpty else { return }
        for (index, box) in boxes.enumerated() {
            let key = Self.path(of: element, index: index)
            if let data = saved[key] {
                _ = box.restoreSnapshot(data)
            }
        }
    }

    /// The current values of every saved-able `@State` in the tree under `root`, by path.
    public static func snapshot(of root: Element?) -> [String: Data] {
        var values: [String: Data] = [:]
        func visit(_ element: Element) {
            if let component = element as? ComponentElement {
                for (index, box) in component.stateBoxes.enumerated() {
                    if let data = box.encodeSnapshot() {
                        values[path(of: element, index: index)] = data
                    }
                }
            }
            element.visitChildren(visit)
        }
        if let root { visit(root) }
        return values
    }
}

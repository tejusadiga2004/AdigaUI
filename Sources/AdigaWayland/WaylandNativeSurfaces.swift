#if os(Linux)
import AdigaFoundation
import AdigaPlatform
import CWayland

/// Native `wl_surface`s that sit beneath a window's own, one per `NativeWidget` (an external renderer's EGL or Vulkan
/// surface, a video surface). Each is a `wl_subsurface` of the window's surface, placed below it.
///
/// The window's frame is premultiplied ARGB, so where it is transparent (the hole a `NativeWidget` cuts) the compositor
/// shows the subsurface. Position changes are applied by the compositor when the window's surface next commits, which
/// is the commit that presents the same frame, so a layer moves together with its hole.
///
/// The host gives each native surface an empty input region, so every pointer event goes to the window and the
/// framework routes it (`NativeWidget.onPointer`). A compositor cannot clip a subsurface, so a clip above the widget is
/// not applied: the surface shows whole, and is hidden only when the clip leaves nothing of the widget.
///
/// Main thread only, with the connection.
final class WaylandNativeSurfaces {
    private struct Entry {
        var surface: OpaquePointer
        var subsurface: OpaquePointer
    }

    /// Where a hidden surface goes. A subsurface cannot be unmapped by its parent, so it is moved off every output.
    static let hiddenPosition: Int32 = -20_000

    private let connection: WaylandConnection
    private let parent: OpaquePointer
    private var entries: [String: Entry] = [:]

    /// Called with a native widget's rectangle in logical points (origin at the window's top left) each time it is
    /// placed. Multiply by the window's scale for device pixels, so the content can size its buffer.
    var onPlaced: ((String, Rect) -> Void)?

    init(connection: WaylandConnection, parent: OpaquePointer) {
        self.connection = connection
        self.parent = parent
    }

    deinit {
        for entry in entries.values {
            wl_subsurface_destroy(entry.subsurface)
        }
    }

    /// Makes `surface` a subsurface below the window's surface and keys it by `id`. Returns false when the compositor
    /// has no `wl_subcompositor`. Replaces a surface already under `id`.
    ///
    /// `synchronized` true holds the surface's own commits until the window commits, so its content and the hole change
    /// together. False (the default) lets the content update on its own commits, which suits an animation that runs
    /// independently. Positions always follow the window's commit.
    func attach(_ surface: OpaquePointer, id: String, synchronized: Bool) -> Bool {
        guard let subcompositor = connection.subcompositor,
            let subsurface = wl_subcompositor_get_subsurface(subcompositor, surface, parent)
        else { return false }
        detach(id: id)
        wl_subsurface_place_below(subsurface, parent)
        if synchronized {
            wl_subsurface_set_sync(subsurface)
        } else {
            wl_subsurface_set_desync(subsurface)
        }
        wl_subsurface_set_position(subsurface, Self.hiddenPosition, Self.hiddenPosition)
        // An empty input region: the window keeps every pointer event and the framework forwards them.
        if let compositor = connection.compositor, let region = wl_compositor_create_region(compositor) {
            wl_surface_set_input_region(surface, region)
            wl_region_destroy(region)
            wl_surface_commit(surface)
        }
        entries[id] = Entry(surface: surface, subsurface: subsurface)
        return true
    }

    /// Takes the surface out of the window. The surface itself stays the caller's.
    func detach(id: String) {
        guard let entry = entries.removeValue(forKey: id) else { return }
        wl_subsurface_destroy(entry.subsurface)
    }

    /// Switches a surface between synchronized and independent commits.
    func setSynchronized(_ synchronized: Bool, id: String) {
        guard let entry = entries[id] else { return }
        if synchronized {
            wl_subsurface_set_sync(entry.subsurface)
        } else {
            wl_subsurface_set_desync(entry.subsurface)
        }
    }

    /// Positions each surface at its widget, and hides the ones with no widget. The compositor applies the positions at
    /// the window's next commit.
    func place(_ layers: [NativeLayerDescriptor]) {
        var placed = Set<String>()
        for layer in layers {
            guard let entry = entries[layer.id], layer.visibleRect != nil else { continue }
            wl_subsurface_set_position(
                entry.subsurface, Int32(layer.rect.left.rounded()), Int32(layer.rect.top.rounded()))
            onPlaced?(layer.id, layer.rect)
            placed.insert(layer.id)
        }
        for (id, entry) in entries where !placed.contains(id) {
            wl_subsurface_set_position(entry.subsurface, Self.hiddenPosition, Self.hiddenPosition)
        }
    }
}
#endif

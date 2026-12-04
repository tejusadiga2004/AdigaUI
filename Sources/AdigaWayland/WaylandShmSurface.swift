#if os(Linux)
import CWayland
#if canImport(Glibc)
import Glibc
#endif
import AdigaRenderer
import Synchronization

/// A pool of `wl_shm` buffers in one shared-memory file, with a slot per buffer. A slot is busy from the time it is
/// committed until the compositor sends `wl_buffer.release` (E17-S1-T11).
private final class ShmBufferPool {
    let width: Int
    let height: Int
    let stride: Int
    private let slotBytes: Int
    private let fd: Int32
    private let memory: UnsafeMutableRawPointer
    private let pool: OpaquePointer
    private(set) var buffers: [OpaquePointer] = []
    private(set) var busy: [Bool]
    private let listener: ListenerStorage<wl_buffer_listener>

    init(shm: OpaquePointer, width: Int, height: Int, slots: Int) throws {
        self.width = width
        self.height = height
        stride = width * 4
        slotBytes = stride * height
        busy = Array(repeating: false, count: slots)
        let total = slotBytes * slots

        // An anonymous shared-memory object: create it, unlink the name at once, keep the descriptor.
        let name = "/adiga-shm-\(getpid())-\(ShmBufferPool.nextName())"
        let descriptor = shm_open(name, O_RDWR | O_CREAT | O_EXCL, 0o600)
        guard descriptor >= 0 else { throw WaylandError.missingGlobal("shm_open") }
        shm_unlink(name)
        guard ftruncate(descriptor, off_t(total)) == 0 else {
            close(descriptor)
            throw WaylandError.missingGlobal("ftruncate")
        }
        guard let mapped = mmap(nil, total, PROT_READ | PROT_WRITE, MAP_SHARED, descriptor, 0),
            mapped != UnsafeMutableRawPointer(bitPattern: -1)
        else {
            close(descriptor)
            throw WaylandError.missingGlobal("mmap")
        }
        fd = descriptor
        memory = mapped

        guard let pool = wl_shm_create_pool(shm, fd, Int32(total)) else {
            munmap(memory, total)
            close(fd)
            throw WaylandError.missingGlobal("wl_shm_create_pool")
        }
        self.pool = pool

        listener = ListenerStorage(wl_buffer_listener(release: { data, buffer in
            guard let data else { return }
            let pool = Unmanaged<ShmBufferPool>.fromOpaque(data).takeUnretainedValue()
            pool.handleRelease(buffer)
        }))

        for slot in 0..<slots {
            guard let buffer = wl_shm_pool_create_buffer(
                pool, Int32(slot * slotBytes), Int32(width), Int32(height), Int32(stride),
                WL_SHM_FORMAT_ARGB8888.rawValue)
            else {
                throw WaylandError.missingGlobal("wl_shm_pool_create_buffer")
            }
            wl_buffer_add_listener(buffer, listener.pointer, Unmanaged.passUnretained(self).toOpaque())
            buffers.append(buffer)
        }
    }

    deinit {
        for buffer in buffers { wl_buffer_destroy(buffer) }
        wl_shm_pool_destroy(pool)
        munmap(memory, slotBytes * busy.count)
        close(fd)
    }

    /// The first slot the compositor is not using, or nil when every slot is busy.
    func freeSlot() -> Int? {
        busy.firstIndex(of: false)
    }

    /// The pixel memory of one slot.
    func slotPointer(_ slot: Int) -> UnsafeMutableRawPointer {
        memory + slot * slotBytes
    }

    func markBusy(_ slot: Int) {
        busy[slot] = true
    }

    private func handleRelease(_ buffer: OpaquePointer?) {
        guard let index = buffers.firstIndex(where: { $0 == buffer }) else { return }
        busy[index] = false
    }

    private static let counter = Mutex<Int>(0)
    private static func nextName() -> Int {
        counter.withLock { value in
            value += 1
            return value
        }
    }
}

/// `RenderSurface` for a Wayland window: rasterized frames go into a `wl_shm` buffer and are committed to the
/// window's `wl_surface` (E17-S1-T11). Two buffers let the next frame be drawn while the compositor still reads the
/// last one. When both are busy the frame is dropped and counted.
///
/// Presented frames are premultiplied ARGB8888 (the `wl_shm` format), converted from the framebuffer's straight alpha.
/// The scale comes from the window's preferred scale (E17-S1-T7): the host draws at `configuredSize * scale` device
/// pixels, and the viewport shows them at the logical size. Not thread-safe.
public final class WaylandShmSurface: RenderSurface, @unchecked Sendable {
    private let connection: WaylandConnection
    /// Keeps the window (and its `wl_surface`) alive while the surface presents into it.
    private let window: WaylandWindow
    private var pool: ShmBufferPool?
    private var currentWidth: Int
    private var currentHeight: Int

    /// Frames committed to the compositor.
    public private(set) var committedFrames = 0
    /// Frames skipped because every buffer was still busy.
    public private(set) var droppedFrames = 0
    /// True when the next `present` will not drop a frame: a buffer is free, or no pool exists yet. Tests use it to wait
    /// for the compositor's releases rather than assume they have arrived.
    public var hasFreeBuffer: Bool { pool?.freeSlot() != nil || pool == nil }

    /// The size in device pixels, so the runtime draws at the window's scale. `currentWidth` is in logical points.
    public var descriptor: NativeSurfaceDescriptor {
        NativeSurfaceDescriptor(
            kind: .waylandSurface,
            width: WaylandScaleRules.pixelSize(logical: currentWidth, scale: window.scale),
            height: WaylandScaleRules.pixelSize(logical: currentHeight, scale: window.scale),
            scale: window.scale)
    }

    /// Creates the surface for `window`. The pool is allocated on the first `present` (or when the size changes).
    public init(connection: WaylandConnection, window: WaylandWindow) {
        self.connection = connection
        self.window = window
        currentWidth = window.configuredSize?.width ?? 0
        currentHeight = window.configuredSize?.height ?? 0
    }

    public func present(_ framebuffer: Framebuffer) {
        guard framebuffer.width > 0, framebuffer.height > 0, let shm = connection.shm, !window.isClosed else { return }
        // Process buffer releases that arrived since the last frame.
        _ = wl_display_dispatch_pending(connection.display)

        if pool == nil || pool?.width != framebuffer.width || pool?.height != framebuffer.height {
            do {
                // Old buffers are destroyed with the old pool. The compositor drops its use of them on destroy.
                pool = try ShmBufferPool(shm: shm, width: framebuffer.width, height: framebuffer.height, slots: 2)
            } catch {
                droppedFrames += 1
                return
            }
            // The framebuffer is in device pixels; `currentWidth` is in logical points.
            currentWidth = WaylandScaleRules.logicalSize(pixels: framebuffer.width, scale: window.scale)
            currentHeight = WaylandScaleRules.logicalSize(pixels: framebuffer.height, scale: window.scale)
        }
        guard let pool, let slot = pool.freeSlot(), let buffer = pool.buffers[slot] as OpaquePointer? else {
            droppedFrames += 1
            return
        }

        Self.encodePremultipliedARGB(framebuffer, into: pool.slotPointer(slot), stride: pool.stride)
        wl_surface_attach(window.surface, buffer, 0, 0)
        if let viewport = window.viewport {
            // The buffer is in device pixels; the viewport tells the compositor the logical size to show it at.
            let logicalWidth = WaylandScaleRules.logicalSize(pixels: framebuffer.width, scale: window.scale)
            let logicalHeight = WaylandScaleRules.logicalSize(pixels: framebuffer.height, scale: window.scale)
            wp_viewport_set_destination(viewport, Int32(logicalWidth), Int32(logicalHeight))
        }
        wl_surface_damage_buffer(window.surface, 0, 0, Int32(framebuffer.width), Int32(framebuffer.height))
        wl_surface_commit(window.surface)
        pool.markBusy(slot)
        committedFrames += 1
        _ = wl_display_flush(connection.display)
    }

    /// Writes the framebuffer as premultiplied ARGB8888 (little-endian bytes B, G, R, A per pixel).
    /// Exposed for tests.
    public static func encodePremultipliedARGB(_ framebuffer: Framebuffer, into destination: UnsafeMutableRawPointer, stride: Int) {
        let bytes = destination.assumingMemoryBound(to: UInt8.self)
        let source = framebuffer.pixels
        for y in 0..<framebuffer.height {
            for x in 0..<framebuffer.width {
                let s = (y * framebuffer.width + x) * 4
                let d = y * stride + x * 4
                let alpha = source[s + 3]
                bytes[d] = premultiply(source[s + 2], alpha)
                bytes[d + 1] = premultiply(source[s + 1], alpha)
                bytes[d + 2] = premultiply(source[s], alpha)
                bytes[d + 3] = alpha
            }
        }
    }

    /// `channel * alpha / 255`, rounded.
    public static func premultiply(_ channel: UInt8, _ alpha: UInt8) -> UInt8 {
        UInt8((Int(channel) * Int(alpha) + 127) / 255)
    }
}
#endif

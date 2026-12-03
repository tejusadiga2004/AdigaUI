#if os(Linux)
import AdigaPlatform
import CWayland
#if canImport(Glibc)
import Glibc
#endif

/// Plain-text clipboard for a Wayland seat (E17-S1-T8), through `wl_data_device` (the selection).
///
/// - `setString` offers the text as a selection source. The text is kept here, so `string()` returns it without going
///   through the compositor.
/// - `string()` reads the selection from another client: the offer's text is received through a pipe, and the read
///   stops after `readTimeout` without data, so a source that never writes cannot block the app for good.
/// - `setString` needs a recent input serial, so it uses `connection.lastInputSerial`. If the compositor refuses the
///   selection, `string()` still returns the text the app set.
///
/// The clipboard's state and Wayland objects. `WaylandClipboard` (main actor, conforms to `Clipboard`) forwards to it.
/// This type is not main-actor isolated, so its `deinit` can release the Wayland objects.
final class WaylandClipboardCore {
    static let textMimeTypes = ["text/plain;charset=utf-8", "text/plain"]
    /// How long `string()` waits for a foreign source to write.
    var readTimeoutMilliseconds: Int32 = 2000

    /// A data offer from the compositor, with the MIME types it lists. Kept alive while the device holds it.
    private final class Offer {
        let proxy: OpaquePointer
        var mimeTypes: [String] = []
        let listener: ListenerStorage<wl_data_offer_listener>

        init(proxy: OpaquePointer, listener: ListenerStorage<wl_data_offer_listener>) {
            self.proxy = proxy
            self.listener = listener
        }
    }

    private let connection: WaylandConnection
    private var device: OpaquePointer?
    private var deviceListener: ListenerStorage<wl_data_device_listener>?
    /// Offers the device has announced and not yet replaced. Only the current selection is kept.
    private var offers: [Offer] = []
    private var selection: Offer?

    private var ownSource: OpaquePointer?
    private var ownSourceListener: ListenerStorage<wl_data_source_listener>?
    private var ownText: String?

    /// Fails when the seat has no data device manager or no seat.
    init(connection: WaylandConnection) throws {
        self.connection = connection
        guard let manager = connection.dataDeviceManager, let seat = connection.seat else {
            throw WaylandError.missingGlobal("wl_data_device_manager or wl_seat")
        }
        guard let device = wl_data_device_manager_get_data_device(manager, seat) else {
            throw WaylandError.missingGlobal("wl_data_device_manager_get_data_device")
        }
        self.device = device
        let storage = ListenerStorage(Self.makeDeviceListener())
        deviceListener = storage
        wl_data_device_add_listener(device, storage.pointer, Unmanaged.passUnretained(self).toOpaque())
    }

    deinit {
        if let ownSource { wl_data_source_destroy(ownSource) }
        for offer in offers { wl_data_offer_destroy(offer.proxy) }
        if let device { wl_data_device_release(device) }
    }

    func string() -> String? {
        if let ownText { return ownText }
        guard let selection else { return nil }
        return readText(from: selection)
    }

    func setString(_ value: String) {
        guard let manager = connection.dataDeviceManager, let device else { return }
        if let previous = ownSource { wl_data_source_destroy(previous) }

        guard let source = wl_data_device_manager_create_data_source(manager) else { return }
        for mime in Self.textMimeTypes {
            wl_data_source_offer(source, mime)
        }
        let storage = ListenerStorage(Self.makeSourceListener())
        ownSourceListener = storage
        wl_data_source_add_listener(source, storage.pointer, Unmanaged.passUnretained(self).toOpaque())
        ownSource = source
        ownText = value
        wl_data_device_set_selection(device, source, connection.lastInputSerial)
        _ = wl_display_flush(connection.display)
    }

    // MARK: Reading a foreign selection

    private func readText(from offer: Offer) -> String? {
        guard let mime = Self.textMimeTypes.first(where: { offer.mimeTypes.contains($0) }) else { return nil }
        var fds: [Int32] = [0, 0]
        guard pipe(&fds) == 0 else { return nil }
        let readEnd = fds[0]
        let writeEnd = fds[1]

        wl_data_offer_receive(offer.proxy, mime, writeEnd)
        // The source writes to its own copy of the descriptor. Closing ours lets the read end see end of file.
        close(writeEnd)
        _ = wl_display_flush(connection.display)

        var bytes: [UInt8] = []
        var chunk = [UInt8](repeating: 0, count: 4096)
        while true {
            var pending = pollfd(fd: readEnd, events: Int16(POLLIN), revents: 0)
            guard poll(&pending, 1, readTimeoutMilliseconds) > 0 else { break }
            let count = chunk.withUnsafeMutableBytes { read(readEnd, $0.baseAddress, $0.count) }
            if count <= 0 { break }
            bytes += chunk[0..<count]
        }
        close(readEnd)
        return String(decoding: bytes, as: UTF8.self)
    }

    // MARK: Listener callbacks

    private func handleDataOffer(_ id: OpaquePointer?) {
        guard let id else { return }
        let storage = ListenerStorage(Self.makeOfferListener())
        let offer = Offer(proxy: id, listener: storage)
        offers.append(offer)
        wl_data_offer_add_listener(id, storage.pointer, Unmanaged.passUnretained(offer).toOpaque())
    }

    private func handleSelection(_ id: OpaquePointer?) {
        // Keep the new selection, and destroy the offers it replaces (the compositor will not reuse them).
        let next = id.flatMap { proxy in offers.first { $0.proxy == proxy } }
        for offer in offers where offer !== next {
            wl_data_offer_destroy(offer.proxy)
        }
        offers = next.map { [$0] } ?? []
        selection = next
    }

    private func handleSourceCancelled(_ source: OpaquePointer?) {
        guard source == ownSource else { return }
        wl_data_source_destroy(source)
        ownSource = nil
        ownSourceListener = nil
        ownText = nil
    }

    private func handleSend(_ source: OpaquePointer?, mime: String, fd: Int32) {
        defer { close(fd) }
        guard source == ownSource, let text = ownText, Self.textMimeTypes.contains(mime) else { return }
        var bytes = Array(text.utf8)
        var offset = 0
        while offset < bytes.count {
            let written = bytes.withUnsafeMutableBytes { write(fd, $0.baseAddress! + offset, $0.count - offset) }
            if written <= 0 { break }
            offset += written
        }
    }

    private static func makeDeviceListener() -> wl_data_device_listener {
        wl_data_device_listener(
            data_offer: { data, _, id in
                guard let data else { return }
                Unmanaged<WaylandClipboardCore>.fromOpaque(data).takeUnretainedValue().handleDataOffer(id)
            },
            // Drag and drop is not implemented, so these events are ignored.
            enter: { _, _, _, _, _, _, _ in },
            leave: { _, _ in },
            motion: { _, _, _, _, _ in },
            drop: { _, _ in },
            selection: { data, _, id in
                guard let data else { return }
                Unmanaged<WaylandClipboardCore>.fromOpaque(data).takeUnretainedValue().handleSelection(id)
            }
        )
    }

    private static func makeOfferListener() -> wl_data_offer_listener {
        wl_data_offer_listener(
            offer: { data, _, mime in
                guard let data, let mime else { return }
                let offer = Unmanaged<Offer>.fromOpaque(data).takeUnretainedValue()
                offer.mimeTypes.append(String(cString: mime))
            },
            // Drag-and-drop actions are not used.
            source_actions: { _, _, _ in },
            action: { _, _, _ in }
        )
    }

    private static func makeSourceListener() -> wl_data_source_listener {
        wl_data_source_listener(
            // The target is the drop target's MIME type, used in drag and drop only.
            target: { _, _, _ in },
            send: { data, source, mime, fd in
                guard let data, let mime else {
                    if fd >= 0 { close(fd) }
                    return
                }
                let clipboard = Unmanaged<WaylandClipboardCore>.fromOpaque(data).takeUnretainedValue()
                clipboard.handleSend(source, mime: String(cString: mime), fd: fd)
            },
            cancelled: { data, source in
                guard let data else { return }
                Unmanaged<WaylandClipboardCore>.fromOpaque(data).takeUnretainedValue().handleSourceCancelled(source)
            },
            dnd_drop_performed: { _, _ in },
            dnd_finished: { _, _ in },
            action: { _, _, _ in }
        )
    }
}

/// The platform clipboard for a Wayland window (E17-S1-T8). Main actor, as `Clipboard` requires. The Wayland work is in
/// `WaylandClipboardCore`.
@MainActor
public final class WaylandClipboard: Clipboard {
    private let core: WaylandClipboardCore

    /// Fails when the seat has no data device manager or no seat.
    public init(connection: WaylandConnection) throws {
        core = try WaylandClipboardCore(connection: connection)
    }

    /// How long a paste waits for another client's data before giving up.
    public var readTimeoutMilliseconds: Int32 {
        get { core.readTimeoutMilliseconds }
        set { core.readTimeoutMilliseconds = newValue }
    }

    public func string() -> String? {
        core.string()
    }

    public func setString(_ value: String) {
        core.setString(value)
    }
}
#endif

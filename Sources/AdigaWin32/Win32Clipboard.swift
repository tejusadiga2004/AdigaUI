// The Win32 plain-text clipboard: Unicode text through OpenClipboard. Windows only; the file compiles to nothing
// elsewhere.

#if os(Windows)
import AdigaPlatform
import WinSDK

/// The system clipboard as plain text (CF_UNICODETEXT). Main thread only.
@MainActor
public final class Win32Clipboard: Clipboard {
    public init() {}

    /// The plain text on the clipboard, or `nil` when it holds no text or the clipboard is busy.
    public func string() -> String? {
        guard OpenClipboard(nil) else { return nil }
        defer { CloseClipboard() }
        guard let handle = GetClipboardData(UINT(CF_UNICODETEXT)) else { return nil }
        guard let locked = GlobalLock(handle) else { return nil }
        defer { GlobalUnlock(handle) }
        return String(decodingCString: locked.assumingMemoryBound(to: UInt16.self), as: UTF16.self)
    }

    /// Replaces the clipboard contents with `value` as plain text. Does nothing when the clipboard is busy.
    public func setString(_ value: String) {
        let units = Array(value.utf16) + [0]
        let byteCount = units.count * MemoryLayout<UInt16>.size
        guard OpenClipboard(nil) else { return }
        defer { CloseClipboard() }
        EmptyClipboard()
        guard let memory = GlobalAlloc(UINT(GMEM_MOVEABLE), SIZE_T(byteCount)) else { return }
        guard let locked = GlobalLock(memory) else {
            GlobalFree(memory)
            return
        }
        units.withUnsafeBytes { bytes in
            locked.copyMemory(from: bytes.baseAddress!, byteCount: byteCount)
        }
        GlobalUnlock(memory)
        // On success the system owns the memory; on failure it is ours to free.
        if SetClipboardData(UINT(CF_UNICODETEXT), memory) == nil {
            GlobalFree(memory)
        }
    }
}
#endif

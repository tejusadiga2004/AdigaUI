// Win32 embedder (E16-S1, M1 subset): one window, mouse and resize input, DPI scaling, a DwmFlush-based vsync
// source, and presentation with Direct3D 12 (default) or CPU StretchDIBits. Windows only. The module is empty elsewhere.
//
// Threads:
// - Main thread: runs `dispatchMain()`, so Swift's main actor, the app runtime and `DispatchQueue.main` work.
// - UI thread: creates the window and runs the Win32 message loop. It only touches Sendable state.
// - Vsync thread: waits on `DwmFlush` and hands callbacks to the main queue.
//
// Not yet: keyboard events, clipboard and cursors, and live-resize throttling.

#if os(Windows)
import AdigaFoundation
import AdigaPlatform
import AdigaRenderer
import AdigaSkia
import Dispatch
import Synchronization
import WinSDK

/// Monotonic time since an arbitrary start, from QueryPerformanceCounter.
private func clockNow() -> Duration {
    var counter = LARGE_INTEGER()
    var frequency = LARGE_INTEGER()
    QueryPerformanceCounter(&counter)
    QueryPerformanceFrequency(&frequency)
    return .seconds(Double(counter.QuadPart) / Double(frequency.QuadPart))
}

private final class ThreadBox: Sendable {
    let body: @Sendable () -> Void

    init(body: @escaping @Sendable () -> Void) {
        self.body = body
    }
}

/// Runs a closure on a new OS thread. The thread ends when the closure returns.
private func startThread(_ body: @escaping @Sendable () -> Void) {
    let box = Unmanaged.passRetained(ThreadBox(body: body)).toOpaque()
    guard
        let thread = CreateThread(
            nil, 0,
            { arg in
                let box = Unmanaged<ThreadBox>.fromOpaque(arg!).takeRetainedValue()
                box.body()
                return 0
            }, box, 0, nil)
    else {
        Unmanaged<ThreadBox>.fromOpaque(box).release()
        fatalError("Win32Host: CreateThread failed with \(GetLastError())")
    }
    CloseHandle(thread)
}

/// Vsync from `DwmFlush`, which returns once per desktop composition. Callbacks run on the main queue, the same
/// thread as the rest of the app, like the macOS display link.
final class Win32Vsync: VsyncSource, Sendable {
    private let pending = Mutex<[@Sendable (Duration) -> Void]>([])

    func requestCallback(_ callback: @escaping @Sendable (Duration) -> Void) {
        pending.withLock { $0.append(callback) }
    }

    /// Starts the thread that waits for compositions. Call once.
    func start() {
        startThread { [self] in self.waitForCompositions() }
    }

    private func waitForCompositions() {
        while true {
            // DwmFlush blocks until the next composition. If composition is off it returns at once, so pause.
            if DwmFlush() < 0 {
                Sleep(16)
            }
            guard pending.withLock({ !$0.isEmpty }) else { continue }
            DispatchQueue.main.async { [self] in
                let time = clockNow()
                for callback in self.takePending() {
                    callback(time)
                }
            }
        }
    }

    private func takePending() -> [@Sendable (Duration) -> Void] {
        pending.withLock { list in
            let taken = list
            list = []
            return taken
        }
    }
}

/// Runs work on the main queue, like the macOS run loop.
final class Win32RunLoop: AdigaFoundation.RunLoop, Sendable {
    func post(_ work: @escaping @Sendable () -> Void) {
        DispatchQueue.main.async(execute: work)
    }

    func postAfter(_ delay: Duration, _ work: @escaping @Sendable () -> Void) {
        let parts = delay.components
        let nanoseconds = Int(parts.seconds) * 1_000_000_000 + Int(parts.attoseconds / 1_000_000_000)
        DispatchQueue.main.asyncAfter(deadline: .now() + .nanoseconds(nanoseconds), execute: work)
    }
}

/// BGRA bytes in top-down order, as `StretchDIBits` expects. Alpha is opaque because the window has no per-pixel
/// alpha.
struct BGRAFrame: Sendable {
    let width: Int
    let height: Int
    let pixels: [UInt8]

    init(_ framebuffer: Framebuffer) {
        width = framebuffer.width
        height = framebuffer.height
        var bgra = [UInt8](repeating: 255, count: framebuffer.pixels.count)
        framebuffer.pixels.withUnsafeBufferPointer { source in
            bgra.withUnsafeMutableBufferPointer { target in
                for i in stride(from: 0, to: source.count, by: 4) {
                    target[i] = source[i + 2]
                    target[i + 1] = source[i + 1]
                    target[i + 2] = source[i]
                }
            }
        }
        pixels = bgra
    }
}

/// A `RenderSurface` that copies each framebuffer into the window. `present(_:)` stores the frame and asks the
/// window to repaint; the UI thread draws it in WM_PAINT. The window handle is stored as an integer so the
/// surface stays Sendable.
public final class Win32Surface: RenderSurface, @unchecked Sendable {
    public let descriptor: NativeSurfaceDescriptor
    private let window = Mutex<Int>(0)
    private let lastFrame = Mutex<BGRAFrame?>(nil)

    init(descriptor: NativeSurfaceDescriptor, window handle: HWND) {
        self.descriptor = descriptor
        window.withLock { $0 = Int(bitPattern: handle) }
    }

    public func present(_ framebuffer: Framebuffer) {
        lastFrame.withLock { $0 = BGRAFrame(framebuffer) }
        if let handle = Win32Surface.handle(window.withLock { $0 }) {
            InvalidateRect(handle, nil, false)
        }
    }

    /// Draws the last presented frame. Runs on the UI thread, from WM_PAINT.
    func repaint(into hdc: HDC?, handle: HWND) {
        guard let frame = lastFrame.withLock({ $0 }) else { return }
        var clientRect = RECT()
        GetClientRect(handle, &clientRect)
        var info = BITMAPINFO()
        info.bmiHeader.biSize = DWORD(MemoryLayout<BITMAPINFOHEADER>.size)
        info.bmiHeader.biWidth = LONG(frame.width)
        // A negative height makes the bitmap top-down, matching the framebuffer's origin.
        info.bmiHeader.biHeight = LONG(-frame.height)
        info.bmiHeader.biPlanes = 1
        info.bmiHeader.biBitCount = 32
        info.bmiHeader.biCompression = DWORD(BI_RGB)
        frame.pixels.withUnsafeBytes { bytes in
            _ = StretchDIBits(
                hdc,
                0, 0, clientRect.right - clientRect.left, clientRect.bottom - clientRect.top,
                0, 0, LONG(frame.width), LONG(frame.height),
                bytes.baseAddress, &info, UINT(DIB_RGB_COLORS), DWORD(SRCCOPY))
        }
    }

    private static func handle(_ bits: Int) -> HWND? {
        UnsafeMutablePointer<HWND__>(bitPattern: bits)
    }
}

/// The window and its message handling. The window procedure reaches it through the window's user data.
/// It runs on the UI thread, so it holds only Sendable state and never touches the main actor.
final class Win32Window: Sendable {
    private let input: AsyncStream<PlatformEvent>.Continuation
    private let handle = Mutex<Int>(0)
    private let surface = Mutex<Win32Surface?>(nil)
    private let leaveTracker = Mutex(MouseLeaveTracker())
    private let liveResize = Mutex(LiveResizeState())
    /// Asks for a callback at the next composition, on the main queue. Set from `Win32Host`.
    private let requestFrameCallback: @Sendable (@escaping @Sendable (Duration) -> Void) -> Void

    init(
        input: AsyncStream<PlatformEvent>.Continuation,
        requestFrameCallback: @escaping @Sendable (@escaping @Sendable (Duration) -> Void) -> Void
    ) {
        self.input = input
        self.requestFrameCallback = requestFrameCallback
    }

    /// Creates the window and runs its message loop. Call on the UI thread. Signals `ready` once the window exists.
    func runMessageLoop(config: WindowConfig, ready: DispatchSemaphore) {
        let instance = GetModuleHandleW(nil)
        let className = "AdigaWindow"
        // IDC_ARROW is the resource id 32512, passed as an integer resource pointer.
        let cursor = LoadCursorW(nil, UnsafePointer<WCHAR>(bitPattern: 32512))
        className.withCString(encodedAs: UTF16.self) { name in
            var windowClass = WNDCLASSEXW()
            windowClass.cbSize = UINT(MemoryLayout<WNDCLASSEXW>.size)
            windowClass.style = UINT(CS_HREDRAW | CS_VREDRAW)
            windowClass.lpfnWndProc = windowProcedure
            windowClass.hInstance = instance
            windowClass.hCursor = cursor
            windowClass.lpszClassName = name
            RegisterClassExW(&windowClass)
        }

        // The config size is in logical points. Scale it by the system DPI so the client area has that size on
        // screen, and size the frame for that DPI.
        let dpi = GetDpiForSystem()
        let scale = Double(dpi) / 96
        let style = DWORD(WS_OVERLAPPEDWINDOW)
        var rect = RECT(
            left: 0, top: 0,
            right: LONG((Double(config.width) * scale).rounded()),
            bottom: LONG((Double(config.height) * scale).rounded()))
        AdjustWindowRectExForDpi(&rect, style, false, 0, dpi)

        let created = className.withCString(encodedAs: UTF16.self) { name in
            config.title.withCString(encodedAs: UTF16.self) { title in
                CreateWindowExW(
                    0, name, title, style,
                    CW_USEDEFAULT, CW_USEDEFAULT, rect.right - rect.left, rect.bottom - rect.top,
                    nil, nil, instance, nil)
            }
        }
        guard let created else {
            fatalError("Win32Host: CreateWindowExW failed with \(GetLastError())")
        }
        SetWindowLongPtrW(created, GWLP_USERDATA, LONG_PTR(Int(bitPattern: Unmanaged.passUnretained(self).toOpaque())))
        handle.withLock { $0 = Int(bitPattern: created) }
        ShowWindow(created, SW_SHOWDEFAULT)
        UpdateWindow(created)
        ready.signal()

        var message = MSG()
        while GetMessageW(&message, nil, 0, 0) {
            TranslateMessage(&message)
            DispatchMessageW(&message)
        }
    }

    var windowHandle: HWND? {
        UnsafeMutablePointer<HWND__>(bitPattern: handle.withLock { $0 })
    }

    private let cursorShape = Mutex<CursorShape>(.arrow)
    private let cursorRegions = Mutex<[CursorRegion]>([])

    /// Sets the default cursor shape and applies it on the UI thread.
    func setCursorShape(_ shape: CursorShape) {
        cursorShape.withLock { $0 = shape }
        postCursorUpdate()
    }

    /// Replaces the cursor regions and applies the shape under the pointer on the UI thread.
    func setCursorRegions(_ regions: [CursorRegion]) {
        cursorRegions.withLock { $0 = regions }
        postCursorUpdate()
    }

    /// Asks the UI thread to reapply the cursor, because Windows sets it per thread.
    private func postCursorUpdate() {
        guard let window = windowHandle else { return }
        PostMessageW(window, Win32Window.cursorUpdateMessage, 0, 0)
    }

    /// The cursor for the pointer position: the first region under it, else the default shape.
    private func cursorForPointer(_ window: HWND) -> HCURSOR? {
        var point = POINT()
        GetCursorPos(&point)
        ScreenToClient(window, &point)
        let scale = self.scale
        let x = Double(point.x) / scale
        let y = Double(point.y) / scale
        let region = cursorRegions.withLock { regions in
            regions.first { $0.rect.left <= x && x < $0.rect.right && $0.rect.top <= y && y < $0.rect.bottom }
        }
        return Win32Window.systemCursor(for: region?.shape ?? cursorShape.withLock { $0 })
    }

    /// Private message the UI thread handles to reapply the cursor. Above WM_APP, so it does not clash with the system.
    static let cursorUpdateMessage = UINT(0x8001)

    /// The system cursor for each shape.
    static func systemCursor(for shape: CursorShape) -> HCURSOR? {
        let id: Int
        switch shape {
        case .arrow: id = 32512  // IDC_ARROW
        case .pointingHand: id = 32649  // IDC_HAND
        case .iBeam: id = 32513  // IDC_IBEAM
        case .crosshair: id = 32515  // IDC_CROSS
        case .resizeHorizontal: id = 32644  // IDC_SIZEWE
        case .resizeVertical: id = 32645  // IDC_SIZENS
        case .notAllowed: id = 32648  // IDC_NO
        }
        return LoadCursorW(nil, UnsafePointer<WCHAR>(bitPattern: id))
    }

    func setSurface(_ value: Win32Surface) {
        surface.withLock { $0 = value }
    }

    /// Pixels per logical point for this window.
    var scale: Double {
        guard let windowHandle else { return 1 }
        return Double(GetDpiForWindow(windowHandle)) / 96
    }

    /// Handles one window message. Returns nil when the default window procedure should handle it.
    func handleMessage(_ window: HWND, _ message: UINT, _ wParam: WPARAM, _ lParam: LPARAM) -> LRESULT? {
        switch message {
        case UINT(WM_LBUTTONDOWN):
            SetCapture(window)
            emitPointer(.down, lParam: lParam)
            return 0
        case UINT(WM_LBUTTONUP):
            ReleaseCapture()
            emitPointer(.up, lParam: lParam)
            return 0
        case UINT(WM_RBUTTONDOWN):
            SetCapture(window)
            emitPointer(.down, lParam: lParam, button: .secondary)
            return 0
        case UINT(WM_RBUTTONUP):
            ReleaseCapture()
            emitPointer(.up, lParam: lParam, button: .secondary)
            return 0
        case UINT(WM_MBUTTONDOWN):
            SetCapture(window)
            emitPointer(.down, lParam: lParam, button: .middle)
            return 0
        case UINT(WM_MBUTTONUP):
            ReleaseCapture()
            emitPointer(.up, lParam: lParam, button: .middle)
            return 0
        case UINT(WM_MOUSEMOVE):
            // Left-button drags are moves. Right and middle drags are not reported (as on macOS). With no button
            // held this is a hover.
            let held = UInt(wParam)
            if (held & UInt(MK_LBUTTON)) != 0 {
                emitPointer(.move, lParam: lParam)
            } else if (held & (UInt(MK_RBUTTON) | UInt(MK_MBUTTON))) == 0 {
                emitPointer(.hover, lParam: lParam)
            }
            if leaveTracker.withLock({ $0.noteMove() }) {
                requestLeaveMessage(window)
            }
            return 0
        case UINT(WM_DPICHANGED):
            // Windows suggests the window's rectangle at the new DPI (lParam points to a RECT). Apply it, so the logical
            // size stays the same. The WM_SIZE that follows reports the new device size and scale.
            if let suggested = UnsafePointer<RECT>(bitPattern: Int(lParam)) {
                let rect = suggested.pointee
                SetWindowPos(
                    window, nil, rect.left, rect.top, rect.right - rect.left, rect.bottom - rect.top,
                    UINT(SWP_NOZORDER) | UINT(SWP_NOACTIVATE))
            }
            if Win32DPIRules.scale(forDPIChangedWParam: UInt(wParam)) != nil {
                input.yield(.systemInfoChanged(Win32Host.currentSystemInfo(scale: scale)))
            }
            return 0
        case UINT(WM_ACTIVATE):
            // The default procedure still handles activation (focus and the frame); the app only hears the state.
            if let state = Win32ActivationRules.lifecycleState(forActivateWParam: UInt(wParam)) {
                input.yield(.lifecycleChanged(state))
            }
            return nil
        case UINT(WM_MOUSELEAVE):
            leaveTracker.withLock { $0.noteLeave() }
            input.yield(.pointer(PointerEvent(phase: .exit, position: Offset(dx: 0, dy: 0))))
            return 0
        case UINT(WM_MOUSEWHEEL):
            emitScroll(window, wParam: wParam, lParam: lParam, horizontal: false)
            return 0
        case UINT(WM_MOUSEHWHEEL):
            emitScroll(window, wParam: wParam, lParam: lParam, horizontal: true)
            return 0
        case UINT(WM_ENTERSIZEMOVE):
            liveResize.withLock { $0.beginLive() }
            return nil
        case UINT(WM_EXITSIZEMOVE):
            // The drag has ended: deliver the last size so the framework ends on the size the window has.
            let last = liveResize.withLock { $0.endLive() }
            if let last { input.yield(.resized(width: last.width, height: last.height, scale: last.scale)) }
            return nil
        case UINT(WM_SIZE):
            let size = SurfaceSize(
                width: Int(lParam & 0xFFFF), height: Int((lParam >> 16) & 0xFFFF), scale: scale)
            switch liveResize.withLock({ $0.submit(size) }) {
            case .deliverNow:
                input.yield(.resized(width: size.width, height: size.height, scale: size.scale))
            case .scheduleFlush:
                requestFrameCallback { [self] _ in self.flushLiveResize() }
            case .wait:
                break
            }
            return 0
        case UINT(WM_PAINT):
            var paint = PAINTSTRUCT()
            let hdc = BeginPaint(window, &paint)
            surface.withLock { $0 }?.repaint(into: hdc, handle: window)
            EndPaint(window, &paint)
            return 0
        case UINT(WM_ERASEBKGND):
            // Painting covers the whole client area, so skip the background erase to avoid flicker.
            return 1
        case UINT(WM_DESTROY):
            // The window is the app: closing it ends the process, as the macOS embedder does.
            ExitProcess(0)
        case UINT(WM_SETCURSOR):
            // Only the client area gets the app's cursor; the frame keeps the system's.
            guard (Int(lParam) & 0xFFFF) == Int(HTCLIENT) else { return nil }
            SetCursor(cursorForPointer(window))
            return 1
        case Win32Window.cursorUpdateMessage:
            SetCursor(cursorForPointer(window))
            return 0
        case UINT(WM_KEYDOWN), UINT(WM_KEYUP):
            emitKey(wParam, isDown: message == UINT(WM_KEYDOWN))
            return 0
        case UINT(WM_SYSKEYDOWN), UINT(WM_SYSKEYUP):
            // System keys (Alt, F10) keep their default handling, so Alt+F4 still closes the window.
            emitKey(wParam, isDown: message == UINT(WM_SYSKEYDOWN))
            return nil
        default:
            return nil
        }
    }

    /// Delivers the size held during a live resize, at a composition. Runs on the main queue.
    private func flushLiveResize() {
        guard let size = liveResize.withLock({ $0.takeFlush() }) else { return }
        input.yield(.resized(width: size.width, height: size.height, scale: size.scale))
    }

    /// Reports a named key. Repeats arrive as further key downs, as on macOS.
    private func emitKey(_ wParam: WPARAM, isDown: Bool) {
        guard let name = Win32KeyMapping.name(forVirtualKey: UInt16(truncatingIfNeeded: wParam)) else { return }
        input.yield(.key(KeyEvent(key: name, isDown: isDown)))
    }

    /// Client coordinates of the pointer in logical points (device pixels divided by the scale).
    private func emitPointer(_ phase: PointerPhase, lParam: LPARAM, button: PointerButton = .primary) {
        let x = Int(Int16(truncatingIfNeeded: lParam & 0xFFFF))
        let y = Int(Int16(truncatingIfNeeded: (lParam >> 16) & 0xFFFF))
        let position = Offset(dx: Double(x) / scale, dy: Double(y) / scale)
        input.yield(.pointer(PointerEvent(phase: phase, position: position, button: button)))
    }

    /// Asks Windows to post `WM_MOUSELEAVE` when the pointer leaves the window (`Win32PointerRules.swift`).
    private func requestLeaveMessage(_ window: HWND) {
        var request = TRACKMOUSEEVENT(
            cbSize: DWORD(MemoryLayout<TRACKMOUSEEVENT>.size),
            dwFlags: DWORD(0x0000_0002),  // TME_LEAVE
            hwndTrack: window,
            dwHoverTime: 0)
        _ = TrackMouseEvent(&request)
    }

    /// Wheel events carry screen coordinates; convert them to client coordinates first. The horizontal wheel reports
    /// positive for a tilt to the right.
    private func emitScroll(_ window: HWND, wParam: WPARAM, lParam: LPARAM, horizontal: Bool) {
        var point = POINT(
            x: LONG(Int16(truncatingIfNeeded: lParam & 0xFFFF)),
            y: LONG(Int16(truncatingIfNeeded: (lParam >> 16) & 0xFFFF)))
        ScreenToClient(window, &point)
        let position = Offset(dx: Double(point.x) / scale, dy: Double(point.y) / scale)
        let points = Win32WheelRules.points(forWheelDelta: Int16(truncatingIfNeeded: (wParam >> 16) & 0xFFFF))
        let delta = horizontal ? Offset(dx: points, dy: 0) : Offset(dx: 0, dy: points)
        input.yield(.pointer(PointerEvent(phase: .scroll, position: position, scrollDelta: delta)))
    }
}

/// The window procedure. It has no captures, so it finds the window through the window's user data.
private let windowProcedure: WNDPROC = { handle, message, wParam, lParam in
    guard let handle else { return DefWindowProcW(handle, message, wParam, lParam) }
    let raw = GetWindowLongPtrW(handle, GWLP_USERDATA)
    guard let pointer = UnsafeRawPointer(bitPattern: UInt(bitPattern: Int(raw))) else {
        return DefWindowProcW(handle, message, wParam, lParam)
    }
    let window = Unmanaged<Win32Window>.fromOpaque(pointer).takeUnretainedValue()
    return window.handleMessage(handle, message, wParam, lParam) ?? DefWindowProcW(handle, message, wParam, lParam)
}

/// How the Win32 host presents frames. `.d3d12` renders pictures on the GPU into a DXGI swap chain (`Win32D3DSurface`).
/// `.cpu` rasterizes into the window with StretchDIBits (`Win32Surface`).
public enum Win32Presentation: Sendable {
    case d3d12
    case cpu
}

/// The Win32 embedder: window, input, DPI, vsync and frame presentation.
///
/// Create it on the main thread, call `runApp(_:host:surface:backend:)` with `surface`, then call `run()`, which
/// runs the main queue and does not return. Closing the window ends the process.
@MainActor
public final class Win32Host: PlatformHost {
    /// The surface that `runApp` presents frames to.
    public let surface: any RenderSurface
    public let inputEvents: AsyncStream<PlatformEvent>
    public let runLoop: any AdigaFoundation.RunLoop
    public let vsync: any VsyncSource
    /// The system text clipboard (plain text). Main thread only.
    public let clipboard: any Clipboard

    private let window: Win32Window
    private let vsyncSource: Win32Vsync

    /// Creates the window and shows it. Call before `runApp`.
    /// - Parameters:
    ///   - config: Title and client-area size in logical points.
    ///   - presentation: `.d3d12` (default) renders on the GPU and fails with `fatalError` when Direct3D 12 is not
    ///     available. `.cpu` presents CPU-rasterized frames.
    public init(config: WindowConfig, presentation: Win32Presentation = .d3d12) {
        // Per-monitor DPI awareness v2, so the client area is in device pixels and the DPI is reported correctly.
        _ = SetProcessDpiAwarenessContext(UnsafeMutablePointer<DPI_AWARENESS_CONTEXT__>(bitPattern: -4))

        let (stream, continuation) = AsyncStream<PlatformEvent>.makeStream()
        inputEvents = stream
        // The vsync source exists before the window, which asks it for a callback during a live resize.
        let vsyncSource = Win32Vsync()
        let window = Win32Window(
            input: continuation, requestFrameCallback: { vsyncSource.requestCallback($0) })
        self.window = window
        self.vsyncSource = vsyncSource

        // The window must be created and pumped on one thread, so it gets its own.
        let ready = DispatchSemaphore(value: 0)
        startThread { window.runMessageLoop(config: config, ready: ready) }
        ready.wait()

        guard let handle = window.windowHandle else {
            fatalError("Win32Host: the window was not created")
        }
        let scale = window.scale
        let deviceWidth = Int((Double(config.width) * scale).rounded())
        let deviceHeight = Int((Double(config.height) * scale).rounded())
        let descriptor = NativeSurfaceDescriptor(
            kind: .win32Window, width: deviceWidth, height: deviceHeight, scale: scale)
        switch presentation {
        case .cpu:
            let windowSurface = Win32Surface(descriptor: descriptor, window: handle)
            window.setSurface(windowSurface)
            surface = windowSurface
        case .d3d12:
            guard
                let renderer = SkiaD3DRenderer(
                    window: UnsafeMutableRawPointer(handle), width: deviceWidth, height: deviceHeight)
            else {
                fatalError("Win32Host: Direct3D 12 presentation is unavailable; run with --cpu")
            }
            surface = Win32D3DSurface(renderer: renderer, descriptor: descriptor)
        }

        vsync = vsyncSource
        vsyncSource.start()
        runLoop = Win32RunLoop()
        clipboard = Win32Clipboard()
    }

    /// Shows `shape` as the cursor in the window until another shape is set. Main thread only.
    public func setCursor(_ shape: CursorShape) {
        window.setCursorShape(shape)
    }

    /// Replaces the cursor regions (logical points, origin at the top left). Each region shows its shape while the
    /// pointer is inside it. Main thread only.
    public func setCursorRegions(_ regions: [CursorRegion]) {
        window.setCursorRegions(regions)
    }

    /// Scale and dark-mode settings, read on each access.
    public var systemInfo: SystemInfo {
        Win32Host.currentSystemInfo(scale: window.scale)
    }

    /// The system info with the given scale. Also used when the DPI changes (`WM_DPICHANGED`). Main thread only.
    nonisolated static func currentSystemInfo(scale: Double) -> SystemInfo {
        SystemInfo(devicePixelRatio: scale, isDarkMode: appsUseDarkTheme(), locale: userLocale())
    }

    /// Runs the main queue, which drives the app. Does not return; the process ends when the window closes.
    public func run() -> Never {
        dispatchMain()
    }

    /// Reads the Windows app theme setting. Light is 1; dark is 0.
    nonisolated private static func appsUseDarkTheme() -> Bool {
        var value: DWORD = 1
        var size = DWORD(MemoryLayout<DWORD>.size)
        let status = "Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize".withCString(encodedAs: UTF16.self) {
            subKey in
            "AppsUseLightTheme".withCString(encodedAs: UTF16.self) { valueName in
                RegGetValueW(HKEY_CURRENT_USER, subKey, valueName, DWORD(RRF_RT_REG_DWORD), nil, &value, &size)
            }
        }
        return status == 0 && value == 0
    }

    /// The user's locale name, for example "en-US".
    nonisolated private static func userLocale() -> String {
        var buffer = [WCHAR](repeating: 0, count: 85)
        let length = GetUserDefaultLocaleName(&buffer, Int32(buffer.count))
        guard length > 1 else { return "" }
        return String(decodingCString: buffer, as: UTF16.self)
    }
}
#endif

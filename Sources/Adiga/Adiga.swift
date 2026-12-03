// Umbrella module: `import Adiga` gives an app the public modules of the framework, so it does not need one import per
// module. The platform host is imported only on the platform it runs on: AdigaMacOS on macOS, AdigaWin32 on Windows.
@_exported import AdigaFoundation
@_exported import AdigaGraphics
@_exported import AdigaFramework
@_exported import AdigaPlatform
@_exported import AdigaSkia
#if os(macOS)
@_exported import AdigaMacOS
#elseif os(Windows)
@_exported import AdigaWin32
#elseif os(Linux)
@_exported import AdigaWayland
#endif

/// Runs `widget` in one window and returns when the window closes. The platform host is created here: Metal on macOS,
/// Direct3D 12 on Windows, a Wayland window on Linux, with Skia drawing on all three. An app that needs another host,
/// presentation or backend uses `runApp(_:host:surface:backend:)` from AdigaFramework instead.
@MainActor
public func runApp(_ widget: any Widget, config: WindowConfig, inspectorShortcut: Bool = false) {
    #if os(macOS)
    let host = MacHost(config: config, presentation: .metal)
    #elseif os(Windows)
    let host = Win32Host(config: config, presentation: .d3d12)
    #elseif os(Linux)
    // No Wayland compositor (or no libwayland) means no window: stop with the reason rather than run without one.
    let host: WaylandHost
    do {
        host = try WaylandHost(config: config)
    } catch {
        fatalError("Adiga could not open a Wayland window: \(error)")
    }
    #else
    #error("Adiga apps run on macOS, Windows and Linux (Wayland).")
    #endif
    let runtime = runApp(widget, host: host, surface: host.surface, backend: SkiaBackend())
    runtime.inspectorShortcutEnabled = inspectorShortcut
    withExtendedLifetime(runtime) {
        host.run()
    }
}

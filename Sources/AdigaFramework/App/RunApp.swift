import AdigaPlatform
import AdigaRenderer

/// Starts an app on `host` and draws it into `surface`. Returns the runtime that owns the app.
///
/// The first frame is requested immediately and runs on the host's next vsync. Keep the returned runtime
/// alive for as long as the app runs. Dropping it stops frames when its last reference goes, but the
/// input task ends only when `stop()` is called or the input stream finishes.
///
/// Equivalent to `AppRuntime(widget:host:surface:backend:)`.
@MainActor
public func runApp(
    _ widget: any Widget,
    host: any PlatformHost,
    surface: any RenderSurface,
    backend: any RenderBackend
) -> AppRuntime {
    AppRuntime(widget: widget, host: host, surface: surface, backend: backend)
}

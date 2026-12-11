#if os(macOS)
import AdigaFoundation
import AdigaFramework
import AdigaMacOS
import AdigaPlatform
import AdigaSkia
import QuartzCore

// Layering demo: Adiga widgets over a native Core Animation layer (prototype). See `NativeLayerDemoApp`.

/// Builds the native content: an animated gradient with a spinning square. Core Animation runs both animations, so
/// they play without Adiga drawing a frame.
@MainActor
func makeSceneLayer() -> CALayer {
    let scene = CAGradientLayer()
    scene.startPoint = CGPoint(x: 0, y: 0)
    scene.endPoint = CGPoint(x: 1, y: 1)
    let first = [
        CGColor(red: 0.95, green: 0.35, blue: 0.30, alpha: 1), CGColor(red: 0.98, green: 0.75, blue: 0.20, alpha: 1),
    ]
    let second = [
        CGColor(red: 0.20, green: 0.55, blue: 0.95, alpha: 1), CGColor(red: 0.45, green: 0.85, blue: 0.55, alpha: 1),
    ]
    scene.colors = first
    let colors = CABasicAnimation(keyPath: "colors")
    colors.fromValue = first
    colors.toValue = second
    colors.duration = 3
    colors.autoreverses = true
    colors.repeatCount = .infinity
    scene.add(colors, forKey: "colors")

    let square = CALayer()
    square.bounds = CGRect(x: 0, y: 0, width: 90, height: 90)
    square.backgroundColor = CGColor(red: 1, green: 1, blue: 1, alpha: 0.9)
    square.cornerRadius = 14
    let spin = CABasicAnimation(keyPath: "transform.rotation.z")
    spin.fromValue = 0
    spin.toValue = Double.pi * 2
    spin.duration = 4
    spin.repeatCount = .infinity
    square.add(spin, forKey: "spin")
    // Keep the square in the middle however the scene is resized.
    scene.layoutManager = CAConstraintLayoutManager()
    square.addConstraint(CAConstraint(attribute: .midX, relativeTo: "superlayer", attribute: .midX))
    square.addConstraint(CAConstraint(attribute: .midY, relativeTo: "superlayer", attribute: .midY))
    scene.addSublayer(square)
    return scene
}

let host = MacHost(
    config: WindowConfig(title: "Adiga Native Layer Demo", width: 640, height: 420),
    presentation: .metal
)
host.attachNativeLayer(makeSceneLayer(), id: NativeLayerDemoApp.layerID)
// A transparent background, so the unpainted window area does not cover the native layer.
let runtime = AppRuntime(
    widget: NativeLayerDemoApp(), host: host, surface: host.surface, backend: SkiaBackend(), background: .transparent)
withExtendedLifetime(runtime) {
    host.run()
}
#else
print("NativeLayerDemo runs on macOS only.")
#endif

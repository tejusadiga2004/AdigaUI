import AdigaFoundation
import AdigaFramework
import AdigaGraphics

/// Shows Adiga widgets drawn over a native layer (prototype, macOS).
///
/// A `NativeWidget` cuts a hole in the framework's layer, and a Core Animation layer that the embedder placed beneath
/// it shows through. Core Animation animates that layer on its own, with no Adiga frames, so a smooth animation behind
/// widgets that stay put shows the two layers are independent.
///
/// Things to check:
/// - The gradient and the spinning square animate inside the grey frame, not outside it.
/// - The translucent banner and the card blend over the animation. They are Adiga widgets above the native layer.
/// - Drag the card up and down. The drag is not blocked by the native layer, and the card keeps blending over it.
/// - Tap the blue button. The count rises, and the animation keeps going.
///
/// Window: 640 x 420 points. The native area is 560 x 280 points, 40 points in from the sides and 70 down.
@MainActor
public struct NativeLayerDemoApp: ComponentWidget {
    /// How far the card is from the top of the window, in points. Dragging changes it.
    @State var cardTop = 110.0
    /// How many times the button was tapped.
    @State var taps = 0

    /// Creates the demo.
    public init() {}

    /// The id that names the native layer. The host attaches the animated layer under it.
    public static let layerID = "scene"

    /// Builds a grey background with the native area cut out, and widgets over it.
    public func build(context: any BuildContext) -> any Widget {
        let label = TextStyle(fontSize: 15, weight: FontWeight(600), color: Color(value: 0xFFFF_FFFF))
        let dark = TextStyle(fontSize: 14, color: Color(value: 0xFF1C_1C1E))
        return Stack(fit: .expand) {
            // Opaque Adiga background. The native area is cut out of it below.
            ColoredBox(color: Color(value: 0xFFE5_E5EA))
            Positioned(left: 40, top: 70, width: 560, height: 280, child: NativeWidget(id: Self.layerID))
            // A translucent banner: the native animation shows through it.
            Positioned(
                left: 40, top: 70, width: 560, height: 36,
                child: ColoredBox(color: Color(value: 0x9900_0000)) {
                    Padding(
                        padding: EdgeInsets(top: 8, left: 12, bottom: 8, right: 12),
                        child: Text("Adiga banner over a native layer", style: label))
                })
            // A draggable card, mostly opaque.
            Positioned(
                left: 64, top: cardTop, width: 230, height: 90,
                child: GestureDetector(
                    onVerticalDragUpdate: { dy in
                        // Keep the card inside the native area.
                        cardTop = Swift.min(Swift.max(cardTop + dy, 110), 250)
                    },
                    child: ColoredBox(color: Color(value: 0xE0FF_FFFF)) {
                        Padding(
                            padding: EdgeInsets(top: 12, left: 12, bottom: 12, right: 12),
                            child: Column {
                                Text("Drag me up and down", style: dark)
                                SizedBox(height: 6)
                                Text("An Adiga widget above the native layer.", style: dark, maxLines: 2)
                            })
                    }))
            // A tap target.
            Positioned(
                left: 460, top: 290, width: 120, height: 40,
                child: GestureDetector(
                    onTap: { taps += 1 },
                    child: ColoredBox(color: Color(value: 0xFF0A_84FF)) {
                        Center(child: Text("Taps: \(taps)", style: label))
                    }))
            Positioned(
                left: 40, top: 366, width: 560, height: 30,
                child: Text("Grey is Adiga. The animated area behind the banner and card is a native CALayer.", style: dark))
        }
    }
}

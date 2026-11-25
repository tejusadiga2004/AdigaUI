import AdigaFoundation
import AdigaFramework

/// On-screen checks for hover, the cursor, taps, double taps, long presses, pinch, focus, Tab and shortcuts.
///
/// Every event prints one line to the console:
/// - Red row: hover. Moving the pointer onto it prints "hover enter" and shows a pointing hand. Moving off prints "hover exit".
/// - Green row: tap ("tap"), double tap ("double tap"), and a long press (hold still about half a second: "long press").
/// - Blue row: trackpad pinch ("pinch" with the change in scale).
/// - Three focus rows (A, B, C): click one to focus it, or press Tab and Shift-Tab. A focused row is bright. Keys go to
///   the focused row and print "key" for key presses only (releases are not delivered to rows). Command-S on row A prints "save".
@MainActor
public struct InputDemoApp: ComponentWidget {
    /// The three focusable rows, in Tab order.
    public let alpha: FocusNode
    public let beta: FocusNode
    public let gamma: FocusNode

    /// Creates the demo around three focus nodes the caller owns.
    public init(alpha: FocusNode, beta: FocusNode, gamma: FocusNode) {
        self.alpha = alpha
        self.beta = beta
        self.gamma = gamma
    }

    /// Builds the rows.
    public func build(context: any BuildContext) -> any Widget {
        Column(children: [
            SizedBox(
                width: 480,
                height: 60,
                child: MouseRegion(
                    onEnter: { print("hover enter") },
                    onExit: { print("hover exit") },
                    cursor: .pointingHand,
                    child: ColoredBox(color: Color(value: 0xFFE5_3935)))),
            SizedBox(
                width: 480,
                height: 60,
                child: GestureDetector(
                    onTap: { print("tap") },
                    onDoubleTap: { print("double tap") },
                    onLongPress: { print("long press") },
                    child: ColoredBox(color: Color(value: 0xFF43_A047)))),
            SizedBox(
                width: 480,
                height: 60,
                child: GestureDetector(
                    onMagnify: { print("pinch \($0)") },
                    child: ColoredBox(color: Color(value: 0xFF1E_88E5)))),
            focusRow(alpha),
            focusRow(beta),
            focusRow(gamma),
        ])
    }

    /// A focusable row. Bright while it has focus, dim otherwise.
    private func focusRow(_ node: FocusNode) -> any Widget {
        SizedBox(
            width: 480,
            height: 60,
            child: Focus(
                node: node,
                child: ListenableBuilder(listenable: node) { _ in
                    ColoredBox(color: node.hasFocus ? Color(value: 0xFFFF_B300) : Color(value: 0xFF88_8888))
                }))
    }
}

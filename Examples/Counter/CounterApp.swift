import AdigaFoundation
import AdigaFramework

/// The M1 exit app: a count changed by tapping. The left half decrements, the right half increments.
///
/// The count is a bar, not text, because `Text` is M2. The bar's width is `|count| * 20` points, capped at the
/// window width. It is green for positive counts and red for negative ones.
///
/// Layout is fixed for a 480 x 320 point window. The halves are 240 points wide and start at y = 80.
@MainActor
public struct CounterApp: ComponentWidget {
    /// The count. Each tap changes it, and the change rebuilds this widget.
    @State var count = 0

    /// Creates the app with a count of zero.
    public init() {}

    /// Builds the bar above two tappable halves.
    public func build(context: any BuildContext) -> any Widget {
        let barWidth = min(480, Double(count.magnitude) * 20)
        let barColor = count < 0 ? Color(value: 0xFFFF_3B30) : Color(value: 0xFF34_C759)
        return ColoredBox(color: Color(value: 0xFFF2_F2F7)) {
            Column {
                SizedBox(width: barWidth, height: 80) {
                    ColoredBox(color: barColor)
                }
                Row {
                    Listener(onPointerDown: { count -= 1 }) {
                        SizedBox(width: 240, height: 240) {
                            ColoredBox(color: Color(value: 0xFFFF_B3B0))
                        }
                    }
                    Listener(onPointerDown: { count += 1 }) {
                        SizedBox(width: 240, height: 240) {
                            ColoredBox(color: Color(value: 0xFFB3_F0C4))
                        }
                    }
                }
            }
        }
    }
}

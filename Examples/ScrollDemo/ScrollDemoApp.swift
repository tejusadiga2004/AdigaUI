import AdigaFoundation
import AdigaFramework

/// A drag-direction check for E14-S2-T4. A bar on top shows how far the list has scrolled, and 40 coloured rows scroll
/// below it.
///
/// Drag down with a finger or mouse: the rows should move down, and the bar should shrink back toward its start.
/// Use the wheel or trackpad: the result should match. Each drag prints its deltas to the console.
///
/// Window: 480 x 320 points. Rows are 60 points tall, so the list is 2 400 points long.
@MainActor
public struct ScrollDemoApp: ComponentWidget {
    /// Owns the scroll offset for the list. Shared with the bar so both see the same position.
    public let controller: ScrollController

    /// Creates the demo around `controller`.
    public init(controller: ScrollController) {
        self.controller = controller
    }

    /// Builds the bar above the scrolling list, with a listener that reports drags to the console.
    public func build(context: any BuildContext) -> any Widget {
        let controller = controller
        // The list's rows are a plain array: `SliverList` takes its children as an array.
        let rows: [any Widget] = (0..<40).map { index in
            let color: Color
            if index % 5 == 0 {
                color = Color(value: 0xFF1C_1C1E)
            } else if index % 2 == 0 {
                color = Color(value: 0xFFE5_3935)
            } else {
                color = Color(value: 0xFF1E_88E5)
            }
            return SizedBox(height: 60) { ColoredBox(color: color) }
        }
        return Column {
            SizedBox(height: 24) {
                ColoredBox(color: Color(value: 0xFFF2_F2F7)) {
                    ProgressBar(controller: controller)
                }
            }
            Expanded {
                Listener(
                    onScroll: { delta in
                        print("wheel dy \(delta.dy) offset \(controller.offset)")
                    },
                    onVerticalDragUpdate: { dy in
                        print("drag dy \(dy) offset \(controller.offset)")
                    }
                ) {
                    ScrollView(controller: controller, slivers: [SliverList(children: rows)])
                }
            }
        }
    }
}

/// A bar whose width is the share of the list that has scrolled past the top. It rebuilds on every scroll.
@MainActor
struct ProgressBar: ComponentWidget {
    let controller: ScrollController

    func build(context: any BuildContext) -> any Widget {
        let controller = controller
        return ListenableBuilder(listenable: controller.position) { _ in
            let fraction = controller.maxScrollExtent > 0 ? controller.offset / controller.maxScrollExtent : 0
            return Align(alignment: .centerLeft) {
                SizedBox(width: Swift.max(0, min(1, fraction)) * 480, height: 24) {
                    ColoredBox(color: Color(value: 0xFF34_C759))
                }
            }
        }
    }
}

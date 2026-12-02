import AdigaFoundation
import AdigaGraphics
import AdigaPlatform

// The block form of the single-child widgets. Each one takes its child as a result-builder block, like `Column`:
//
//     Padding(padding: .all(16)) {
//         Text("Hello")
//     }
//
// The block's widgets become the child (see `singleChild`). The `child:` form stays available, so existing code works.

/// The child for a single-child widget written as a block. No widget gives no child; one widget is that widget; several
/// widgets are placed in a `Column`, so they keep their order and their layout.
@MainActor
public func singleChild(_ widgets: [any Widget]) -> (any Widget)? {
    switch widgets.count {
    case 0: return nil
    case 1: return widgets[0]
    default: return Column(children: widgets)
    }
}

@MainActor
extension Align {
    /// Creates an align whose child comes from a result-builder block.
    public init(
        key: Key? = nil, alignment: Alignment = .center, widthFactor: Double? = nil, heightFactor: Double? = nil,
        @WidgetBuilder child content: () -> [any Widget]
    ) {
        self.init(
            key: key, alignment: alignment, widthFactor: widthFactor, heightFactor: heightFactor,
            child: singleChild(content()))
    }
}

@MainActor
extension Center {
    /// Creates a center whose child comes from a result-builder block.
    public init(key: Key? = nil, widthFactor: Double? = nil, heightFactor: Double? = nil, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, widthFactor: widthFactor, heightFactor: heightFactor, child: singleChild(content()))
    }
}

@MainActor
extension ClipOval {
    /// Creates a clip oval whose child comes from a result-builder block.
    public init(key: Key? = nil, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, child: singleChild(content()))
    }
}

@MainActor
extension ColoredBox {
    /// Creates a coloured box whose child comes from a result-builder block.
    public init(key: Key? = nil, color: Color, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, color: color, child: singleChild(content()))
    }
}

@MainActor
extension ConstrainedBox {
    /// Creates a constrained box whose child comes from a result-builder block.
    public init(key: Key? = nil, constraints: BoxConstraints, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, constraints: constraints, child: singleChild(content()))
    }
}

@MainActor
extension Container {
    /// Creates a container whose child comes from a result-builder block.
    public init(
        key: Key? = nil,
        alignment: Alignment? = nil,
        padding: EdgeInsets? = nil,
        color: Color? = nil,
        decoration: BoxDecoration? = nil,
        foregroundDecoration: BoxDecoration? = nil,
        width: Double? = nil,
        height: Double? = nil,
        constraints: BoxConstraints? = nil,
        margin: EdgeInsets? = nil,
        transform: Matrix4? = nil,
        transformAlignment: Alignment = .center,
        @WidgetBuilder child content: () -> [any Widget]
    ) {
        self.init(
            key: key, alignment: alignment, padding: padding, color: color, decoration: decoration,
            foregroundDecoration: foregroundDecoration, width: width,
            height: height, constraints: constraints, margin: margin, transform: transform,
            transformAlignment: transformAlignment, child: singleChild(content()))
    }
}

@MainActor
extension CustomPaint {
    /// Creates a custom paint whose child comes from a result-builder block.
    public init(key: Key? = nil, painter: (any CustomPainter)? = nil, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, painter: painter, child: singleChild(content()))
    }
}

@MainActor
extension DecoratedBox {
    /// Creates a decorated box whose child comes from a result-builder block.
    public init(
        key: Key? = nil, color: Color? = nil, cornerRadius: Double = 0, borderWidth: Double = 0,
        borderColor: Color = .black, shadow: Shadow? = nil, @WidgetBuilder child content: () -> [any Widget]
    ) {
        self.init(
            key: key, color: color, cornerRadius: cornerRadius, borderWidth: borderWidth, borderColor: borderColor,
            shadow: shadow, child: singleChild(content()))
    }
}

@MainActor
extension ClipPath {
    /// Creates a clip path whose child comes from a result-builder block.
    public init(key: Key? = nil, path: Path, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, path: path, child: singleChild(content()))
    }
}

@MainActor
extension BackdropFilter {
    /// Creates a backdrop filter whose child comes from a result-builder block.
    public init(key: Key? = nil, filter: ImageFilter, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, filter: filter, child: singleChild(content()))
    }
}

@MainActor
extension ClipRect {
    /// Creates a clip rect whose child comes from a result-builder block.
    public init(key: Key? = nil, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, child: singleChild(content()))
    }
}

@MainActor
extension ClipRRect {
    /// Creates a clip rounded rect whose child comes from a result-builder block.
    public init(key: Key? = nil, radius: Double, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, radius: radius, child: singleChild(content()))
    }
}

@MainActor
extension Opacity {
    /// Creates an opacity whose child comes from a result-builder block.
    public init(key: Key? = nil, opacity: Double, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, opacity: opacity, child: singleChild(content()))
    }
}

@MainActor
extension Transform {
    /// Creates a transform whose child comes from a result-builder block.
    public init(key: Key? = nil, matrix: Matrix4, pivot: Alignment = .topLeft, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, matrix: matrix, pivot: pivot, child: singleChild(content()))
    }
}

@MainActor
extension FocusAttach {
    /// Creates a focus attachment whose child comes from a result-builder block.
    public init(key: Key? = nil, node: FocusNode, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, node: node, child: singleChild(content()))
    }
}

@MainActor
extension Focus {
    /// Creates a focus widget whose child comes from a result-builder block.
    public init(key: Key? = nil, node: FocusNode, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, node: node, child: singleChild(content()))
    }
}

@MainActor
extension GestureDetector {
    /// Creates a gesture detector whose child comes from a result-builder block.
    public init(
        key: Key? = nil,
        onTap: (@MainActor () -> Void)? = nil,
        onSecondaryTap: (@MainActor () -> Void)? = nil,
        onDoubleTap: (@MainActor () -> Void)? = nil,
        onLongPress: (@MainActor () -> Void)? = nil,
        onVerticalDragUpdate: (@MainActor (Double) -> Void)? = nil,
        onVerticalDragEnd: (@MainActor () -> Void)? = nil,
        onMagnify: (@MainActor (Double) -> Void)? = nil,
        @WidgetBuilder child content: () -> [any Widget]
    ) {
        self.init(
            key: key, onTap: onTap, onSecondaryTap: onSecondaryTap, onDoubleTap: onDoubleTap,
            onLongPress: onLongPress, onVerticalDragUpdate: onVerticalDragUpdate,
            onVerticalDragEnd: onVerticalDragEnd, onMagnify: onMagnify, child: singleChild(content()))
    }
}

@MainActor
extension IgnorePointer {
    /// Creates an ignore-pointer widget whose child comes from a result-builder block.
    public init(key: Key? = nil, ignoring: Bool, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, ignoring: ignoring, child: singleChild(content()))
    }
}

@MainActor
extension Listener {
    /// Creates a listener whose child comes from a result-builder block.
    public init(
        key: Key? = nil,
        onPointerDown: (@MainActor () -> Void)? = nil,
        onScroll: (@MainActor (Offset) -> Void)? = nil,
        onTap: (@MainActor () -> Void)? = nil,
        onSecondaryTap: (@MainActor () -> Void)? = nil,
        onVerticalDragUpdate: (@MainActor (Double) -> Void)? = nil,
        onVerticalDragEnd: (@MainActor () -> Void)? = nil,
        onLongPress: (@MainActor () -> Void)? = nil,
        onDoubleTap: (@MainActor () -> Void)? = nil,
        onMagnify: (@MainActor (Double) -> Void)? = nil,
        onHoverEnter: (@MainActor () -> Void)? = nil,
        onHoverExit: (@MainActor () -> Void)? = nil,
        hoverCursor: CursorShape? = nil,
        @WidgetBuilder child content: () -> [any Widget]
    ) {
        self.init(
            key: key, onPointerDown: onPointerDown, onScroll: onScroll, onTap: onTap,
            onSecondaryTap: onSecondaryTap, onVerticalDragUpdate: onVerticalDragUpdate,
            onVerticalDragEnd: onVerticalDragEnd, onLongPress: onLongPress, onDoubleTap: onDoubleTap,
            onMagnify: onMagnify, onHoverEnter: onHoverEnter, onHoverExit: onHoverExit,
            hoverCursor: hoverCursor, child: singleChild(content()))
    }
}

@MainActor
extension MouseRegion {
    /// Creates a mouse region whose child comes from a result-builder block.
    public init(
        key: Key? = nil,
        onEnter: (@MainActor () -> Void)? = nil,
        onExit: (@MainActor () -> Void)? = nil,
        cursor: CursorShape? = nil,
        @WidgetBuilder child content: () -> [any Widget]
    ) {
        self.init(key: key, onEnter: onEnter, onExit: onExit, cursor: cursor, child: singleChild(content()))
    }
}

@MainActor
extension NavigatorScope {
    /// Creates a navigator scope whose child comes from a result-builder block.
    public init(key: Key? = nil, controller: NavigationController, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, controller: controller, child: singleChild(content()))
    }
}

@MainActor
extension Overlay {
    /// Creates an overlay whose child comes from a result-builder block.
    public init(key: Key? = nil, controller: OverlayController, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, controller: controller, child: singleChild(content()))
    }
}

@MainActor
extension Padding {
    /// Creates padding whose child comes from a result-builder block.
    public init(key: Key? = nil, padding: EdgeInsets, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, padding: padding, child: singleChild(content()))
    }
}

@MainActor
extension RootWidget {
    /// Creates a root widget whose child comes from a result-builder block.
    public init(key: Key? = nil, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, child: singleChild(content()))
    }
}

@MainActor
extension Semantics {
    /// Creates a semantics node whose child comes from a result-builder block.
    public init(
        key: Key? = nil, label: String? = nil, role: SemanticsRole = .none,
        onTap: (@MainActor () -> Void)? = nil, hint: String? = nil, isHidden: Bool = false,
        value: String? = nil, toggled: Bool? = nil,
        @WidgetBuilder child content: () -> [any Widget]
    ) {
        self.init(
            key: key, label: label, role: role, onTap: onTap, hint: hint, isHidden: isHidden, value: value,
            toggled: toggled, child: singleChild(content()))
    }
}

@MainActor
extension SizedBox {
    /// Creates a sized box whose child comes from a result-builder block.
    public init(key: Key? = nil, width: Double? = nil, height: Double? = nil, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, width: width, height: height, child: singleChild(content()))
    }
}

@MainActor
extension AspectRatio {
    /// Creates an aspect ratio whose child comes from a result-builder block.
    public init(key: Key? = nil, aspectRatio: Double, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, aspectRatio: aspectRatio, child: singleChild(content()))
    }
}

@MainActor
extension FittedBox {
    /// Creates a fitted box whose child comes from a result-builder block.
    public init(key: Key? = nil, fit: BoxFit = .contain, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, fit: fit, child: singleChild(content()))
    }
}

@MainActor
extension SliverPadding {
    /// Creates sliver padding whose child comes from a result-builder block.
    public init(key: Key? = nil, padding: EdgeInsets, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, padding: padding, child: singleChild(content()))
    }
}

@MainActor
extension SliverToBoxAdapter {
    /// Creates a sliver-to-box adapter whose child comes from a result-builder block.
    public init(key: Key? = nil, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, child: singleChild(content()))
    }
}

// Expanded, Flexible and Positioned require a child. An empty block gives an empty `SizedBox`.

@MainActor
extension Expanded {
    /// Creates an expanded child whose child comes from a result-builder block. An empty block gives an empty box.
    public init(key: Key? = nil, flex: Int = 1, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, flex: flex, child: singleChild(content()) ?? SizedBox())
    }
}

@MainActor
extension Flexible {
    /// Creates a flexible child whose child comes from a result-builder block. An empty block gives an empty box.
    public init(key: Key? = nil, flex: Int = 1, fit: FlexFit = .loose, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, flex: flex, fit: fit, child: singleChild(content()) ?? SizedBox())
    }
}

@MainActor
extension Positioned {
    /// Creates a positioned child whose child comes from a result-builder block. An empty block gives an empty box.
    public init(
        key: Key? = nil, left: Double? = nil, top: Double? = nil, right: Double? = nil, bottom: Double? = nil,
        width: Double? = nil, height: Double? = nil, @WidgetBuilder child content: () -> [any Widget]
    ) {
        self.init(
            key: key, left: left, top: top, right: right, bottom: bottom, width: width, height: height,
            child: singleChild(content()) ?? SizedBox())
    }
}

@MainActor
extension DefaultTextStyle {
    /// Creates a default text style whose child comes from a result-builder block.
    public init(key: Key? = nil, style: TextStyle, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, style: style, child: singleChild(content()))
    }
}

@MainActor
extension EnvironmentScope {
    /// Creates an environment scope whose child comes from a result-builder block.
    public init(key: Key? = nil, values: EnvironmentValues, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, values: values, child: singleChild(content()))
    }
}

@MainActor
extension MediaQuery {
    /// Creates a media query whose child comes from a result-builder block.
    public init(key: Key? = nil, data: MediaQueryData, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, data: data, child: singleChild(content()))
    }
}

@MainActor
extension Theme {
    /// Creates a theme whose child comes from a result-builder block.
    public init(key: Key? = nil, accent: Color, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, accent: accent, child: singleChild(content()))
    }
}

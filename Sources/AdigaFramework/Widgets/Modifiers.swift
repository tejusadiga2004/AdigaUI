import AdigaFoundation
import AdigaGraphics
import AdigaPlatform

/// Modifiers: each method wraps the widget in one wrapper widget and returns it, so modifiers chain outside-in as in
/// SwiftUI. `Text("Save").padding(.all(16)).background(color).onTap { save() }`.
///
/// `padding(_:)` and `sized(width:height:)` are defined with the widget builder. The parent-data modifiers
/// (`expanded`, `flexible`, `positioned`) only work as a direct child of `Row`, `Column`, `Flex` or `Stack`.
extension Widget {
    // MARK: Layout

    /// Limits the child to `constraints`.
    public func constrained(_ constraints: BoxConstraints) -> any Widget {
        ConstrainedBox(constraints: constraints, child: self)
    }

    /// Sizes the child to a width-to-height ratio.
    public func aspectRatio(_ ratio: Double) -> any Widget {
        AspectRatio(aspectRatio: ratio, child: self)
    }

    /// Scales the child to fit its box, using `fit`.
    public func fitted(_ fit: BoxFit = .contain) -> any Widget {
        FittedBox(fit: fit, child: self)
    }

    /// Places the child at `alignment` in the space the parent gives.
    public func aligned(_ alignment: Alignment = .center) -> any Widget {
        Align(alignment: alignment, child: self)
    }

    /// Centres the child in the space the parent gives.
    public func centered() -> any Widget {
        Center(child: self)
    }

    /// Makes the child take `flex` shares of the free space. Only valid directly inside `Row`, `Column` or `Flex`.
    public func expanded(flex: Int = 1) -> any Widget {
        Expanded(flex: flex, child: self)
    }

    /// Lets the child take up to `flex` shares of the free space, with `fit`. Only valid directly inside `Row`,
    /// `Column` or `Flex`.
    public func flexible(flex: Int = 1, fit: FlexFit = .loose) -> any Widget {
        Flexible(flex: flex, fit: fit, child: self)
    }

    /// Places the child in a `Stack` at the given edges or size. Only valid directly inside `Stack`.
    public func positioned(
        left: Double? = nil, top: Double? = nil, right: Double? = nil, bottom: Double? = nil,
        width: Double? = nil, height: Double? = nil
    ) -> any Widget {
        Positioned(
            left: left, top: top, right: right, bottom: bottom, width: width, height: height, child: self)
    }

    // MARK: Transforms and visibility

    /// Moves the child by `x` and `y` logical points when it is drawn. Its layout does not change, as in SwiftUI.
    public func offset(x: Double = 0, y: Double = 0) -> any Widget {
        Transform(matrix: .translation(x, y), child: self)
    }

    /// Turns the child by `radians` about its centre.
    public func rotationEffect(_ radians: Double) -> any Widget {
        Transform(matrix: .rotationZ(radians), pivot: .center, child: self)
    }

    /// Scales the child by `factor` in both directions about its centre.
    public func scaleEffect(_ factor: Double) -> any Widget {
        scaleEffect(x: factor, y: factor)
    }

    /// Scales the child by `x` and `y` about its centre.
    public func scaleEffect(x: Double = 1, y: Double = 1) -> any Widget {
        Transform(matrix: .scale(x, y), pivot: .center, child: self)
    }

    /// Hides the child by drawing it fully transparent, and stops it taking taps. Its layout is kept, as in SwiftUI.
    public func hidden() -> any Widget {
        IgnorePointer(ignoring: true, child: Opacity(opacity: 0, child: self))
    }

    // MARK: Pointer input

    /// Lets the child take taps and pointer input when `enabled`. When `false`, the child is drawn but not hit.
    public func allowsHitTesting(_ enabled: Bool) -> any Widget {
        IgnorePointer(ignoring: !enabled, child: self)
    }

    /// Stops pointer input reaching the child while `isDisabled` is true. It does not change how the child looks.
    public func disabled(_ isDisabled: Bool = true) -> any Widget {
        IgnorePointer(ignoring: isDisabled, child: self)
    }

    // MARK: Shadow and clipping

    /// Casts a drop shadow of the child's rectangle, blurred by `radius` and offset by `x` and `y`. The shadow is
    /// drawn from the child's box, so it follows the child's size.
    public func shadow(
        color: Color = Color(value: 0x5500_0000), radius: Double = 4, x: Double = 0, y: Double = 0
    ) -> any Widget {
        DecoratedBox(shadow: Shadow(color: color, offset: Offset(dx: x, dy: y), blurRadius: radius), child: self)
    }

    /// Clips the child to `shape`. For `.circle` the oval uses the child's size, and taps outside it are not hit.
    public func clipShape(_ shape: ClipShape) -> any Widget {
        switch shape {
        case .circle:
            return ClipOval(child: self)
        }
    }

    // MARK: Appearance

    /// Fills the child's box with `color`.
    public func background(_ color: Color) -> any Widget {
        ColoredBox(color: color, child: self)
    }

    /// Draws a background colour and a border around the child, with rounded corners.
    public func decorated(
        color: Color? = nil, cornerRadius: Double = 0, borderWidth: Double = 0, borderColor: Color = .black
    ) -> any Widget {
        DecoratedBox(
            color: color, cornerRadius: cornerRadius, borderWidth: borderWidth, borderColor: borderColor,
            child: self)
    }

    /// Draws the child at `value` opacity, from 0 (invisible) to 1.
    public func opacity(_ value: Double) -> any Widget {
        Opacity(opacity: value, child: self)
    }

    /// Applies `matrix` to the child when it is drawn.
    public func transformed(_ matrix: Matrix4) -> any Widget {
        Transform(matrix: matrix, child: self)
    }

    /// Clips the child to its rectangle.
    public func clipped() -> any Widget {
        ClipRect(child: self)
    }

    /// Clips the child to a rounded rectangle with `cornerRadius`.
    public func clipped(cornerRadius: Double) -> any Widget {
        ClipRRect(radius: cornerRadius, child: self)
    }

    /// Clips the child to `path`.
    public func clipped(path: Path) -> any Widget {
        ClipPath(path: path, child: self)
    }

    /// Applies `filter` to what is already drawn behind the child, such as a blur.
    public func backdropFilter(_ filter: ImageFilter) -> any Widget {
        BackdropFilter(filter: filter, child: self)
    }

    /// Draws `painter` over the child.
    public func painted(_ painter: any CustomPainter) -> any Widget {
        CustomPaint(painter: painter, child: self)
    }

    // MARK: Gestures and pointers

    /// Runs `action` when `key` is pressed anywhere in the window, with or without keyboard focus. For example
    /// `.keyboardShortcut(.enter) { save() }` or `.keyboardShortcut(.s, modifiers: [Shortcut.command]) { save() }`.
    public func keyboardShortcut(
        _ key: KeyboardKey, modifiers: Set<String> = [], action: @escaping @MainActor () -> Void
    ) -> any Widget {
        KeyboardShortcut(shortcutKey: key, modifiers: modifiers, action: action, child: self)
    }

    /// Runs `action` when `key` is pressed anywhere in the window, with or without keyboard focus, while this widget is
    /// in the tree. `modifiers` use `Shortcut.command`, `Shortcut.shift`, `Shortcut.option` and `Shortcut.control`.
    public func keyboardShortcut(
        _ key: String, modifiers: Set<String> = [], action: @escaping @MainActor () -> Void
    ) -> any Widget {
        KeyboardShortcut(shortcutKey: key, modifiers: modifiers, action: action, child: self)
    }

    /// Calls `action` once for a single tap on the child.
    public func onTap(_ action: @escaping @MainActor () -> Void) -> any Widget {
        GestureDetector(onTap: action, child: self)
    }

    /// Calls `action` for a double tap on the child.
    public func onDoubleTap(_ action: @escaping @MainActor () -> Void) -> any Widget {
        GestureDetector(onDoubleTap: action, child: self)
    }

    /// Calls `action` after a long press on the child.
    public func onLongPress(_ action: @escaping @MainActor () -> Void) -> any Widget {
        GestureDetector(onLongPress: action, child: self)
    }

    /// Reports vertical drag distance on the child as it moves, and calls `end` when the drag finishes.
    public func onVerticalDrag(
        update: @escaping @MainActor (Double) -> Void, end: (@MainActor () -> Void)? = nil
    ) -> any Widget {
        GestureDetector(onVerticalDragUpdate: update, onVerticalDragEnd: end, child: self)
    }

    /// Reports trackpad pinch magnification on the child. Mouse input never reports one.
    public func onMagnify(_ action: @escaping @MainActor (Double) -> Void) -> any Widget {
        GestureDetector(onMagnify: action, child: self)
    }

    /// Calls `action` when the pointer goes down on the child.
    public func onPointerDown(_ action: @escaping @MainActor () -> Void) -> any Widget {
        Listener(onPointerDown: action, child: self)
    }

    /// Reports scroll-wheel or trackpad scroll offsets over the child.
    public func onScroll(_ action: @escaping @MainActor (Offset) -> Void) -> any Widget {
        Listener(onScroll: action, child: self)
    }

    /// Calls `onEnter` and `onExit` when the pointer enters or leaves the child.
    public func hover(
        onEnter: (@MainActor () -> Void)? = nil, onExit: (@MainActor () -> Void)? = nil
    ) -> any Widget {
        MouseRegion(onEnter: onEnter, onExit: onExit, child: self)
    }

    /// Shows `shape` as the cursor while the pointer is over the child.
    public func cursor(_ shape: CursorShape) -> any Widget {
        MouseRegion(cursor: shape, child: self)
    }

    /// Gives the child keyboard focus through `node`.
    public func focused(_ node: FocusNode) -> any Widget {
        Focus(node: node, child: self)
    }

    /// Describes the child to assistive technology. Give it a `label`, a `role`, and an `onTap` if it can be pressed.
    public func semantics(
        label: String? = nil, role: SemanticsRole = .none, onTap: (@MainActor () -> Void)? = nil
    ) -> any Widget {
        Semantics(label: label, role: role, onTap: onTap, child: self)
    }

    /// Describes the child as a checkbox, radio or switch (`role`) that is on or off, with an optional `label` and
    /// `onTap`.
    public func accessibilityToggle(
        _ isOn: Bool, role: SemanticsRole = .toggle, label: String? = nil, onTap: (@MainActor () -> Void)? = nil
    ) -> any Widget {
        Semantics(label: label, role: role, onTap: onTap, toggled: isOn, child: self)
    }

    /// Describes the child as a slider with the spoken `value`, such as "50%".
    public func accessibilitySlider(value: String, label: String? = nil) -> any Widget {
        Semantics(label: label, role: .slider, value: value, child: self)
    }

    /// Announces `label` to assistive technology for the child, without changing its role or tap behaviour.
    public func accessibilityLabel(_ label: String) -> any Widget {
        Semantics(label: label, child: self)
    }

    /// Gives assistive technology a hint to speak after the label.
    public func accessibilityHint(_ hint: String) -> any Widget {
        Semantics(hint: hint, child: self)
    }

    /// Leaves the child, and everything inside it, out of the accessibility tree when `hidden` is true.
    public func accessibilityHidden(_ hidden: Bool = true) -> any Widget {
        Semantics(isHidden: hidden, child: self)
    }

    // MARK: Shape, size and stacking

    /// Clips the child to a rounded rectangle with `radius`, as SwiftUI's `cornerRadius` does: the background is
    /// clipped too.
    public func cornerRadius(_ radius: Double) -> any Widget {
        ClipRRect(radius: radius, child: self)
    }

    /// Draws a border of `width` in `color` around the child, with no fill.
    public func border(_ color: Color, width: Double = 1) -> any Widget {
        DecoratedBox(borderWidth: width, borderColor: color, child: self)
    }

    /// Limits the child's size to the range given. An unbounded maximum is `.infinity`. The child is not stretched to
    /// fill the maximum, unlike SwiftUI's `frame`.
    public func frame(
        minWidth: Double = 0, maxWidth: Double = .infinity, minHeight: Double = 0, maxHeight: Double = .infinity
    ) -> any Widget {
        ConstrainedBox(
            constraints: BoxConstraints(
                minWidth: minWidth, maxWidth: maxWidth, minHeight: minHeight, maxHeight: maxHeight),
            child: self)
    }

    /// Draws `content` on top of the child. The child sets the size.
    public func overlay(_ content: any Widget) -> any Widget {
        Stack(children: [self, content])
    }

    /// Draws `content` behind the child. The child sets the size.
    public func background(_ content: any Widget) -> any Widget {
        Stack(children: [content, self])
    }

    /// Gives the child a key made from `value`, so its state is kept when its position in the tree changes.
    public func id<ID: Hashable>(_ value: ID) -> any Widget {
        Builder(key: .value(value), builder: { _ in self })
    }

    // MARK: Colour

    /// Sets the accent colour that widgets below this one use.
    public func tint(_ color: Color) -> any Widget {
        Theme(accent: color, child: self)
    }

    /// Sets the colour of text below this one that has no colour of its own.
    public func foregroundColor(_ color: Color) -> any Widget {
        StyledText(child: self) { $0.color = color }
    }

    // MARK: Font

    /// Sets the font of text below this one that has no style of its own. Any value left as `nil` keeps the inherited
    /// value.
    public func font(size: Double? = nil, weight: FontWeight? = nil, family: String? = nil) -> any Widget {
        StyledText(child: self) { style in
            if let size { style.fontSize = size }
            if let weight { style.weight = weight }
            if let family { style.fontFamily = family }
        }
    }

    /// Makes text below this one bold.
    public func bold() -> any Widget {
        StyledText(child: self) { $0.weight = .bold }
    }

    /// Makes text below this one italic.
    public func italic() -> any Widget {
        StyledText(child: self) { $0.italic = true }
    }
}

/// One or both layout axes, for modifiers that act per axis.
public struct AxisSet: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    /// The horizontal axis (width).
    public static let horizontal = AxisSet(rawValue: 1)
    /// The vertical axis (height).
    public static let vertical = AxisSet(rawValue: 2)
    /// Both axes.
    public static let all: AxisSet = [.horizontal, .vertical]
}

/// Which sides of a box a modifier applies to, as SwiftUI's `Edge.Set`.
public struct EdgeSet: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let top = EdgeSet(rawValue: 1 << 0)
    public static let leading = EdgeSet(rawValue: 1 << 1)
    public static let bottom = EdgeSet(rawValue: 1 << 2)
    public static let trailing = EdgeSet(rawValue: 1 << 3)
    public static let horizontal: EdgeSet = [.leading, .trailing]
    public static let vertical: EdgeSet = [.top, .bottom]
    public static let all: EdgeSet = [.top, .leading, .bottom, .trailing]
}

extension Widget {
    /// Pads the sides in `edges` by `length`. The other sides get no padding.
    public func padding(_ edges: EdgeSet, _ length: Double) -> any Widget {
        let insets = EdgeInsets(
            top: edges.contains(.top) ? length : 0,
            left: edges.contains(.leading) ? length : 0,
            bottom: edges.contains(.bottom) ? length : 0,
            right: edges.contains(.trailing) ? length : 0)
        return Padding(padding: insets, child: self)
    }

    /// Gives the child a fixed width and height (either may be `nil` to keep the child's size) and places it at
    /// `alignment` inside that frame.
    public func frame(width: Double? = nil, height: Double? = nil, alignment: Alignment = .center) -> any Widget {
        SizedBox(width: width, height: height, child: Align(alignment: alignment, child: self))
    }
}

extension ScrollView {
    /// Shows or hides the scrollbar. Only scroll views have one, so this is not available on other widgets.
    public func scrollIndicators(_ visible: Bool) -> ScrollView {
        var copy = self
        copy.showsScrollbar = visible
        return copy
    }
}

/// Changes the `TextStyle` that text below it inherits. It reads the inherited style when it builds, so a change
/// made higher up still reaches it.
struct StyledText: ComponentWidget {
    var key: Key?
    let child: any Widget
    let change: @MainActor (inout TextStyle) -> Void

    init(key: Key? = nil, child: any Widget, change: @escaping @MainActor (inout TextStyle) -> Void) {
        self.key = key
        self.child = child
        self.change = change
    }

    func build(context: any BuildContext) -> any Widget {
        var style = context.defaultTextStyle ?? TextStyle()
        change(&style)
        return DefaultTextStyle(style: style, child: child)
    }
}

// MARK: SwiftUI modifiers that need no platform support

extension Widget {
    // MARK: Lifecycle

    /// Runs `action` once, right after the widget is first built.
    public func onAppear(_ action: @escaping @MainActor () -> Void) -> any Widget {
        LifecycleObserver(onAppear: action, child: self)
    }

    /// Runs `action` when the widget leaves the tree.
    public func onDisappear(_ action: @escaping @MainActor () -> Void) -> any Widget {
        LifecycleObserver(onDisappear: action, child: self)
    }

    /// Runs `action(old, new)` after a build in which `value` changed. With `initial`, it also runs after the first
    /// build, with the same value for both arguments.
    public func onChange<Value: Equatable>(
        of value: Value, initial: Bool = false, _ action: @escaping @MainActor (Value, Value) -> Void
    ) -> any Widget {
        ChangeObserver(value: value, initial: initial, action: action, child: self)
    }

    /// Starts `work` when the widget appears and cancels it when the widget leaves the tree.
    public func task(
        priority: TaskPriority? = nil, _ work: @escaping @MainActor @Sendable () async -> Void
    ) -> any Widget {
        TaskObserver(priority: priority, work: work, child: self)
    }

    // MARK: Layout

    /// Gives the widget its ideal size on the chosen axes instead of the space offered.
    public func fixedSize(horizontal: Bool = true, vertical: Bool = true) -> any Widget {
        FixedSize(horizontal: horizontal, vertical: vertical, child: self)
    }

    /// Centres the widget at (`x`, `y`) in the space the parent gives. The widget's parent should offer bounded
    /// space, as a `Stack` or a sized box does.
    public func position(x: Double, y: Double) -> any Widget {
        PositionedAt(x: x, y: y, child: self)
    }

    /// Sizes the widget as a share of the space its parent offers (SwiftUI's `containerRelativeFrame`). With `count`
    /// columns and `spacing` between them, the widget spans `span` columns on each axis in `axes`.
    public func containerRelativeFrame(
        _ axes: AxisSet = .all, count: Int = 1, span: Int = 1, spacing: Double = 0,
        alignment: Alignment = .center
    ) -> any Widget {
        let child = self
        return LayoutBuilder { _, constraints in
            func share(_ extent: Double) -> Double? {
                guard extent.isFinite, count > 0 else { return nil }
                let columns = Double(count)
                let column = (extent - spacing * (columns - 1)) / columns
                return column * Double(span) + spacing * Double(Swift.max(0, span - 1))
            }
            return SizedBox(
                width: axes.contains(.horizontal) ? share(constraints.maxWidth) : nil,
                height: axes.contains(.vertical) ? share(constraints.maxHeight) : nil,
                child: Align(alignment: alignment, child: child))
        }
    }

    // MARK: Colour filters and blur

    /// Draws the widget through `filter`.
    public func colorFilter(_ filter: ColorFilter) -> any Widget {
        Filtered(colorFilter: filter, child: self)
    }

    /// Multiplies the widget's colours by `color`.
    public func colorMultiply(_ color: Color) -> any Widget {
        Filtered(colorFilter: .modulate(color), child: self)
    }

    /// Fades the widget's colours toward grey: 0 is unchanged and 1 is fully grey.
    public func grayscale(_ amount: Double) -> any Widget {
        Filtered(colorFilter: .saturation(1 - Swift.min(1, Swift.max(0, amount))), child: self)
    }

    /// Scales colour saturation: 1 is unchanged, 0 is grey, above 1 adds colour.
    public func saturation(_ amount: Double) -> any Widget {
        Filtered(colorFilter: .saturation(amount), child: self)
    }

    /// Lightens (positive) or darkens (negative) the widget's colours: 0 is unchanged, 1 is white.
    public func brightness(_ amount: Double) -> any Widget {
        Filtered(colorFilter: .brightness(amount), child: self)
    }

    /// Scales the widget's contrast: 1 is unchanged, 0 is flat grey.
    public func contrast(_ amount: Double) -> any Widget {
        Filtered(colorFilter: .contrast(amount), child: self)
    }

    /// Turns the widget's hues by `radians`.
    public func hueRotation(_ radians: Double) -> any Widget {
        Filtered(colorFilter: .hueRotation(radians), child: self)
    }

    /// Blurs the widget by `radius` points. The software backend does not blur.
    public func blur(radius: Double) -> any Widget {
        Filtered(imageFilter: radius > 0 ? .blur(sigmaX: radius, sigmaY: radius) : nil, child: self)
    }

    /// Sets the foreground colour of text and icons below. Only colours are supported.
    public func foregroundStyle(_ color: Color) -> any Widget {
        foregroundColor(color)
    }
}

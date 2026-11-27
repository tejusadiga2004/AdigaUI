import AdigaFoundation
@testable import AdigaFramework
import AdigaGraphics
import Testing

/// Modifiers wrap the widget they are called on, outside-in: each call adds one wrapper around everything before it.
@MainActor
@Suite struct ModifierTests {
    @Test func paddingWrapsTheWidget() {
        let widget = Text("a").padding(.all(16))
        #expect(widget is Padding)
        #expect((widget as? Padding)?.child is Text)
    }

    @Test func modifiersChainOutsideIn() {
        let chained = Text("a").padding(.all(4)).background(.white)
        // The last modifier is the outermost wrapper.
        let colored = chained as? ColoredBox
        #expect(colored != nil)
        #expect(colored?.child is Padding)
        #expect((colored?.child as? Padding)?.child is Text)
    }

    @Test func sizedUsesSizedBox() {
        let widget = Text("a").sized(width: 100, height: 40)
        #expect(widget is SizedBox)
    }

    @Test func tapModifierSetsTheTapHandler() {
        let widget = Text("a").onTap {}
        let detector = widget as? GestureDetector
        #expect(detector?.onTap != nil)
        #expect(detector?.onDoubleTap == nil)
    }

    @Test func doubleTapAndLongPressSetTheirOwnHandlers() {
        let doubled = Text("a").onDoubleTap {} as? GestureDetector
        #expect(doubled?.onDoubleTap != nil)
        #expect(doubled?.onTap == nil)
        let pressed = Text("a").onLongPress {} as? GestureDetector
        #expect(pressed?.onLongPress != nil)
    }

    @Test func expandedAndFlexibleUseParentDataWidgets() {
        #expect(Text("a").expanded() is Expanded)
        #expect(Text("a").flexible(flex: 2) is Flexible)
    }

    @Test func positionedUsesPositioned() {
        #expect(Text("a").positioned(left: 0, top: 0) is Positioned)
    }

    @Test func clippingOverloadsPickTheRightWidget() {
        #expect(Text("a").clipped() is ClipRect)
        #expect(Text("a").clipped(cornerRadius: 8) is ClipRRect)
    }

    @Test func semanticsSetsLabelAndRole() {
        let widget = Text("a").semantics(label: "Add", role: .button) as? Semantics
        #expect(widget?.label == "Add")
        #expect(widget?.role == .button)
    }

    @Test func centeredUsesCenter() {
        #expect(Text("a").centered() is Center)
    }

    @Test func offsetTranslatesWithoutAPivot() {
        let transform = Text("a").offset(x: 3, y: 4) as? Transform
        #expect(transform?.matrix == .translation(3, 4))
        #expect(transform?.pivot == .topLeft)
    }

    @Test func rotationTurnsAboutTheCentre() {
        let transform = Text("a").rotationEffect(.pi / 2) as? Transform
        #expect(transform?.matrix == .rotationZ(.pi / 2))
        #expect(transform?.pivot == .center)
    }

    @Test func scaleEffectScalesAboutTheCentre() {
        let both = Text("a").scaleEffect(2) as? Transform
        #expect(both?.matrix == .scale(2, 2))
        #expect(both?.pivot == .center)
        let one = Text("a").scaleEffect(x: 2) as? Transform
        #expect(one?.matrix == .scale(2, 1))
    }

    @Test func hiddenMakesTheChildTransparentAndIgnoresPointers() {
        let ignore = Text("a").hidden() as? IgnorePointer
        #expect(ignore?.ignoring == true)
        let opacity = ignore?.child as? Opacity
        #expect(opacity?.opacity == 0)
        #expect(opacity?.child is Text)
    }

    @Test func cornerRadiusClipsWithARoundedRectangle() {
        let clip = Text("a").cornerRadius(8) as? ClipRRect
        #expect(clip?.radius == 8)
    }

    @Test func borderDrawsAnUnfilledBorder() {
        let box = Text("a").border(.black, width: 2) as? DecoratedBox
        #expect(box?.borderWidth == 2)
        #expect(box?.borderColor == .black)
        #expect(box?.color == nil)
    }

    @Test func frameLimitsTheConstraints() {
        let box = Text("a").frame(minWidth: 10, maxWidth: 200) as? ConstrainedBox
        #expect(box?.constraints.minWidth == 10)
        #expect(box?.constraints.maxWidth == 200)
        #expect(box?.constraints.maxHeight == .infinity)
    }

    @Test func overlayPutsTheContentAfterTheChild() {
        let stack = Text("a").overlay(Text("b")) as? Stack
        #expect(stack?.children.count == 2)
        #expect(stack?.children.last is Text)
    }

    @Test func backgroundWidgetPutsTheContentBeforeTheChild() {
        let stack = Text("a").background(Text("b")) as? Stack
        #expect(stack?.children.first is Text)
        #expect(stack?.children.count == 2)
    }

    @Test func idUsesAValueKey() {
        let builder = Text("a").id("row-1") as? Builder
        #expect(builder?.key == Key.value("row-1"))
    }

    @Test func tintSetsTheAccent() {
        let theme = Text("a").tint(.black) as? Theme
        #expect(theme?.accent == .black)
    }

    @Test func fontChangesOnlyTheFieldsGiven() {
        var style = TextStyle(fontSize: 12, weight: .bold, color: .black)
        let change = (Text("a").font(size: 20) as? StyledText)?.change
        change?(&style)
        #expect(style.fontSize == 20)
        #expect(style.weight == .bold)
    }

    @Test func boldAndItalicSetTheirFields() {
        var style = TextStyle()
        (Text("a").bold() as? StyledText)?.change(&style)
        #expect(style.weight == .bold)
        #expect(style.italic == false)
        (Text("a").italic() as? StyledText)?.change(&style)
        #expect(style.italic)
    }

    @Test func foregroundColorSetsTheTextColour() {
        var style = TextStyle()
        (Text("a").foregroundColor(.black) as? StyledText)?.change(&style)
        #expect(style.color == .black)
    }

    @Test func edgePaddingPadsOnlyTheSidesGiven() {
        let padding = Text("a").padding(.horizontal, 8) as? Padding
        #expect(padding?.padding == EdgeInsets(top: 0, left: 8, bottom: 0, right: 8))
        let top = Text("a").padding(.top, 3) as? Padding
        #expect(top?.padding == EdgeInsets(top: 3, left: 0, bottom: 0, right: 0))
    }

    @Test func edgeSetAllCoversEverySide() {
        let padding = Text("a").padding(.all, 5) as? Padding
        #expect(padding?.padding == EdgeInsets.all(5))
    }

    @Test func frameFixesTheSizeAndAlignsTheChild() {
        let sized = Text("a").frame(width: 50, height: 20, alignment: .topLeft) as? SizedBox
        #expect(sized?.width == 50)
        #expect(sized?.height == 20)
        let align = sized?.child as? Align
        #expect(align?.alignment == .topLeft)
        #expect(align?.child is Text)
    }

    @Test func scrollIndicatorsTurnTheScrollbarOnAndOff() {
        let scroll = ScrollView(controller: ScrollController(), slivers: [])
        #expect(scroll.showsScrollbar)
        #expect(scroll.scrollIndicators(false).showsScrollbar == false)
    }

    @Test func allowsHitTestingIsTheInverseOfIgnoring() {
        #expect((Text("a").allowsHitTesting(false) as? IgnorePointer)?.ignoring == true)
        #expect((Text("a").allowsHitTesting(true) as? IgnorePointer)?.ignoring == false)
    }

    @Test func disabledIgnoresPointersButKeepsTheChild() {
        let disabled = Text("a").disabled() as? IgnorePointer
        #expect(disabled?.ignoring == true)
        #expect(disabled?.child is Text)
    }

    @Test func shadowSetsTheDecoratedBoxShadow() {
        let box = Text("a").shadow(radius: 6, x: 2, y: 3) as? DecoratedBox
        #expect(box?.shadow?.blurRadius == 6)
        #expect(box?.shadow?.offset == Offset(dx: 2, dy: 3))
        #expect(box?.child is Text)
    }

    @Test func clipShapeCircleUsesClipOval() {
        #expect(Text("a").clipShape(.circle) is ClipOval)
    }

    @Test func accessibilityHintAndHiddenSetSemanticsFields() {
        let hinted = Text("a").accessibilityHint("Opens the todo") as? Semantics
        #expect(hinted?.hint == "Opens the todo")
        let hidden = Text("a").accessibilityHidden() as? Semantics
        #expect(hidden?.isHidden == true)
        let shown = Text("a").accessibilityHidden(false) as? Semantics
        #expect(shown?.isHidden == false)
    }
}

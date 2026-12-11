# Widget class hierarchy

Every widget is a value type that conforms to `Widget`, directly or through one of the protocols below. Swift has no widget base class, so the hierarchy is a protocol hierarchy. Each concrete widget is a `struct`.

Counts: ComponentWidget 42, SingleChildRenderObjectWidget 28, MultiChildRenderObjectWidget 8, LeafRenderObjectWidget 3, RenderObjectWidget 1, InheritedWidget 9, ParentDataWidget 4. Total 95 concrete widgets. Taken from the source on the date of writing; update it when widgets are added.

## Protocols

```mermaid
flowchart TB
    Widget([Widget])
    Widget --> ComponentWidget([ComponentWidget])
    Widget --> RenderObjectWidget([RenderObjectWidget])
    Widget --> ProxyWidget([ProxyWidget])
    RenderObjectWidget --> LeafRenderObjectWidget([LeafRenderObjectWidget])
    RenderObjectWidget --> SingleChildRenderObjectWidget([SingleChildRenderObjectWidget])
    RenderObjectWidget --> MultiChildRenderObjectWidget([MultiChildRenderObjectWidget])
    ProxyWidget --> InheritedWidget([InheritedWidget])
    ProxyWidget --> ParentDataWidget([ParentDataWidget])
```

| Protocol | Element it creates | Role |
|---|---|---|
| `ComponentWidget` | `ComponentElement` | Composes other widgets in `build`. State comes from `@State` and `@Observed`. |
| `LeafRenderObjectWidget` | `LeafRenderObjectElement` | Owns a render object and has no children. |
| `SingleChildRenderObjectWidget` | `SingleChildRenderObjectElement` | Owns a render object with one child. |
| `MultiChildRenderObjectWidget` | `MultiChildRenderObjectElement` | Owns a render object with many children. |
| `InheritedWidget` | `InheritedElement` | Passes data down; descendants that read it rebuild when it changes. |
| `ParentDataWidget` | `ParentDataElement` | Sets layout data on the child's parent (flex factor, position). |

## ComponentWidget

Built from other widgets. Material and Cupertino widgets live in their own packages.

```mermaid
flowchart LR
    P([ComponentWidget])

    subgraph AdigaFramework
        direction TB

        F_ActivatingFocus[ActivatingFocus]

        F_AnimatedContainer[AnimatedContainer]

        F_AnimatedOpacity[AnimatedOpacity]

        F_AnimatedPadding[AnimatedPadding]

        F_Builder[Builder]

        F_Container[Container]

        F_CustomScrollView[CustomScrollView]

        F_DirectionalPadding[DirectionalPadding]

        F_Focus[Focus]

        F_GestureDetector[GestureDetector]

        F_GridView[GridView]

        F_LazyListView[LazyListView]

        F_ListView[ListView]

        F_ListenableBuilder[ListenableBuilder]

        F_MouseRegion[MouseRegion]

        F_Navigator[Navigator]

        F_ObservationBuilder[ObservationBuilder]

        F_Overlay[Overlay]

        F_ScrollView[ScrollView]

        F_Text[Text]

        F_TextField[TextField]

        F_TweenAnimationBuilder[TweenAnimationBuilder]

    end

    P --> F_ActivatingFocus

    P --> F_AnimatedContainer

    P --> F_AnimatedOpacity

    P --> F_AnimatedPadding

    P --> F_Builder

    P --> F_Container

    P --> F_CustomScrollView

    P --> F_DirectionalPadding

    P --> F_Focus

    P --> F_GestureDetector

    P --> F_GridView

    P --> F_LazyListView

    P --> F_ListView

    P --> F_ListenableBuilder

    P --> F_MouseRegion

    P --> F_Navigator

    P --> F_ObservationBuilder

    P --> F_Overlay

    P --> F_ScrollView

    P --> F_Text

    P --> F_TextField

    P --> F_TweenAnimationBuilder

    subgraph AdigaMaterial
        direction TB

        M_AppBar[AppBar]

        M_Button[Button]

        M_Card[Card]

        M_Checkbox[Checkbox]

        M_ContextArea[ContextArea]

        M_ContextMenu[ContextMenu]

        M_Dialog[Dialog]

        M_Divider[Divider]

        M_Dropdown[Dropdown]

        M_ListTile[ListTile]

        M_Radio[Radio]

        M_Scaffold[Scaffold]

        M_Slider[Slider]

        M_Switch[Switch]

        M_Tabs[Tabs]

        M_Tooltip[Tooltip]

    end

    P --> M_AppBar

    P --> M_Button

    P --> M_Card

    P --> M_Checkbox

    P --> M_ContextArea

    P --> M_ContextMenu

    P --> M_Dialog

    P --> M_Divider

    P --> M_Dropdown

    P --> M_ListTile

    P --> M_Radio

    P --> M_Scaffold

    P --> M_Slider

    P --> M_Switch

    P --> M_Tabs

    P --> M_Tooltip

    subgraph AdigaCupertino
        direction TB

        C_CupertinoButton[CupertinoButton]

        C_CupertinoDialog[CupertinoDialog]

        C_CupertinoNavigationBar[CupertinoNavigationBar]

        C_CupertinoSwitch[CupertinoSwitch]

    end

    P --> C_CupertinoButton

    P --> C_CupertinoDialog

    P --> C_CupertinoNavigationBar

    P --> C_CupertinoSwitch

```

## SingleChildRenderObjectWidget

```mermaid
flowchart LR
    P([SingleChildRenderObjectWidget])

    subgraph AdigaFramework
        direction TB

        F_Align[Align]

        F_AspectRatio[AspectRatio]

        F_BackdropFilter[BackdropFilter]

        F_Center[Center]

        F_ClipOval[ClipOval]

        F_ClipPath[ClipPath]

        F_ClipRRect[ClipRRect]

        F_ClipRect[ClipRect]

        F_ColoredBox[ColoredBox]

        F_ConstrainedBox[ConstrainedBox]

        F_CustomPaint[CustomPaint]

        F_DecoratedBox[DecoratedBox]

        F_Filtered[Filtered]

        F_FittedBox[FittedBox]

        F_FixedSize[FixedSize]

        F_FocusAttach[FocusAttach]

        F_IgnorePointer[IgnorePointer]

        F_LimitedBox[LimitedBox]

        F_Listener[Listener]

        F_Opacity[Opacity]

        F_Padding[Padding]

        F_PositionedAt[PositionedAt]

        F_RootWidget[RootWidget]

        F_Semantics[Semantics]

        F_SizedBox[SizedBox]

        F_SliverPadding[SliverPadding]

        F_SliverToBoxAdapter[SliverToBoxAdapter]

        F_Transform[Transform]

    end

    P --> F_Align

    P --> F_AspectRatio

    P --> F_BackdropFilter

    P --> F_Center

    P --> F_ClipOval

    P --> F_ClipPath

    P --> F_ClipRRect

    P --> F_ClipRect

    P --> F_ColoredBox

    P --> F_ConstrainedBox

    P --> F_CustomPaint

    P --> F_DecoratedBox

    P --> F_Filtered

    P --> F_FittedBox

    P --> F_FixedSize

    P --> F_FocusAttach

    P --> F_IgnorePointer

    P --> F_LimitedBox

    P --> F_Listener

    P --> F_Opacity

    P --> F_Padding

    P --> F_PositionedAt

    P --> F_RootWidget

    P --> F_Semantics

    P --> F_SizedBox

    P --> F_SliverPadding

    P --> F_SliverToBoxAdapter

    P --> F_Transform

```

## MultiChildRenderObjectWidget

```mermaid
flowchart LR
    P([MultiChildRenderObjectWidget])

    subgraph AdigaFramework
        direction TB

        F_Column[Column]

        F_Flex[Flex]

        F_Row[Row]

        F_SliverGrid[SliverGrid]

        F_SliverList[SliverList]

        F_Stack[Stack]

        F_Viewport[Viewport]

        F_Wrap[Wrap]

    end

    P --> F_Column

    P --> F_Flex

    P --> F_Row

    P --> F_SliverGrid

    P --> F_SliverList

    P --> F_Stack

    P --> F_Viewport

    P --> F_Wrap

```

## LeafRenderObjectWidget

```mermaid
flowchart LR
    P([LeafRenderObjectWidget])

    subgraph AdigaFramework
        direction TB

        F_Image[Image]

        F_NativeWidget[NativeWidget]
        F_Scrollbar[Scrollbar]

    end

    P --> F_Image

    P --> F_NativeWidget
    P --> F_Scrollbar

```

## RenderObjectWidget (direct)

`LayoutBuilder` conforms to `RenderObjectWidget` directly, because it builds its child during layout.

## InheritedWidget

```mermaid
flowchart LR
    P([InheritedWidget])

    subgraph AdigaFramework
        direction TB

        F_DefaultTextStyle[DefaultTextStyle]

        F_Directionality[Directionality]

        F_EnvironmentScope[EnvironmentScope]

        F_MediaQuery[MediaQuery]

        F_NavigatorScope[NavigatorScope]

        F_Theme[Theme]

        F_TickerScope[TickerScope]

    end

    P --> F_DefaultTextStyle

    P --> F_Directionality

    P --> F_EnvironmentScope

    P --> F_MediaQuery

    P --> F_NavigatorScope

    P --> F_Theme

    P --> F_TickerScope

    subgraph AdigaMaterial
        direction TB

        M_MaterialTheme[MaterialTheme]

    end

    P --> M_MaterialTheme

    subgraph AdigaCupertino
        direction TB

        C_CupertinoTheme[CupertinoTheme]

    end

    P --> C_CupertinoTheme

```

## ParentDataWidget

Only meaningful directly inside the parent that reads their data: `Expanded`, `Flexible` and `Spacer` in a `Row`, `Column` or `Flex`; `Positioned` in a `Stack`.

```mermaid
flowchart LR
    P([ParentDataWidget])

    subgraph AdigaFramework
        direction TB

        F_Expanded[Expanded]

        F_Flexible[Flexible]

        F_Positioned[Positioned]

        F_Spacer[Spacer]

    end

    P --> F_Expanded

    P --> F_Flexible

    P --> F_Positioned

    P --> F_Spacer

```

## Not widgets

The modifiers (`.padding`, `.frame`, `.background`, and so on) are methods on `Widget`. Each wraps the receiver in one of the widgets above, so they add no types of their own. See `docs/widgets.md` for each widget's parameters.

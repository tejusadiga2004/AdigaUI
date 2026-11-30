import AdigaFoundation
import AdigaFramework
import AdigaGraphics

/// The M2 exit app (E13 to E15): a list of todos with a text field to add them, tap-to-open detail screens, and
/// toggle and delete buttons. The list lives in a `Navigator`, so each todo opens as a pushed route.
///
/// Every button and todo title is wrapped in `Semantics`, so VoiceOver announces it (E18). Every button can also be
/// reached with Tab and pressed with Enter or Space (E13).
/// Layout is fixed for now: the window width sets the list width. Enter does not submit the new title; use Add.
public struct TodoApp: ComponentWidget {
    /// The todos shown.
    public let model: TodoModel
    /// Holds the text of the new-todo field.
    public let input: TextEditingController
    /// Keyboard focus for the new-todo field.
    public let inputFocus: FocusNode
    /// Routes: the list is the home route, and each todo's detail is pushed on top.
    public let navigation: NavigationController
    /// Scroll position of the list.
    public let scroll: ScrollController

    /// Creates the app for `model`.
    public init(model: TodoModel) {
        self.model = model
        input = TextEditingController()
        inputFocus = FocusNode()
        scroll = ScrollController()
        let input = input
        let inputFocus = inputFocus
        let scroll = scroll
        let buttonFocus = TodoFocusNodes()
        navigation = NavigationController { _ in
            TodoListPage(
                model: model, input: input, inputFocus: inputFocus, scroll: scroll, buttonFocus: buttonFocus)
        }
    }

    /// The navigator that shows the list and its detail routes.
    public func build(context: any BuildContext) -> any Widget {
        Navigator(controller: navigation)
    }
}

/// The focus nodes of the todo buttons, by name. A button keeps its node across rebuilds, so the focus stays on it.
@MainActor
final class TodoFocusNodes {
    private var nodes: [String: FocusNode] = [:]

    /// The node for the button called `name`, made on first use.
    func node(_ name: String) -> FocusNode {
        if let node = nodes[name] {
            return node
        }
        let node = FocusNode()
        nodes[name] = node
        return node
    }
}

/// Palette used by the todo screens.
enum TodoColors {
    static let background = Color(value: 0xFFFF_FFFF)
    static let text = Color(value: 0xFF21_2121)
    static let muted = Color(value: 0xFF9E_9E9E)
    static let accent = Color(value: 0xFF1E_88E5)
    static let danger = Color(value: 0xFFE5_3935)
    static let rowDivider = Color(value: 0xFFEE_EEEE)
}

/// The list screen: title, the add row, and the todos.
struct TodoListPage: ComponentWidget {
    let model: TodoModel
    let input: TextEditingController
    let inputFocus: FocusNode
    let scroll: ScrollController
    let buttonFocus: TodoFocusNodes

    func build(context: any BuildContext) -> any Widget {
        let navigator = context.navigator
        let add: @MainActor () -> Void = {
            if model.add(input.text) != nil {
                input.text = ""
            }
        }
        return ColoredBox(
            color: TodoColors.background,
            child: Padding(
                padding: .all(16),
                child: Column(children: [
                    Text("Todos", style: TextStyle(fontSize: 24, weight: .bold, color: TodoColors.text)),
                    SizedBox(height: 12),
                    SizedBox(
                        height: 36,
                        child: Row(children: [
                            Expanded(
                                child: ColoredBox(
                                    color: TodoColors.rowDivider,
                                    child: TextField(
                                        controller: input, focusNode: inputFocus,
                                        style: TextStyle(fontSize: 16, color: TodoColors.text)))),
                            SizedBox(width: 8),
                            SizedBox(
                                width: 64,
                                child: ActivatingFocus(
                                    node: buttonFocus.node("add"), onActivate: add,
                                    child: Semantics(
                                        label: "Add todo", role: .button, onTap: add,
                                        child: GestureDetector(
                                            onTap: add,
                                            child: ColoredBox(
                                                color: TodoColors.accent,
                                                child: Text(
                                                    "Add",
                                                    style: TextStyle(fontSize: 16, weight: .bold, color: .white))))))),
                        ])),
                    SizedBox(height: 12),
                    Expanded(
                        child: ListenableBuilder(listenable: model) { _ in
                            let items = model.items
                            return ListView.builder(
                                controller: scroll,
                                itemExtent: 44,
                                itemCount: items.count
                            ) { index in
                                TodoRow(
                                    item: items[index], model: model, buttonFocus: buttonFocus,
                                    open: {
                                        navigator?.push { _ in
                                            TodoDetailPage(model: model, id: items[index].id, buttonFocus: buttonFocus)
                                        }
                                    })
                            }
                        }),
                ])))
    }
}

/// One todo in the list: a toggle, the title (opens the detail screen), and a delete button. The three are siblings,
/// not nested, so a tap reaches only one of them.
struct TodoRow: ComponentWidget {
    let item: TodoModel.Item
    let model: TodoModel
    let buttonFocus: TodoFocusNodes
    let open: @MainActor () -> Void

    func build(context: any BuildContext) -> any Widget {
        let id = item.id
        let toggle: @MainActor () -> Void = { model.toggle(id) }
        let delete: @MainActor () -> Void = { model.delete(id) }
        return SizedBox(
            height: 44,
            child: ColoredBox(
                color: TodoColors.background,
                child: Row(children: [
                    SizedBox(
                        width: 44,
                        child: ActivatingFocus(
                            node: buttonFocus.node("row-toggle-\(id)"), onActivate: toggle,
                            child: Semantics(
                                label: item.done ? "Mark open: \(item.title)" : "Mark done: \(item.title)",
                                role: .button, onTap: toggle,
                                child: GestureDetector(
                                    onTap: toggle,
                                    child: Text(
                                        item.done ? "[x]" : "[ ]",
                                        style: TextStyle(
                                            fontSize: 16, color: item.done ? TodoColors.accent : TodoColors.text)))))),
                    Expanded(
                        child: ActivatingFocus(
                            node: buttonFocus.node("row-open-\(id)"), onActivate: open,
                            child: Semantics(
                                label: item.title, role: .button, onTap: open,
                                child: GestureDetector(
                                    onTap: open,
                                    child: Text(
                                        item.title,
                                        style: TextStyle(
                                            fontSize: 16, color: item.done ? TodoColors.muted : TodoColors.text)))))),
                    SizedBox(
                        width: 64,
                        child: ActivatingFocus(
                            node: buttonFocus.node("row-delete-\(id)"), onActivate: delete,
                            child: Semantics(
                                label: "Delete \(item.title)", role: .button, onTap: delete,
                                child: GestureDetector(
                                    onTap: delete,
                                    child: Text("Delete", style: TextStyle(fontSize: 14, color: TodoColors.danger)))))),
                ])))
    }
}

/// The detail screen for one todo: its title, a done toggle, delete, and back. Deleting or going back pops.
struct TodoDetailPage: ComponentWidget {
    let model: TodoModel
    let id: Int
    let buttonFocus: TodoFocusNodes

    func build(context: any BuildContext) -> any Widget {
        let navigator = context.navigator
        let id = id
        let model = model
        let buttonFocus = buttonFocus
        return ListenableBuilder(listenable: model) { _ in
            let item = model.item(id)
            let back: @MainActor () -> Void = { _ = navigator?.pop() }
            let toggle: @MainActor () -> Void = { model.toggle(id) }
            let delete: @MainActor () -> Void = {
                model.delete(id)
                _ = navigator?.pop()
            }
            return ColoredBox(
                color: TodoColors.background,
                child: Padding(
                    padding: .all(16),
                    child: Column(children: [
                        SizedBox(
                            height: 44,
                            child: ActivatingFocus(
                                node: buttonFocus.node("back"), onActivate: back,
                                child: Semantics(
                                    label: "Back", role: .button, onTap: back,
                                    child: GestureDetector(
                                        onTap: back,
                                        child: Text("Back", style: TextStyle(fontSize: 16, color: TodoColors.accent)))))),
                        SizedBox(height: 12),
                        Semantics(
                            label: item?.title ?? "Deleted todo", role: .text,
                            child: Text(
                                item?.title ?? "This todo was deleted",
                                style: TextStyle(fontSize: 24, weight: .bold, color: TodoColors.text))),
                        SizedBox(height: 12),
                        SizedBox(
                            height: 44,
                            child: ActivatingFocus(
                                node: buttonFocus.node("detail-toggle-\(id)"), onActivate: toggle,
                                child: Semantics(
                                    label: (item?.done ?? false) ? "Mark as open" : "Mark as done",
                                    role: .button, onTap: toggle,
                                    child: GestureDetector(
                                        onTap: toggle,
                                        child: Text(
                                            (item?.done ?? false) ? "Mark as open" : "Mark as done",
                                            style: TextStyle(fontSize: 16, color: TodoColors.accent)))))),
                        SizedBox(
                            height: 44,
                            child: ActivatingFocus(
                                node: buttonFocus.node("detail-delete-\(id)"), onActivate: delete,
                                child: Semantics(
                                    label: "Delete todo", role: .button, onTap: delete,
                                    child: GestureDetector(
                                        onTap: delete,
                                        child: Text(
                                            "Delete todo", style: TextStyle(fontSize: 16, color: TodoColors.danger)))))),
                    ])))
        }
    }
}

#if os(Linux)
import AdigaFoundation
import AdigaPlatform
import CGio
import Dispatch
import Foundation
import Synchronization

// AT-SPI bridge for Linux (E18-S2-T5, T6). Each Wayland window is one AT-SPI application on the accessibility bus. A
// screen reader (Orca) reads the tree through GDBus calls, which this file answers on a GLib thread. The tree is copied
// into a locked snapshot on the main thread, and a `DoAction` press runs the app's press handler on the main thread.
//
// Objects: the application is `/org/a11y/atspi/accessible/root`; each framework node is `/org/a11y/atspi/accessible/n<id>`.
// Each object is registered on its own path with its interfaces (GDBus needs the introspection XML for each one).
// Interfaces: Accessible, Component, Action (pressable nodes) and Application (the root).
// Limits: the framework has no focus request, so `GrabFocus` reports false. Wayland does not give a window's screen
// position, so extents are relative to the window.

/// One node of the published tree, as AT-SPI reports it.
struct AtSpiNode: Sendable {
    let id: Int
    /// The AT-SPI role number (`Atspi.Role`).
    let role: UInt32
    let name: String?
    let description: String?
    let value: String?
    let x: Int32
    let y: Int32
    let width: Int32
    let height: Int32
    let children: [Int]
    let parent: Int?
    let pressable: Bool
    let isOn: Bool?
}

/// The whole published tree. `topID` is the window's root node, a child of the application.
struct AtSpiSnapshot: Sendable {
    var nodes: [Int: AtSpiNode] = [:]
    var topID: Int?
    var applicationName = ""
}

/// The AT-SPI role numbers the framework's roles map to (`Atspi.Role` in the installed library).
enum AtSpiRoles {
    static let application: UInt32 = 75
    static let panel: UInt32 = 39
    static let pushButton: UInt32 = 43
    static let checkBox: UInt32 = 7
    static let radioButton: UInt32 = 44
    static let toggleButton: UInt32 = 62
    static let slider: UInt32 = 51
    static let staticText: UInt32 = 116

    static func role(for role: AccessibilityNode.Role) -> UInt32 {
        switch role {
        case .group: panel
        case .staticText: staticText
        case .button: pushButton
        case .checkBox: checkBox
        case .radioButton: radioButton
        case .switchControl: toggleButton
        case .slider: slider
        }
    }

    static func name(for role: UInt32) -> String {
        switch role {
        case application: "application"
        case panel: "panel"
        case pushButton: "push button"
        case checkBox: "check box"
        case radioButton: "radio button"
        case toggleButton: "toggle button"
        case slider: "slider"
        case staticText: "static"
        default: "unknown"
        }
    }
}

/// The AT-SPI state numbers (`Atspi.StateType` in the installed library).
enum AtSpiStates {
    static let checked = 4
    static let enabled = 8
    static let focusable = 11
    static let sensitive = 24
    static let showing = 25
    static let visible = 30
    static let checkable = 41
}

/// The AT-SPI bridge for one Wayland window. Create it on the main thread; it starts its own GLib thread.
final class WaylandAccessibility: @unchecked Sendable {
    private static let accessiblePath = "/org/a11y/atspi/accessible"
    private static let rootPath = "/org/a11y/atspi/accessible/root"
    private static let nullPath = "/org/a11y/atspi/null"
    private static let registryName = "org.a11y.atspi.Registry"

    private let snapshot = Mutex(AtSpiSnapshot())
    /// Set and read on the main thread only.
    var onPress: (@MainActor (Int) -> Void)?
    /// The GLib context the bridge thread runs. Created here so `publish` can hand work to that thread.
    private let loopContext = g_main_context_new()
    /// The connection and the objects registered on it. Touched only on the bridge thread.
    private var bus: OpaquePointer?
    private var uniqueName = ""
    private var registrations: [String: Registration] = [:]

    /// The interfaces registered on one object path, and the registration ids GDBus returned for them.
    private struct Registration {
        let interfaces: [String]
        let ids: [UInt32]
    }

    init(applicationName: String) {
        snapshot.withLock { $0.applicationName = applicationName }
        // The thread keeps the bridge alive for the life of the window.
        let bridge = self
        let thread = Thread { WaylandAccessibility.runBridge(bridge) }
        thread.name = "adiga-atspi"
        thread.start()
    }

    /// Replaces the published tree with `root`. Nil clears it. Called on the main thread.
    func publish(_ root: AccessibilityNode?) {
        var next = AtSpiSnapshot()
        next.applicationName = snapshot.withLock { $0.applicationName }
        if let root {
            next.topID = root.id
            Self.flatten(root, parent: nil, into: &next.nodes)
        }
        snapshot.withLock { $0 = next }
        // The objects are registered on the bridge thread, which runs this context.
        g_main_context_invoke(loopContext, Self.synchronizeCallback, Unmanaged.passUnretained(self).toOpaque())
    }

    private static func flatten(_ node: AccessibilityNode, parent: Int?, into nodes: inout [Int: AtSpiNode]) {
        nodes[node.id] = AtSpiNode(
            id: node.id,
            role: AtSpiRoles.role(for: node.role),
            name: node.label,
            description: node.hint,
            value: node.value,
            x: Int32(node.frame.left.rounded()),
            y: Int32(node.frame.top.rounded()),
            width: Int32((node.frame.right - node.frame.left).rounded()),
            height: Int32((node.frame.bottom - node.frame.top).rounded()),
            children: node.children.map(\.id),
            parent: parent,
            pressable: node.isPressable,
            isOn: node.isOn)
        for child in node.children {
            flatten(child, parent: node.id, into: &nodes)
        }
    }

    // MARK: - GLib thread

    /// Connects to the accessibility bus, registers the objects and the application with the registry. Runs on the
    /// bridge's own thread, which owns the GDBus connection and its main loop.
    private static func runBridge(_ bridge: WaylandAccessibility) {
        // A context of its own. The default context also runs GTK's sources (libdecor's GTK plugin is loaded in the
        // process), and GTK must not run on this thread.
        let loopContext = bridge.loopContext
        g_main_context_push_thread_default(loopContext)
        var error: UnsafeMutablePointer<GError>?
        guard let session = g_bus_get_sync(G_BUS_TYPE_SESSION, nil, &error) else {
            report("session bus", &error)
            return
        }
        // The accessibility bus has its own address, from org.a11y.Bus on the session bus.
        guard let reply = g_dbus_connection_call_sync(
            session, "org.a11y.Bus", "/org/a11y/bus", "org.a11y.Bus", "GetAddress", nil, nil,
            G_DBUS_CALL_FLAGS_NONE, 2000, nil, &error)
        else {
            report("accessibility address", &error)
            return
        }
        let addressValue = g_variant_get_child_value(reply, 0)
        let address = String(cString: g_variant_get_string(addressValue, nil))
        g_variant_unref(addressValue)
        g_variant_unref(reply)

        guard let connection = g_dbus_connection_new_for_address_sync(
            address, GDBusConnectionFlags(rawValue: G_DBUS_CONNECTION_FLAGS_AUTHENTICATION_CLIENT.rawValue
                | G_DBUS_CONNECTION_FLAGS_MESSAGE_BUS_CONNECTION.rawValue),
            nil, nil, &error)
        else {
            report("accessibility bus", &error)
            return
        }
        bridge.bus = connection
        bridge.uniqueName = String(cString: g_dbus_connection_get_unique_name(connection))
        // The root is registered before the application is embedded, so the registry's first calls find it.
        bridge.synchronizeObjects()

        // Embedding is sent from the loop, once it runs: the registry calls back into this application while it handles
        // the request, so the loop must be dispatching when the call goes out.
        let source = g_idle_source_new()
        g_source_set_callback(source, Self.embedCallback, Unmanaged.passUnretained(bridge).toOpaque(), nil)
        _ = g_source_attach(source, loopContext)
        g_source_unref(source)

        g_main_loop_run(g_main_loop_new(loopContext, 0))
    }

    /// Runs `embed` on the bridge thread, from the loop.
    private static let embedCallback: GSourceFunc = { data in
        guard let data else { return 0 }
        Unmanaged<WaylandAccessibility>.fromOpaque(data).takeUnretainedValue().embed()
        return 0
    }

    /// Registers this application as a child of the registry's root. The reply is not needed.
    private func embed() {
        guard let bus else { return }
        let application = Self.objectReference(uniqueName, Self.rootPath)
        var parameters: [OpaquePointer?] = [application]
        let args = g_variant_new_tuple(&parameters, gsize(parameters.count))
        g_dbus_connection_call(
            bus, Self.registryName, Self.rootPath, "org.a11y.atspi.Socket", "Embed", args, nil,
            G_DBUS_CALL_FLAGS_NONE, 2000, nil, nil, nil)
    }

    /// Writes why the bridge stopped, to standard error. The app runs on without accessibility.
    private static func report(_ step: String, _ error: inout UnsafeMutablePointer<GError>?) {
        let message = error.map { String(cString: $0.pointee.message) } ?? "unknown error"
        FileHandle.standardError.write(Data("[adiga] accessibility: \(step) failed: \(message)\n".utf8))
        g_clear_error(&error)
    }

    /// Runs `synchronizeObjects` on the bridge thread after `publish` changed the tree.
    private static let synchronizeCallback: GSourceFunc = { data in
        guard let data else { return 0 }
        Unmanaged<WaylandAccessibility>.fromOpaque(data).takeUnretainedValue().synchronizeObjects()
        return 0
    }

    /// Makes the registered objects match the snapshot: the root, and one object per node with its interfaces. An object
    /// whose interfaces changed (a node that became pressable, say) is registered again. Runs on the bridge thread.
    private func synchronizeObjects() {
        guard let bus else { return }
        let nodes = snapshot.withLock { $0.nodes }
        var wanted: [String: [String]] = [
            Self.rootPath: ["org.a11y.atspi.Accessible", "org.a11y.atspi.Component", "org.a11y.atspi.Application"],
        ]
        for node in nodes.values {
            var names = ["org.a11y.atspi.Accessible", "org.a11y.atspi.Component"]
            if node.pressable { names.append("org.a11y.atspi.Action") }
            wanted["\(Self.accessiblePath)/n\(node.id)"] = names
        }

        // Objects that are gone, or whose interfaces changed, are unregistered first.
        for (path, registration) in registrations where wanted[path] != registration.interfaces {
            for id in registration.ids {
                g_dbus_connection_unregister_object(bus, id)
            }
            registrations[path] = nil
        }
        for (path, names) in wanted where registrations[path] == nil {
            var ids: [UInt32] = []
            let context = Unmanaged.passUnretained(self).toOpaque()
            for name in names {
                guard let info = g_dbus_node_info_lookup_interface(Self.nodeInfo, name) else { continue }
                let id = g_dbus_connection_register_object(bus, path, info, Self.interfaceVTable, context, nil, nil)
                if id != 0 { ids.append(id) }
            }
            registrations[path] = Registration(interfaces: names, ids: ids)
        }
    }

    // MARK: - Interfaces

    /// The introspection XML of the four interfaces. GDBus needs it to register an object, and to answer property reads.
    private static let interfaceXML = """
    <node>
      <interface name="org.a11y.atspi.Accessible">
        <method name="GetChildAtIndex"><arg type="i" direction="in"/><arg type="(so)" direction="out"/></method>
        <method name="GetChildren"><arg type="a(so)" direction="out"/></method>
        <method name="GetIndexInParent"><arg type="i" direction="out"/></method>
        <method name="GetRole"><arg type="u" direction="out"/></method>
        <method name="GetRoleName"><arg type="s" direction="out"/></method>
        <method name="GetLocalizedRoleName"><arg type="s" direction="out"/></method>
        <method name="GetState"><arg type="au" direction="out"/></method>
        <method name="GetAttributes"><arg type="a{ss}" direction="out"/></method>
        <method name="GetRelationSet"><arg type="a(ua(so))" direction="out"/></method>
        <method name="GetApplication"><arg type="(so)" direction="out"/></method>
        <method name="GetInterfaces"><arg type="as" direction="out"/></method>
        <property name="Name" type="s" access="read"/>
        <property name="Description" type="s" access="read"/>
        <property name="Parent" type="(so)" access="read"/>
        <property name="ChildCount" type="i" access="read"/>
        <property name="Locale" type="s" access="read"/>
        <property name="AccessibleId" type="s" access="read"/>
        <property name="HelpText" type="s" access="read"/>
      </interface>
      <interface name="org.a11y.atspi.Component">
        <method name="GetExtents"><arg type="u" direction="in"/><arg type="(iiii)" direction="out"/></method>
        <method name="GetPosition"><arg type="u" direction="in"/><arg type="(ii)" direction="out"/></method>
        <method name="GetSize"><arg type="(ii)" direction="out"/></method>
        <method name="GrabFocus"><arg type="b" direction="out"/></method>
        <method name="Contains"><arg type="i" direction="in"/><arg type="i" direction="in"/><arg type="u" direction="in"/><arg type="b" direction="out"/></method>
        <method name="GetAccessibleAtPoint"><arg type="i" direction="in"/><arg type="i" direction="in"/><arg type="u" direction="in"/><arg type="(so)" direction="out"/></method>
        <method name="GetAlpha"><arg type="d" direction="out"/></method>
        <method name="GetLayer"><arg type="u" direction="out"/></method>
        <method name="GetMDIZOrder"><arg type="n" direction="out"/></method>
      </interface>
      <interface name="org.a11y.atspi.Action">
        <method name="DoAction"><arg type="i" direction="in"/><arg type="b" direction="out"/></method>
        <property name="NActions" type="i" access="read"/>
      </interface>
      <interface name="org.a11y.atspi.Application">
        <method name="GetLocale"><arg type="u" direction="in"/><arg type="s" direction="out"/></method>
        <property name="Id" type="i" access="read"/>
        <property name="ToolkitName" type="s" access="read"/>
        <property name="Version" type="s" access="read"/>
        <property name="AtspiVersion" type="s" access="read"/>
      </interface>
    </node>
    """

    /// Parsed once and read-only afterwards, so the static is shared safely.
    nonisolated(unsafe) private static let nodeInfo = g_dbus_node_info_new_for_xml(interfaceXML, nil)

    /// One vtable for all four interfaces: the method and property handlers switch on the interface name.
    nonisolated(unsafe) static let interfaceVTable: UnsafeMutablePointer<GDBusInterfaceVTable> = {
        let table = UnsafeMutablePointer<GDBusInterfaceVTable>.allocate(capacity: 1)
        var vtable = GDBusInterfaceVTable()
        vtable.method_call = { _, _, path, interface, method, parameters, invocation, data in
            WaylandAccessibility.handleMethod(
                path: path, interface: interface, method: method, parameters: parameters,
                invocation: invocation, data: data)
        }
        vtable.get_property = { _, _, path, interface, property, _, data in
            WaylandAccessibility.property(path: path, interface: interface, name: property, data: data)
        }
        table.initialize(to: vtable)
        return table
    }()

    // MARK: - Object lookup

    /// The node a path names: `root` is the application (nil), `n<id>` is a framework node.
    private enum Target {
        case application
        case node(AtSpiNode)
    }

    private static func target(path: UnsafePointer<CChar>?, data: gpointer?) -> (WaylandAccessibility, Target)? {
        guard let path, let data else { return nil }
        let bridge = Unmanaged<WaylandAccessibility>.fromOpaque(data).takeUnretainedValue()
        let last = String(cString: path).split(separator: "/").last.map(String.init) ?? ""
        if last == "root" { return (bridge, .application) }
        guard last.hasPrefix("n"), let id = Int(last.dropFirst()) else { return nil }
        guard let node = bridge.snapshot.withLock({ $0.nodes[id] }) else { return nil }
        return (bridge, .node(node))
    }

    private static func objectReference(_ busName: String, _ path: String) -> OpaquePointer {
        var children: [OpaquePointer?] = [
            g_variant_new_string(busName), g_variant_new_object_path(path),
        ]
        return g_variant_new_tuple(&children, gsize(children.count))
    }

    private func reference(to id: Int?) -> OpaquePointer {
        if let id {
            return Self.objectReference(uniqueName, "\(Self.accessiblePath)/n\(id)")
        }
        return Self.objectReference(uniqueName, Self.rootPath)
    }

    private func referenceForNull() -> OpaquePointer {
        Self.objectReference("", Self.nullPath)
    }

    // MARK: - Methods

    private static func handleMethod(
        path: UnsafePointer<CChar>?, interface: UnsafePointer<CChar>?, method: UnsafePointer<CChar>?,
        parameters: OpaquePointer?, invocation: OpaquePointer?,
        data: gpointer?
    ) {
        guard let invocation else { return }
        guard let found = target(path: path, data: data), let interface, let method else {
            g_dbus_method_invocation_return_dbus_error(
                invocation, "org.freedesktop.DBus.Error.UnknownObject", "no such accessible object")
            return
        }
        let (bridge, target) = found
        let interfaceName = String(cString: interface)
        let methodName = String(cString: method)
        let arguments = parameters.map { ArgumentReader($0) }

        switch (interfaceName, methodName) {
        case ("org.a11y.atspi.Accessible", "GetChildAtIndex"):
            let index = Int(arguments?.int32(0) ?? -1)
            let child = bridge.childID(of: target, at: index)
            bridge.reply(invocation, [child.map { bridge.reference(to: $0) } ?? bridge.referenceForNull()])
        case ("org.a11y.atspi.Accessible", "GetChildren"):
            let ids = bridge.childIDs(of: target)
            bridge.reply(invocation, [bridge.referenceArray(ids)])
        case ("org.a11y.atspi.Accessible", "GetIndexInParent"):
            bridge.reply(invocation, [g_variant_new_int32(bridge.indexInParent(of: target))])
        case ("org.a11y.atspi.Accessible", "GetRole"):
            bridge.reply(invocation, [g_variant_new_uint32(bridge.role(of: target))])
        case ("org.a11y.atspi.Accessible", "GetRoleName"), ("org.a11y.atspi.Accessible", "GetLocalizedRoleName"):
            bridge.reply(invocation, [g_variant_new_string(AtSpiRoles.name(for: bridge.role(of: target)))])
        case ("org.a11y.atspi.Accessible", "GetState"):
            bridge.reply(invocation, [bridge.stateArray(of: target)])
        case ("org.a11y.atspi.Accessible", "GetAttributes"):
            bridge.reply(invocation, [emptyArray("{ss}")])
        case ("org.a11y.atspi.Accessible", "GetRelationSet"):
            bridge.reply(invocation, [emptyArray("(ua(so))")])
        case ("org.a11y.atspi.Accessible", "GetApplication"):
            bridge.reply(invocation, [bridge.reference(to: nil)])
        case ("org.a11y.atspi.Accessible", "GetInterfaces"):
            bridge.reply(invocation, [stringArray(interfaces(of: target))])
        case ("org.a11y.atspi.Component", "GetExtents"):
            let frame = bridge.frame(of: target)
            bridge.reply(invocation, [tuple([int32(frame.x), int32(frame.y), int32(frame.width), int32(frame.height)])])
        case ("org.a11y.atspi.Component", "GetPosition"):
            let frame = bridge.frame(of: target)
            bridge.reply(invocation, [int32(frame.x), int32(frame.y)])
        case ("org.a11y.atspi.Component", "GetSize"):
            let frame = bridge.frame(of: target)
            bridge.reply(invocation, [int32(frame.width), int32(frame.height)])
        case ("org.a11y.atspi.Component", "GrabFocus"):
            bridge.reply(invocation, [g_variant_new_boolean(0)])
        case ("org.a11y.atspi.Component", "Contains"):
            let inside = bridge.contains(target, x: arguments?.int32(0) ?? -1, y: arguments?.int32(1) ?? -1)
            bridge.reply(invocation, [g_variant_new_boolean(inside ? 1 : 0)])
        case ("org.a11y.atspi.Component", "GetAccessibleAtPoint"):
            let inside = bridge.contains(target, x: arguments?.int32(0) ?? -1, y: arguments?.int32(1) ?? -1)
            bridge.reply(invocation, [inside ? bridge.reference(to: bridge.nodeID(target)) : bridge.referenceForNull()])
        case ("org.a11y.atspi.Component", "GetAlpha"):
            bridge.reply(invocation, [g_variant_new_double(1)])
        case ("org.a11y.atspi.Component", "GetLayer"):
            bridge.reply(invocation, [g_variant_new_uint32(3)])
        case ("org.a11y.atspi.Component", "GetMDIZOrder"):
            bridge.reply(invocation, [g_variant_new_int16(0)])
        case ("org.a11y.atspi.Action", "DoAction"):
            let index = arguments?.int32(0) ?? -1
            var accepted = false
            if case .node(let node) = target, node.pressable, index == 0 {
                accepted = true
                let id = node.id
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        bridge.onPress?(id)
                    }
                }
            }
            bridge.reply(invocation, [g_variant_new_boolean(accepted ? 1 : 0)])
        case ("org.a11y.atspi.Application", "GetLocale"):
            bridge.reply(invocation, [g_variant_new_string("en_US")])
        default:
            g_dbus_method_invocation_return_dbus_error(
                invocation, "org.freedesktop.DBus.Error.UnknownMethod", "\(interfaceName).\(methodName) is not supported")
        }
    }

    private func reply(_ invocation: OpaquePointer, _ values: [OpaquePointer?]) {
        var children = values
        g_dbus_method_invocation_return_value(invocation, g_variant_new_tuple(&children, gsize(children.count)))
    }

    // MARK: - Properties

    private static func property(
        path: UnsafePointer<CChar>?, interface: UnsafePointer<CChar>?, name: UnsafePointer<CChar>?, data: gpointer?
    ) -> OpaquePointer? {
        guard let found = target(path: path, data: data), let interface, let name else { return nil }
        let (bridge, target) = found
        switch (String(cString: interface), String(cString: name)) {
        case ("org.a11y.atspi.Accessible", "Name"):
            return g_variant_new_string(bridge.name(of: target))
        case ("org.a11y.atspi.Accessible", "Description"):
            return g_variant_new_string(bridge.description(of: target))
        case ("org.a11y.atspi.Accessible", "Parent"):
            // The application's parent is the null reference. A top-level node's parent is the application.
            if case .application = target { return bridge.referenceForNull() }
            return bridge.reference(to: bridge.parentID(of: target))
        case ("org.a11y.atspi.Accessible", "ChildCount"):
            return g_variant_new_int32(Int32(bridge.childIDs(of: target).count))
        case ("org.a11y.atspi.Accessible", "Locale"):
            return g_variant_new_string("en_US")
        case ("org.a11y.atspi.Accessible", "AccessibleId"), ("org.a11y.atspi.Accessible", "HelpText"):
            return g_variant_new_string("")
        case ("org.a11y.atspi.Action", "NActions"):
            return g_variant_new_int32(bridge.isPressable(target) ? 1 : 0)
        case ("org.a11y.atspi.Application", "Id"):
            return g_variant_new_int32(-1)
        case ("org.a11y.atspi.Application", "ToolkitName"):
            return g_variant_new_string("adiga")
        case ("org.a11y.atspi.Application", "Version"), ("org.a11y.atspi.Application", "AtspiVersion"):
            return g_variant_new_string("2.0")
        default:
            return nil
        }
    }

    private static func interfaces(of target: Target) -> [String] {
        var names = ["org.a11y.atspi.Accessible", "org.a11y.atspi.Component"]
        switch target {
        case .application:
            names.append("org.a11y.atspi.Application")
        case .node(let node):
            if node.pressable { names.append("org.a11y.atspi.Action") }
        }
        return names
    }

    // MARK: - Node data

    private func node(_ target: Target) -> AtSpiNode? {
        if case .node(let node) = target { return node }
        return nil
    }

    private func nodeID(_ target: Target) -> Int? {
        node(target)?.id
    }

    private func childID(of target: Target, at index: Int) -> Int? {
        let ids = childIDs(of: target)
        return ids.indices.contains(index) ? ids[index] : nil
    }

    private func childIDs(of target: Target) -> [Int] {
        switch target {
        case .application:
            return snapshot.withLock { $0.topID.map { [$0] } ?? [] }
        case .node(let node):
            return node.children
        }
    }

    private func indexInParent(of target: Target) -> Int32 {
        switch target {
        case .application:
            return -1
        case .node(let node):
            guard let parent = node.parent, let siblings = snapshot.withLock({ $0.nodes[parent]?.children }) else {
                return 0
            }
            return Int32(siblings.firstIndex(of: node.id) ?? 0)
        }
    }

    private func parentID(of target: Target) -> Int? {
        node(target)?.parent
    }

    private func role(of target: Target) -> UInt32 {
        switch target {
        case .application: AtSpiRoles.application
        case .node(let node): node.role
        }
    }

    private func name(of target: Target) -> String {
        switch target {
        case .application: snapshot.withLock { $0.applicationName }
        case .node(let node): node.name ?? ""
        }
    }

    private func description(of target: Target) -> String {
        node(target)?.description ?? ""
    }

    private func isPressable(_ target: Target) -> Bool {
        node(target)?.pressable ?? false
    }

    private func frame(of target: Target) -> (x: Int32, y: Int32, width: Int32, height: Int32) {
        guard let node = node(target) else { return (0, 0, 0, 0) }
        return (node.x, node.y, node.width, node.height)
    }

    private func contains(_ target: Target, x: Int32, y: Int32) -> Bool {
        let frame = frame(of: target)
        return x >= frame.x && y >= frame.y && x < frame.x + frame.width && y < frame.y + frame.height
    }

    private func stateArray(of target: Target) -> OpaquePointer {
        var states: [Int] = [AtSpiStates.enabled, AtSpiStates.sensitive, AtSpiStates.showing, AtSpiStates.visible]
        if let node = node(target) {
            if node.pressable { states.append(AtSpiStates.focusable) }
            if let isOn = node.isOn {
                states.append(AtSpiStates.checkable)
                if isOn { states.append(AtSpiStates.checked) }
            }
        }
        var words: [UInt32] = [0, 0]
        for state in states {
            words[state / 32] |= UInt32(1) << UInt32(state % 32)
        }
        let elementType = g_variant_type_new("u")
        defer { g_variant_type_free(elementType) }
        return words.withUnsafeBufferPointer { buffer in
            g_variant_new_fixed_array(elementType, buffer.baseAddress, 2, gsize(MemoryLayout<UInt32>.size))
        }
    }

    private func referenceArray(_ ids: [Int]) -> OpaquePointer {
        let items = ids.map { reference(to: $0) }
        return Self.array("(so)", items)
    }

    private static func array(_ type: String, _ items: [OpaquePointer?]) -> OpaquePointer {
        var children = items
        let elementType = g_variant_type_new(type)
        defer { g_variant_type_free(elementType) }
        return g_variant_new_array(elementType, &children, gsize(children.count))
    }
}

// MARK: - GVariant helpers

/// Reads the arguments of a method call by position.
private struct ArgumentReader {
    let parameters: OpaquePointer

    init(_ parameters: OpaquePointer) {
        self.parameters = parameters
    }

    func int32(_ index: Int) -> Int32? {
        let child = g_variant_get_child_value(parameters, gsize(index))
        defer { g_variant_unref(child) }
        return g_variant_get_int32(child)
    }
}

private func int32(_ value: Int32) -> OpaquePointer {
    g_variant_new_int32(value)
}

private func tuple(_ items: [OpaquePointer?]) -> OpaquePointer {
    var children = items
    return g_variant_new_tuple(&children, gsize(children.count))
}

private func emptyArray(_ type: String) -> OpaquePointer {
    let elementType = g_variant_type_new(type)
    defer { g_variant_type_free(elementType) }
    return g_variant_new_array(elementType, nil, 0)
}

private func stringArray(_ values: [String]) -> OpaquePointer {
    let items = values.map { g_variant_new_string($0) as OpaquePointer? }
    var children = items
    let elementType = g_variant_type_new("s")
    defer { g_variant_type_free(elementType) }
    return g_variant_new_array(elementType, &children, gsize(children.count))
}

#endif

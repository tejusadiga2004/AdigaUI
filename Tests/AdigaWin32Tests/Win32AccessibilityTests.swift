#if os(Windows)
import AdigaFoundation
import AdigaPlatform
import Testing

@testable import AdigaWin32

@Suite("Windows accessibility tree (E18 on Windows)")
struct Win32AccessibilityTests {
    private func node(
        _ id: Int, _ role: AccessibilityNode.Role, _ label: String?, pressable: Bool = false,
        children: [AccessibilityNode] = []
    ) -> AccessibilityNode {
        AccessibilityNode(
            id: id, role: role, label: label, frame: Rect(left: 0, top: 0, right: 10, bottom: 10),
            children: children, isPressable: pressable)
    }

    @Test func theRootIsIndexZeroAndChildrenFollowDepthFirst() {
        let tree = node(
            1, .group, nil,
            children: [
                node(2, .staticText, "Title"),
                node(3, .group, nil, children: [node(4, .button, "Go", pressable: true)]),
            ])
        let records = Win32Accessibility.flatten(tree)
        #expect(records.map(\.id) == [1, 2, 3, 4])
        #expect(records[0].children == [1, 2])
        #expect(records[1].children == [])
        #expect(records[2].children == [3])
    }

    @Test func rolesMapToTheProviderNumbers() {
        #expect(Win32Accessibility.roleNumber(.group) == 0)
        #expect(Win32Accessibility.roleNumber(.staticText) == 1)
        #expect(Win32Accessibility.roleNumber(.button) == 2)
    }

    @Test func packingNamesEachNodesSlicesOfTheBuffers() {
        let tree = node(1, .group, nil, children: [node(2, .button, "Go", pressable: true)])
        let buffers = Win32Accessibility.pack(Win32Accessibility.flatten(tree))
        #expect(buffers.nodes.count == 2)
        #expect(buffers.children == [1])
        let button = buffers.nodes[1]
        #expect(button.pressable == 1)
        let start = Int(button.name_offset)
        let end = start + Int(button.name_length)
        #expect(String(decoding: buffers.text[start..<end], as: UTF16.self) == "Go")
    }

    @Test func labelsWithNonAsciiCharactersSurvivePacking() {
        let label = "Déjà vu ✓"
        let buffers = Win32Accessibility.pack(Win32Accessibility.flatten(node(1, .staticText, label)))
        let root = buffers.nodes[0]
        let start = Int(root.name_offset)
        let end = start + Int(root.name_length)
        #expect(String(decoding: buffers.text[start..<end], as: UTF16.self) == label)
        #expect(root.name_length == Int32(label.utf16.count))
    }

    @Test func aMissingLabelIsAnEmptySlice() {
        let buffers = Win32Accessibility.pack(Win32Accessibility.flatten(node(1, .group, nil)))
        #expect(buffers.nodes[0].name_length == 0)
        #expect(buffers.text.isEmpty)
    }
}
#endif

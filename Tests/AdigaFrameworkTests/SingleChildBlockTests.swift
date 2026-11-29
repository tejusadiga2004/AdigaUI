import AdigaFoundation
import Testing

@testable import AdigaFramework

@Suite("Block form of the single-child widgets")
@MainActor
struct SingleChildBlockTests {
    @Test func oneWidgetInTheBlockIsTheChild() {
        let padding = Padding(padding: .all(8)) {
            Text("Hello")
        }
        #expect(padding.child is Text)
    }

    @Test func severalWidgetsInTheBlockBecomeAColumn() {
        let center = Center {
            Text("One")
            Text("Two")
        }
        let column = center.child as? Column
        #expect(column?.children.count == 2)
    }

    @Test func anEmptyBlockGivesNoChild() {
        let center = Center {}
        #expect(center.child == nil)
    }

    @Test func ifAndForInTheBlockAreIncluded() {
        let showHint = true
        let rows = ["a", "b", "c"]
        let sized = SizedBox(width: 100) {
            if showHint { Text("hint") }
            for row in rows { Text(row) }
        }
        let column = sized.child as? Column
        #expect(column?.children.count == 4)
    }

    @Test func theChildFormStillWorks() {
        let padding = Padding(padding: .all(8), child: Text("Hello"))
        #expect(padding.child is Text)
    }

    @Test func requiredChildGetsAnEmptyBoxForAnEmptyBlock() {
        let expanded = Expanded {}
        #expect(expanded.child is SizedBox)
    }

    @Test func builderFormMatchesTheChildForm() {
        let fromBlock = GestureDetector(onTap: {}) {
            Text("Tap")
        }
        let fromChild = GestureDetector(onTap: {}, child: Text("Tap"))
        #expect(fromBlock.child is Text)
        #expect(fromChild.child is Text)
    }
}

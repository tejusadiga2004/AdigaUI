import AdigaFoundation
import AdigaGraphics
@testable import AdigaFramework
import Testing

@MainActor
@Suite struct TextLineLimitWidgetTests {
    @Test func lineLimitAndAlignmentAreSetOnTheText() {
        let text = Text("Hello").lineLimit(1).multilineTextAlignment(.center)
        #expect(text.maxLines == 1)
        #expect(text.alignment == .center)
    }

    @Test func aNilLineLimitRemovesTheLimit() {
        let text = Text("Hello", maxLines: 2).lineLimit(nil)
        #expect(text.maxLines == nil)
    }

    @Test func theDefaultsAreNoLimitAndStartAlignment() {
        let text = Text("Hello")
        #expect(text.maxLines == nil)
        #expect(text.alignment == .start)
    }
}

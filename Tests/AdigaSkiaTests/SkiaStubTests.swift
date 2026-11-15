import Testing

@testable import AdigaSkia

@Suite struct SkiaStubTests {
    @Test func milestoneIsM1() {
        #expect(AdigaSkia.milestone == "M1")
    }
}

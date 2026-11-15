import Testing

@testable import AdigaFramework

@Suite struct FrameworkStubTests {
    @Test func milestoneIsM1() {
        #expect(AdigaFramework.milestone == "M1")
    }
}

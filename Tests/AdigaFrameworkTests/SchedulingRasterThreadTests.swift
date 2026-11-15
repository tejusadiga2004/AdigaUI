import Synchronization
import Testing

@testable import AdigaFramework

/// Records values from raster jobs. A class so jobs can share it across threads.
final class SchedulingRecorder: Sendable {
    private struct State {
        var values: [Int] = []
        var active = 0
        var maxActive = 0
        var threads: [Bool] = []
    }

    private let state = Mutex<State>(State())

    init() {}

    var values: [Int] { state.withLock { $0.values } }
    var maxActive: Int { state.withLock { $0.maxActive } }
    var offMainCount: Int { state.withLock { $0.threads.filter { !$0 }.count } }

    func enter(_ value: Int, isMain: Bool) {
        state.withLock { s in
            s.active += 1
            s.maxActive = max(s.maxActive, s.active)
            s.values.append(value)
            s.threads.append(isMain)
        }
    }

    func leave() {
        state.withLock { $0.active -= 1 }
    }
}

#if canImport(Darwin)
import Darwin
private func currentThreadIsMain() -> Bool { pthread_main_np() != 0 }
#else
private func currentThreadIsMain() -> Bool { false }
#endif

@Suite struct SchedulingRasterThreadTests {
    @Test func manualExecutorRunsJobsInSubmissionOrder() {
        let executor = ManualRasterExecutor()
        let raster = RasterThread(executor: executor)
        let recorder = SchedulingRecorder()

        let tasks = (1...3).map { i in
            raster.submit {
                recorder.enter(i, isMain: false)
                recorder.leave()
                return i * 10
            }
        }

        #expect(raster.pendingCount == 3)
        #expect(tasks.allSatisfy { !$0.isComplete })
        #expect(tasks.allSatisfy { $0.result == nil })

        executor.runPending()

        #expect(recorder.values == [1, 2, 3])
        #expect(tasks.map { $0.result } == [10, 20, 30])
        #expect(tasks.allSatisfy { $0.isComplete })
        #expect(raster.pendingCount == 0)
    }

    @Test func jobsSubmittedFromInsideAJobRunAfterIt() {
        let executor = ManualRasterExecutor()
        let raster = RasterThread(executor: executor)
        let recorder = SchedulingRecorder()

        raster.submit {
            recorder.enter(1, isMain: false)
            recorder.leave()
            raster.submit {
                recorder.enter(2, isMain: false)
                recorder.leave()
            }
            return 0
        }

        executor.runPending()
        #expect(recorder.values == [1, 2])
    }

    @Test func threadExecutorRunsJobsSeriallyOffTheCallingThread() async throws {
        let raster = RasterThread(executor: ThreadRasterExecutor())
        let recorder = SchedulingRecorder()
        let count = 200

        let tasks = (0..<count).map { i in
            raster.submit {
                recorder.enter(i, isMain: currentThreadIsMain())
                recorder.leave()
                return i
            }
        }

        // Poll for completion, as a UI thread would.
        var polls = 0
        while !tasks.allSatisfy({ $0.isComplete }) {
            polls += 1
            #expect(polls < 10_000, "raster jobs did not complete in time")
            if polls >= 10_000 { break }
            try await Task.sleep(for: .milliseconds(1))
        }

        #expect(recorder.values == Array(0..<count))
        #expect(recorder.maxActive == 1)
        #expect(tasks.last?.result == count - 1)
        #expect(recorder.offMainCount == count)
    }
}

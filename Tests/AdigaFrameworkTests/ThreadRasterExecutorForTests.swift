// Test-only thread executor. The core framework has no OS threading: embedders implement RasterExecutor.
// Moved out of AdigaFramework so that core code never calls pthread APIs (review LR-011).

import AdigaFramework

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WinSDK)
import WinSDK
#endif

#if canImport(Darwin) || canImport(Glibc) || canImport(WinSDK)
/// Boxes a job so it can cross the thread boundary.
private final class RasterJobBox: Sendable {
    let job: @Sendable () -> Void

    init(job: @escaping @Sendable () -> Void) {
        self.job = job
    }
}

/// Runs each drain on a detached OS thread (pthread on Apple and Linux, CreateThread on Windows), so raster work
/// stays off the UI thread. `RasterThread` guarantees one drain at a time, so the jobs still run serially.
///
/// Not yet: thread reuse (a new thread starts for each drain).
public struct ThreadRasterExecutor: RasterExecutor {
    /// Creates a thread-backed executor.
    public init() {}

    /// Starts a detached thread that runs `job`.
    public func execute(_ job: @escaping @Sendable () -> Void) {
        let box = Unmanaged.passRetained(RasterJobBox(job: job)).toOpaque()
        #if canImport(WinSDK)
        let handle = CreateThread(
            nil, 0,
            { arg in
                rasterThreadEntry(arg!)
                return 0
            },
            box, 0, nil)
        guard let handle else {
            Unmanaged<RasterJobBox>.fromOpaque(box).release()
            // Without a thread the queue cannot drain, so the failure is fatal.
            fatalError("ThreadRasterExecutor: CreateThread failed with \(GetLastError())")
        }
        // The thread runs to completion on its own; closing the handle only drops our reference to it.
        CloseHandle(handle)
        #else
        #if canImport(Glibc)
        var thread: pthread_t = 0
        let started = pthread_create(
            &thread, nil,
            { arg in
                rasterThreadEntry(arg!)
                return nil
            }, box)
        #else
        var thread: pthread_t? = nil
        let started = pthread_create(
            &thread, nil,
            { arg in
                rasterThreadEntry(arg)
                return nil
            }, box)
        #endif
        if started != 0 {
            Unmanaged<RasterJobBox>.fromOpaque(box).release()
            // Without a thread the queue cannot drain, so the failure is fatal.
            fatalError("ThreadRasterExecutor: pthread_create failed with \(started)")
        }
        #if canImport(Glibc)
        pthread_detach(thread)
        #else
        pthread_detach(thread!)  // pthread_create succeeded, so the handle was written
        #endif
        #endif
    }
}

private func rasterThreadEntry(_ arg: UnsafeMutableRawPointer) {
    let box = Unmanaged<RasterJobBox>.fromOpaque(arg).takeRetainedValue()
    box.job()
}
#endif

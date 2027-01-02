import Foundation

// Where choices change that a running calculation also reports to.
#if canImport(SwiftUI)
typealias ScreenActor = MainActor
#else
/// The screens of the Windows app run in another language, whose main thread does not serve Swift's main actor. This one has a queue of its own, so that a long calculation never keeps it waiting.
@globalActor
actor ScreenActor {
    static let shared = ScreenActor()
    private nonisolated let executor = QueueExecutor()
    nonisolated var unownedExecutor: UnownedSerialExecutor { executor.asUnownedSerialExecutor() }
}

private final class QueueExecutor: SerialExecutor {
    private let queue = DispatchQueue(label: "ScreenActor", qos: .userInteractive)

    func enqueue(_ job: consuming ExecutorJob) {
        let job = UnownedJob(job)
        queue.async { job.runSynchronously(on: self.asUnownedSerialExecutor()) }
    }
}
#endif

import Foundation

/// Lets at most `limit` pieces of async work run at once; the rest wait in order of arrival.
public actor ConcurrencyLimiter {
    private let limit: Int
    private var running = 0
    private var waiting: [(id: UUID, resume: CheckedContinuation<Bool, Never>)] = []

    public init(limit: Int) { self.limit = max(limit, 1) }

    /// Runs `work` when a slot is free. Returns nil, without running it, when the calling task
    /// is cancelled first.
    public func run<T: Sendable>(_ work: @Sendable () async -> T) async -> T? {
        guard await acquire() else { return nil }
        defer { release() }
        return await work()
    }

    private func acquire() async -> Bool {
        if Task.isCancelled { return false }
        if running < limit {
            running += 1
            return true
        }
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { resume in
                // Cancelled already: the handler may have run before there was anything to remove.
                if Task.isCancelled { resume.resume(returning: false) } else { waiting.append((id, resume)) }
            }
        } onCancel: {
            Task { await self.abandon(id) }
        }
    }

    private func abandon(_ id: UUID) {
        guard let i = waiting.firstIndex(where: { $0.id == id }) else { return }
        waiting.remove(at: i).resume.resume(returning: false)
    }

    /// Hands the slot to the next in line, or frees it.
    private func release() {
        if waiting.isEmpty { running -= 1 } else { waiting.removeFirst().resume.resume(returning: true) }
    }
}

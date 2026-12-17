//
//  TaskDeadline.swift
//  ippi Centrex Softphone
//

import Foundation

/// Waits for a task's result for a limited time, the task itself running on.
/// A task group cannot do it: it waits for all its children, and awaiting another task's
/// value does not stop on cancellation, so the deadline would never cut the wait short.
@MainActor
enum TaskDeadline {
    /// The task's value, or nil if it is not done after `seconds`
    static func value<T: Sendable>(of task: Task<T, Never>, within seconds: Double) async -> T? {
        await withCheckedContinuation { (continuation: CheckedContinuation<T?, Never>) in
            var resumed = false
            Task { @MainActor in
                let value = await task.value
                guard !resumed else { return }
                resumed = true
                continuation.resume(returning: value)
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(seconds))
                guard !resumed else { return }
                resumed = true
                continuation.resume(returning: nil)
            }
        }
    }
}

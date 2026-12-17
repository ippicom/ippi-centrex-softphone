//
//  TaskDeadlineTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct TaskDeadlineTests {
    @Test func returnsTheValueOfAQuickTask() async {
        let task = Task { 42 }
        #expect(await TaskDeadline.value(of: task, within: 2) == 42)
    }

    @Test func stopsWaitingAtTheDeadline() async {
        let slow = Task { () -> Int in
            try? await Task.sleep(for: .seconds(30))
            return 1
        }
        let start = Date()
        #expect(await TaskDeadline.value(of: slow, within: 0.3) == nil)
        // Far below the slow task's 30 s (parallel test clones can delay the main actor)
        #expect(Date().timeIntervalSince(start) < 15)
        slow.cancel()
    }
}

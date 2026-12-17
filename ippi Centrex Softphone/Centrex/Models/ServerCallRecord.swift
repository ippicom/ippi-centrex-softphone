//
//  ServerCallRecord.swift
//  ippi Centrex Softphone
//

import Foundation

/// A call from the centrex history (show-user-cdrs): every call of the extension,
/// whatever the device (this iPhone, the webphone, a desk phone)
struct ServerCallRecord: Identifiable, Equatable {
    enum Direction: Equatable {
        case incoming
        case outgoing
    }

    let id: String
    let date: Date
    /// Seconds
    let duration: Int
    let direction: Direction
    /// The other party as the API gives it: extension ("101"), number, or "anonymous"
    let remoteNumber: String
    /// Call between two extensions of the same centrex
    let isInternal: Bool

    /// Incoming and never answered: the API records such calls with a duration of 0
    var isMissed: Bool {
        direction == .incoming && duration == 0
    }

    /// Hidden caller id
    var isAnonymous: Bool {
        remoteNumber.isEmpty || remoteNumber.lowercased() == "anonymous"
    }

    var canCallBack: Bool {
        !isAnonymous
    }

    var formattedDuration: String {
        String(format: "%02d:%02d", duration / 60, duration % 60)
    }
}

extension Array where Element == ServerCallRecord {
    /// Same filter as the iPhone history (Récents › iPhone)
    func filtered(by filter: CallHistoryViewModel.HistoryFilter) -> [ServerCallRecord] {
        switch filter {
        case .all: self
        case .missed: self.filter(\.isMissed)
        case .incoming: self.filter { $0.direction == .incoming }
        case .outgoing: self.filter { $0.direction == .outgoing }
        }
    }
}

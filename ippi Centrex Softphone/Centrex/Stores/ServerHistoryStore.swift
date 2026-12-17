//
//  ServerHistoryStore.swift
//  ippi Centrex Softphone
//

import Foundation

/// Récents › Tous les appels: the centrex call history, in memory only
@Observable
final class ServerHistoryStore {
    private(set) var records: [ServerCallRecord] = []
    private(set) var isLoading = false
    private(set) var lastError: CentrexAPIError?
    /// At least one successful load since login
    private(set) var hasLoaded = false

    @ObservationIgnored private let service: any ServerHistoryServicing
    /// Only the latest refresh applies its answer; logout invalidates refreshes in flight
    @ObservationIgnored private var latestRequest = 0

    init(service: any ServerHistoryServicing) {
        self.service = service
    }

    func refresh() async {
        latestRequest += 1
        let request = latestRequest
        isLoading = true
        let result: Result<[ServerCallRecord], Error>
        do {
            result = .success(try await service.fetchRecords())
        } catch {
            result = .failure(error)
        }
        guard request == latestRequest else { return }
        isLoading = false
        switch result {
        case .success(let fresh):
            records = fresh
            hasLoaded = true
            lastError = nil
        case .failure(let error):
            lastError = (error as? CentrexAPIError) ?? .invalidResponse
            Log.centrex.failure("Call history refresh failed", error: error)
        }
    }

    /// Logout
    func clear() {
        latestRequest += 1
        isLoading = false
        records = []
        hasLoaded = false
        lastError = nil
    }
}

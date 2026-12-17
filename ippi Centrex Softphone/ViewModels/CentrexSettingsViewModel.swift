//
//  CentrexSettingsViewModel.swift
//  ippi Centrex Softphone
//

import Foundation

/// Centrex settings stored on the server (shared with the webphone):
/// announcement language, forwarding if no answer, voicemail e-mail
@Observable
final class CentrexSettingsViewModel {
    enum LoadState: Equatable {
        case idle, loading, loaded, failed
    }

    enum SaveOutcome: Equatable {
        case saved
        /// Refused locally, nothing sent
        case invalidInput
        /// The API refused or could not be reached; the previous value is back
        case failed
    }

    private(set) var settings: CentrexUserSettings?
    private(set) var loadState: LoadState = .idle
    /// Error of a change made in place (language picker)
    var saveErrorMessage: String?

    private let service: any UserSettingsServicing

    init(service: any UserSettingsServicing) {
        self.service = service
    }

    /// First load shows a spinner; later reloads (each visit, back to foreground) are silent
    /// and keep the values on screen, so changes made in the webphone show up
    func load() async {
        if settings == nil {
            loadState = .loading
        }
        do {
            settings = try await service.fetchSettings()
            loadState = .loaded
        } catch {
            Log.centrex.failure("Failed to load centrex settings", error: error)
            if settings == nil {
                loadState = .failed
            }
        }
    }

    func setLanguage(_ language: CentrexLanguage) async {
        guard settings?.language != language else { return }
        let outcome = await apply({ $0.language = language }) {
            try await self.service.updateLanguage(language)
        }
        if outcome == .failed {
            saveErrorMessage = String(localized: "settings.centrex.saveError")
        }
    }

    func setForwarding(_ forwarding: CentrexForwarding) async -> SaveOutcome {
        await apply({ $0.forwarding = forwarding }) {
            try await self.service.updateForwarding(forwarding)
        }
    }

    /// The number goes out as E.164 with "+"; invalid input is refused without calling the API
    func setForwardingNumber(_ input: String) async -> SaveOutcome {
        guard let number = CentrexNumberFormat.forwardingFormat(input) else { return .invalidInput }
        return await setForwarding(.number(number))
    }

    /// Empty or x@y.z (webphone rule); invalid input is refused without calling the API
    func setEmail(_ input: String) async -> SaveOutcome {
        let email = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard CentrexUserSettings.isValidEmail(email) else { return .invalidInput }
        return await apply({ $0.email = email }) {
            try await self.service.updateEmail(email)
        }
    }

    /// Optimistic update: the new value shows at once and comes back to the previous one on failure
    private func apply(
        _ change: (inout CentrexUserSettings) -> Void,
        send: () async throws -> Void
    ) async -> SaveOutcome {
        guard let previous = settings else { return .failed }
        var updated = previous
        change(&updated)
        settings = updated
        do {
            try await send()
            return .saved
        } catch {
            Log.centrex.failure("Failed to save a centrex setting", error: error)
            settings = previous
            return .failed
        }
    }
}

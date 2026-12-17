//
//  PhonebookStore.swift
//  ippi Centrex Softphone
//

import Foundation

/// Centrex phonebook: the list shown in Contacts › Entreprise, its writes,
/// the caller-name lookup and the on-disk cache
@Observable
final class PhonebookStore {
    private(set) var contacts: [PhonebookContact] = []
    private(set) var isLoading = false
    /// Last refresh failure; the previous list stays displayed
    private(set) var lastError: CentrexAPIError?

    @ObservationIgnored private let service: any PhonebookServicing
    @ObservationIgnored private let cache: PhonebookCache
    /// App group defaults read by the notification extension (missed-call names)
    @ObservationIgnored private let sharedDefaults: UserDefaults?
    @ObservationIgnored private var nameIndex: [String: String] = [:]
    /// Number of the latest refresh; an answer from an older one (or from before logout) is dropped
    @ObservationIgnored private var latestRequest = 0

    init(service: any PhonebookServicing, cache: PhonebookCache, sharedDefaults: UserDefaults? = nil) {
        self.service = service
        self.cache = cache
        self.sharedDefaults = sharedDefaults
        apply(cache.load())
    }

    /// "Ma fiche"
    var me: PhonebookContact? {
        contacts.first { $0.isMe }
    }

    /// Everyone but "Ma fiche", sorted and grouped by first letter
    var groupedContacts: [(letter: String, contacts: [PhonebookContact])] {
        let others = contacts.filter { !$0.isMe }.sorted { Self.byName($0, $1) }
        let groups = Dictionary(grouping: others) { contact -> String in
            let first = contact.displayName.first.map { String($0).uppercased() } ?? "#"
            return first.rangeOfCharacter(from: .letters) != nil ? first : "#"
        }
        return groups.keys.sorted().map { (letter: $0, contacts: groups[$0] ?? []) }
    }

    func search(_ query: String) -> [PhonebookContact] {
        contacts.filter { $0.matches(query) }.sorted { Self.byName($0, $1) }
    }

    /// Name of the phonebook contact owning a number ("+33612345678", "0612345678", "101"…)
    func name(forNumber number: String) -> String? {
        nameIndex[CentrexNumberFormat.matchKey(for: number)]
    }

    /// Reload from the API. On failure the current list is kept and `lastError` is set.
    /// Only the latest refresh applies its answer: a slower older one, or one started
    /// before logout, never overwrites newer data or brings the previous user's contacts back.
    func refresh() async {
        latestRequest += 1
        let request = latestRequest
        isLoading = true
        let result: Result<[PhonebookContact], Error>
        do {
            result = .success(try await service.fetchContacts())
        } catch {
            result = .failure(error)
        }
        guard request == latestRequest else { return }
        isLoading = false
        switch result {
        case .success(let fresh):
            apply(fresh)
            lastError = nil
            do {
                try cache.save(fresh)
            } catch {
                Log.centrex.failure("Failed to cache the phonebook", error: error)
            }
        case .failure(let error):
            lastError = (error as? CentrexAPIError) ?? .invalidResponse
            Log.centrex.failure("Phonebook refresh failed", error: error)
        }
    }

    /// Add (new draft) or update, then reload the whole list like the webphone
    func save(_ draft: PhonebookContactDraft) async throws {
        let defaultLabel = String(localized: "phonebook.number.defaultLabel")
        if let request = draft.updateRequest(defaultLabel: defaultLabel) {
            try await service.updateContact(request)
        } else {
            try await service.addContact(draft.addRequest(defaultLabel: defaultLabel))
        }
        await refresh()
    }

    func delete(_ contact: PhonebookContact) async throws {
        guard let phonebookId = contact.phonebookId else { return }
        try await service.deleteContact(phonebookId: phonebookId)
        await refresh()
    }

    /// Logout: forget everything, in memory and on disk
    func clear() {
        latestRequest += 1
        isLoading = false
        apply([])
        lastError = nil
        cache.delete()
    }

    private func apply(_ newContacts: [PhonebookContact]) {
        contacts = newContacts
        var index: [String: String] = [:]
        for contact in newContacts where !contact.isMe {
            for number in contact.numbers {
                index[CentrexNumberFormat.matchKey(for: number.number)] = contact.displayName
            }
        }
        nameIndex = index
        if newContacts.isEmpty {
            sharedDefaults?.removeObject(forKey: CallerNameShare.defaultsKey)
        } else {
            sharedDefaults?.set(CallerNameShare.names(of: newContacts), forKey: CallerNameShare.defaultsKey)
        }
    }

    private static func byName(_ lhs: PhonebookContact, _ rhs: PhonebookContact) -> Bool {
        lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
    }
}

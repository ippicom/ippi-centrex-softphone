//
//  PhonebookCache.swift
//  ippi Centrex Softphone
//

import Foundation

/// On-disk copy of the phonebook: caller names resolve when a push wakes the app (iPhone locked,
/// network not up yet) and the list shows offline. Readable after the first unlock; deleted at logout.
struct PhonebookCache {
    let fileURL: URL

    static var defaultURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support
            .appendingPathComponent("Centrex", isDirectory: true)
            .appendingPathComponent("phonebook.json")
    }

    func load() -> [PhonebookContact] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? JSONDecoder().decode([PhonebookContact].self, from: data)) ?? []
    }

    func save(_ contacts: [PhonebookContact]) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(contacts)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}

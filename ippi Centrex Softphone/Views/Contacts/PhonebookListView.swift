//
//  PhonebookListView.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// Contacts › Entreprise: "Ma fiche" first, then the centrex phonebook by letter
struct PhonebookListView: View {
    let store: PhonebookStore

    var body: some View {
        Group {
            if store.contacts.isEmpty {
                if store.lastError != nil {
                    List {
                        Section {
                            RetryRow(title: "phonebook.error.title", isLoading: store.isLoading) {
                                await store.refresh()
                            }
                        }
                    }
                } else if store.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ContentUnavailableView(
                        String(localized: "contacts.empty.title"),
                        systemImage: "person.crop.circle"
                    )
                }
            } else {
                List {
                    if store.lastError != nil {
                        Section {
                            RetryRow(title: "phonebook.error.title", isLoading: store.isLoading) {
                                await store.refresh()
                            }
                        }
                    }
                    if let me = store.me {
                        Section("phonebook.me") {
                            NavigationLink {
                                PhonebookContactDetailView(store: store, contactID: me.id)
                            } label: {
                                PhonebookContactRow(contact: me)
                            }
                        }
                    }
                    ForEach(store.groupedContacts, id: \.letter) { group in
                        Section(group.letter) {
                            ForEach(group.contacts) { contact in
                                NavigationLink {
                                    PhonebookContactDetailView(store: store, contactID: contact.id)
                                } label: {
                                    PhonebookContactRow(contact: contact)
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .task {
            if store.contacts.isEmpty {
                await store.refresh()
            }
        }
        .refreshable {
            await store.refresh()
        }
    }
}

/// Initials, name, and the contact's tag and company
struct PhonebookContactRow: View {
    let contact: PhonebookContact

    var body: some View {
        HStack(spacing: 12) {
            PhonebookAvatar(contact: contact, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(contact.displayName)
                    .font(.body)
                    .foregroundStyle(.primary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var subtitle: String? {
        var parts: [String] = []
        if contact.badge == .extension, let extensionNumber = contact.extensionNumber {
            // "Poste 101" rather than a bare "Poste"
            parts.append(String(format: String(localized: "settings.account.extension"), extensionNumber))
        } else if let badge = contact.badge {
            parts.append(badge.title)
        }
        if !contact.company.isEmpty, contact.company != contact.displayName { parts.append(contact.company) }
        if contact.isMe, let extensionNumber = contact.extensionNumber {
            parts.append(String(format: String(localized: "settings.account.extension"), extensionNumber))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

struct PhonebookAvatar: View {
    let contact: PhonebookContact
    let size: CGFloat

    var body: some View {
        Text(contact.initials)
            .font(.system(size: size * 0.4, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color.ippiBlue)
            .clipShape(Circle())
    }
}

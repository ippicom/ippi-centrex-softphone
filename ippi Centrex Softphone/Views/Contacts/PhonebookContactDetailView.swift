//
//  PhonebookContactDetailView.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// A phonebook contact: numbers to call, edit and delete when the webphone rules allow it
struct PhonebookContactDetailView: View {
    let store: PhonebookStore
    let contactID: String

    @Environment(\.appEnvironment) private var environment
    @Environment(\.dismiss) private var dismiss
    @State private var editing: PhonebookContactDraft?
    @State private var showDeleteConfirmation = false
    @State private var errorMessage: String?

    /// Read from the store so the page follows edits and refreshes
    private var contact: PhonebookContact? {
        store.contacts.first { $0.id == contactID }
    }

    var body: some View {
        Group {
            if let contact {
                List {
                    Section {
                        VStack(spacing: 8) {
                            PhonebookAvatar(contact: contact, size: 72)
                            Text(contact.displayName)
                                .font(.title2.weight(.semibold))
                                .multilineTextAlignment(.center)
                            if !contact.company.isEmpty, contact.company != contact.displayName {
                                Text(contact.company)
                                    .foregroundStyle(.secondary)
                            }
                            if contact.badge == .extension, let extensionNumber = contact.extensionNumber {
                                Text(String(format: String(localized: "settings.account.extension"), extensionNumber))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else if let badge = contact.badge {
                                Text(badge.title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                    }

                    Section("phonebook.numbers") {
                        ForEach(contact.numbers) { number in
                            if contact.isMe {
                                // My own card: calling oneself makes no sense
                                numberLabel(number)
                            } else {
                                Button {
                                    call(number)
                                } label: {
                                    HStack {
                                        numberLabel(number)
                                        Spacer()
                                        Image(systemName: "phone.fill")
                                            .foregroundStyle(Color.ippiBlue)
                                    }
                                }
                            }
                        }
                    }

                    if contact.canDelete {
                        Section {
                            Button(String(localized: "phonebook.delete"), role: .destructive) {
                                showDeleteConfirmation = true
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .toolbar {
                    if contact.canEdit {
                        ToolbarItem(placement: .primaryAction) {
                            Button(String(localized: "phonebook.edit")) {
                                editing = PhonebookContactDraft(editing: contact)
                            }
                        }
                    }
                }
                .confirmationDialog(
                    String(localized: "phonebook.delete.confirm"),
                    isPresented: $showDeleteConfirmation,
                    titleVisibility: .visible
                ) {
                    Button(String(localized: "phonebook.delete"), role: .destructive) {
                        Task { await delete(contact) }
                    }
                    Button(String(localized: "common.cancel"), role: .cancel) {}
                }
            } else {
                ContentUnavailableView(String(localized: "contacts.empty.title"), systemImage: "person.crop.circle")
            }
        }
        .navigationTitle(contact?.displayName ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { draft in
            NavigationStack {
                PhonebookContactEditView(store: store, draft: draft)
            }
        }
        .alert(
            String(localized: "common.error"),
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button(String(localized: "common.ok")) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func numberLabel(_ number: PhonebookContact.Number) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(contact?.label(for: number) ?? "")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(CentrexNumberFormat.displayPhonebookNumber(number.number))
                .foregroundStyle(.primary)
        }
    }

    private func call(_ number: PhonebookContact.Number) {
        Task {
            do {
                try await environment.callService.dial(CentrexNumberFormat.phonebookDialDestination(for: number.number))
            } catch {
                Log.contacts.failure("Failed to call a phonebook contact", error: error)
                errorMessage = error.localizedDescription
            }
        }
    }

    private func delete(_ contact: PhonebookContact) async {
        do {
            try await store.delete(contact)
            dismiss()
        } catch {
            errorMessage = String(localized: "phonebook.error.delete")
        }
    }
}

extension PhonebookContactDraft: Identifiable {
    /// Sheet identity: the edited contact, or a new one
    var id: String { phonebookId.map { "pb-\($0)" } ?? "new" }
}

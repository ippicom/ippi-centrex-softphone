//
//  ContactsTabView.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// Contacts tab: centrex phonebook ("Entreprise") or iPhone contacts; the search covers both
struct ContactsTabView: View {
    private enum Source: Hashable {
        case company, iPhone
    }

    @Environment(\.appEnvironment) private var environment
    @State private var source: Source = .company
    @State private var searchText = ""
    @State private var iPhoneContacts = ContactsViewModel()
    @State private var newContact: PhonebookContactDraft?

    private var phonebook: PhonebookStore { environment.phonebookStore }

    var body: some View {
        Group {
            if searchText.isEmpty {
                VStack(spacing: 0) {
                    Picker(selection: $source) {
                        Text("contacts.source.iphone").tag(Source.iPhone)
                        Text("contacts.source.company").tag(Source.company)
                    } label: {
                        EmptyView()
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    .padding(.vertical, 8)

                    switch source {
                    case .company:
                        PhonebookListView(store: phonebook)
                    case .iPhone:
                        ContactsListView(viewModel: iPhoneContacts)
                    }
                }
            } else {
                searchResults
            }
        }
        .background { AppBackgroundGradient() }
        .navigationTitle(String(localized: "contacts.title"))
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: String(localized: "contacts.search"))
        .onChange(of: searchText) { _, newValue in
            iPhoneContacts.searchText = newValue
        }
        .toolbar {
            if source == .company && searchText.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        newContact = PhonebookContactDraft()
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(String(localized: "phonebook.add"))
                }
            }
        }
        .sheet(item: $newContact) { draft in
            NavigationStack {
                PhonebookContactEditView(store: phonebook, draft: draft)
            }
        }
    }

    /// Phonebook matches, then iPhone matches (when access is granted)
    private var searchResults: some View {
        let companyMatches = phonebook.search(searchText)
        let iPhoneMatches = iPhoneContacts.hasPermission ? iPhoneContacts.filteredContacts : []
        return List {
            if !companyMatches.isEmpty {
                Section("contacts.source.company") {
                    ForEach(companyMatches) { contact in
                        NavigationLink {
                            PhonebookContactDetailView(store: phonebook, contactID: contact.id)
                        } label: {
                            PhonebookContactRow(contact: contact)
                        }
                    }
                }
            }
            if !iPhoneMatches.isEmpty {
                Section("contacts.source.iphone") {
                    ForEach(iPhoneMatches) { contact in
                        ContactRowView(contact: contact) { number in
                            Task { await iPhoneContacts.call(contact, phoneNumber: number) }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .overlay {
            if companyMatches.isEmpty && iPhoneMatches.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .task {
            if iPhoneContacts.hasPermission && iPhoneContacts.contacts.isEmpty {
                await iPhoneContacts.loadContacts()
            }
        }
    }
}

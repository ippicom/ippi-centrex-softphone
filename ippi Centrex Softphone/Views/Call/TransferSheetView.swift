//
//  TransferSheetView.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// "Transférer" (spec 9.2, 9.3): a number typed on the phone pad or picked in the contacts
/// (Entreprise and iPhone), then "Transfert direct" or "Transfert accompagné"
struct TransferSheetView: View {
    private enum Source: Hashable {
        case company, iPhone
    }

    let canCallFirst: Bool
    let onTransferNow: (String) -> Void
    let onCallFirst: (String) -> Void

    @Environment(\.appEnvironment) private var environment
    @Environment(\.dismiss) private var dismiss
    @State private var number = ""
    @State private var selected: TransferCandidate?
    @State private var source: Source = .company
    @State private var searchText = ""
    @State private var iPhoneContacts = ContactsViewModel()

    private var destination: String {
        selected?.destination ?? CentrexNumberFormat.dialDestination(for: number)
    }

    private var hasDestination: Bool {
        selected != nil || !number.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var companyCandidates: [TransferCandidate] {
        TransferCandidates.company(environment.phonebookStore.search(searchText))
    }

    private var iPhoneCandidates: [TransferCandidate] {
        iPhoneContacts.hasPermission ? TransferCandidates.iPhone(iPhoneContacts.filteredContacts) : []
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let selected {
                        // A picked contact shows its name, not just the number
                        HStack {
                            candidateLabel(selected, nameFont: .title3)
                            Spacer()
                            Button {
                                self.selected = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(Text("common.clear"))
                        }
                    } else {
                        TextField(String(localized: "transfer.number.placeholder"), text: $number)
                            .keyboardType(.phonePad)
                            .textContentType(.telephoneNumber)
                            .font(.title3)
                    }
                    Button {
                        onTransferNow(destination)
                        dismiss()
                    } label: {
                        Label("transfer.now", systemImage: "arrow.turn.up.right")
                    }
                    .disabled(!hasDestination)
                    if canCallFirst {
                        Button {
                            onCallFirst(destination)
                            dismiss()
                        } label: {
                            Label("transfer.callFirst", systemImage: "phone.arrow.up.right")
                        }
                        .disabled(!hasDestination)
                    }
                }

                if searchText.isEmpty {
                    // One source at a time, like the Contacts tab; the search covers both
                    if iPhoneContacts.hasPermission {
                        Section {
                            Picker(selection: $source) {
                                Text("contacts.source.company").tag(Source.company)
                                Text("contacts.source.iphone").tag(Source.iPhone)
                            } label: {
                                EmptyView()
                            }
                            .pickerStyle(.segmented)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets())
                        }
                    }
                    switch source {
                    case .company:
                        candidatesSection("contacts.source.company", companyCandidates)
                    case .iPhone:
                        candidatesSection("contacts.source.iphone", iPhoneCandidates)
                    }
                } else {
                    candidatesSection("contacts.source.company", companyCandidates)
                    candidatesSection("contacts.source.iphone", iPhoneCandidates)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(String(localized: "transfer.title"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: String(localized: "contacts.search"))
            .onChange(of: searchText) { _, newValue in
                iPhoneContacts.searchText = newValue
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
            }
            .task {
                if iPhoneContacts.hasPermission && iPhoneContacts.contacts.isEmpty {
                    await iPhoneContacts.loadContacts()
                }
            }
        }
    }

    @ViewBuilder
    private func candidatesSection(_ title: LocalizedStringKey, _ candidates: [TransferCandidate]) -> some View {
        if !candidates.isEmpty {
            Section(title) {
                ForEach(candidates) { candidate in
                    Button {
                        selected = candidate
                        searchText = ""
                    } label: {
                        HStack {
                            candidateLabel(candidate, nameFont: .body)
                            Spacer()
                            if selected == candidate {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                }
            }
        }
    }

    private func candidateLabel(_ candidate: TransferCandidate, nameFont: Font) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(candidate.name)
                .font(nameFont)
                .foregroundStyle(.primary)
            Text(candidate.label.isEmpty ? candidate.displayNumber : "\(candidate.label) · \(candidate.displayNumber)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

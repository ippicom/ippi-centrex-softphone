//
//  PhonebookContactEditView.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// Add a personal contact, edit an external contact, or add numbers to "Ma fiche"
struct PhonebookContactEditView: View {
    let store: PhonebookStore

    @Environment(\.dismiss) private var dismiss
    @State private var draft: PhonebookContactDraft
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(store: PhonebookStore, draft: PhonebookContactDraft) {
        self.store = store
        _draft = State(initialValue: draft)
    }

    var body: some View {
        Form {
            if !draft.isMe {
                Section {
                    TextField(String(localized: "phonebook.field.firstName"), text: $draft.firstName)
                        .textContentType(.givenName)
                    TextField(String(localized: "phonebook.field.lastName"), text: $draft.lastName)
                        .textContentType(.familyName)
                    TextField(String(localized: "phonebook.field.company"), text: $draft.company)
                        .textContentType(.organizationName)
                }
            }

            Section("phonebook.numbers") {
                ForEach($draft.numbers) { $field in
                    HStack {
                        TextField(String(localized: "phonebook.field.numberLabel"), text: $field.label)
                            .frame(maxWidth: 110)
                        Divider()
                        TextField(String(localized: "phonebook.field.number"), text: $field.number)
                            .keyboardType(.phonePad)
                            .textContentType(.telephoneNumber)
                    }
                }
                .onDelete { draft.numbers.remove(atOffsets: $0) }

                Button {
                    draft.numbers.append(PhonebookContactDraft.NumberField())
                } label: {
                    Label(String(localized: "phonebook.number.add"), systemImage: "plus.circle.fill")
                }
            }

            if draft.canChangeShare {
                Section {
                    Toggle(String(localized: "phonebook.share"), isOn: $draft.share)
                } footer: {
                    Text("phonebook.share.footer")
                }
            }
        }
        .navigationTitle(draft.isNew ? String(localized: "phonebook.add") : String(localized: "phonebook.edit"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(String(localized: "common.cancel")) { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                if isSaving {
                    ProgressView()
                } else {
                    Button(String(localized: "common.save")) {
                        Task { await save() }
                    }
                }
            }
        }
        .interactiveDismissDisabled(isSaving)
        .alert(
            String(localized: "common.error"),
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button(String(localized: "common.ok")) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func save() async {
        switch draft.validate() {
        case .missingName:
            errorMessage = String(localized: "phonebook.error.missingName")
            return
        case .missingNumber:
            errorMessage = String(localized: "phonebook.error.missingNumber")
            return
        case nil:
            break
        }
        isSaving = true
        defer { isSaving = false }
        do {
            try await store.save(draft)
            dismiss()
        } catch {
            errorMessage = String(localized: "phonebook.error.save")
        }
    }
}

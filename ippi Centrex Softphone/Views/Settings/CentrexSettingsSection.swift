//
//  CentrexSettingsSection.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// Settings › Centrex: values stored on the server, shared with the webphone.
/// The owner (SettingsView) loads it on each visit and shows `saveErrorMessage`.
struct CentrexSettingsSection: View {
    let viewModel: CentrexSettingsViewModel

    var body: some View {
        Section("settings.centrex") {
            switch viewModel.loadState {
            case .idle, .loading:
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
            case .failed:
                RetryRow(title: "settings.centrex.error", isLoading: false) {
                    await viewModel.load()
                }
            case .loaded:
                if let settings = viewModel.settings {
                    rows(for: settings)
                }
            }
        }
    }

    @ViewBuilder
    private func rows(for settings: CentrexUserSettings) -> some View {
        Picker(selection: Binding(
            get: { settings.language },
            set: { language in Task { await viewModel.setLanguage(language) } }
        )) {
            ForEach(CentrexLanguage.selectable, id: \.self) { language in
                Text(language.displayName ?? "").tag(language)
            }
            if case .other = settings.language {
                Text("settings.centrex.language.default").tag(settings.language)
            }
        } label: {
            HStack {
                Image(systemName: "globe")
                    .foregroundStyle(Color.ippiBlue)
                    .frame(width: 24)
                Text("settings.centrex.language")
            }
        }

        NavigationLink {
            ForwardingSettingsView(viewModel: viewModel)
        } label: {
            HStack {
                Image(systemName: "arrow.turn.up.right")
                    .foregroundStyle(Color.ippiBlue)
                    .frame(width: 24)
                Text("settings.centrex.forwarding")
                Spacer()
                Text(Self.summary(of: settings.forwarding))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }

        NavigationLink {
            VoicemailEmailSettingsView(viewModel: viewModel)
        } label: {
            HStack {
                Image(systemName: "envelope")
                    .foregroundStyle(Color.ippiBlue)
                    .frame(width: 24)
                Text("settings.centrex.email")
                Spacer()
                Text(settings.email.isEmpty ? "—" : settings.email)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    static func summary(of forwarding: CentrexForwarding) -> String {
        switch forwarding {
        case .none:
            return String(localized: "settings.centrex.forwarding.none")
        case .voicemail:
            return String(localized: "settings.centrex.forwarding.voicemail")
        case .number(let number):
            return PhoneNumberFormatter.format(number)
        }
    }
}

// MARK: - Forwarding

/// None, voicemail or a number (E.164); same single "no answer" forwarding as the webphone
struct ForwardingSettingsView: View {
    let viewModel: CentrexSettingsViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var choice: Choice = .none
    @State private var number = ""
    @State private var message: LocalizedStringKey?
    @State private var isSaving = false

    private enum Choice: Hashable {
        case none, voicemail, number
    }

    var body: some View {
        Form {
            Section {
                choiceRow(.none, title: "settings.centrex.forwarding.none")
                choiceRow(.voicemail, title: "settings.centrex.forwarding.voicemail")
                choiceRow(.number, title: "settings.centrex.forwarding.number")
                if choice == .number {
                    TextField(String(localized: "settings.centrex.forwarding.placeholder"), text: $number)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                }
            } footer: {
                if let message {
                    Text(message).foregroundStyle(.red)
                } else {
                    Text("settings.centrex.forwarding.footer")
                }
            }
        }
        .navigationTitle(String(localized: "settings.centrex.forwarding"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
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
        .onAppear(perform: showCurrentValue)
    }

    private func choiceRow(_ value: Choice, title: LocalizedStringKey) -> some View {
        Button {
            choice = value
            message = nil
        } label: {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if choice == value {
                    Image(systemName: "checkmark").foregroundStyle(Color.ippiBlue)
                }
            }
        }
    }

    private func showCurrentValue() {
        switch viewModel.settings?.forwarding ?? .none {
        case .none:
            choice = .none
        case .voicemail:
            choice = .voicemail
        case .number(let current):
            choice = .number
            number = PhoneNumberFormatter.format(current)
        }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        let outcome: CentrexSettingsViewModel.SaveOutcome
        switch choice {
        case .none:
            outcome = await viewModel.setForwarding(.none)
        case .voicemail:
            outcome = await viewModel.setForwarding(.voicemail)
        case .number:
            outcome = await viewModel.setForwardingNumber(number)
        }
        switch outcome {
        case .saved:
            dismiss()
        case .invalidInput:
            message = "settings.centrex.forwarding.invalid"
        case .failed:
            message = "settings.centrex.saveError"
        }
    }
}

// MARK: - Voicemail e-mail

struct VoicemailEmailSettingsView: View {
    let viewModel: CentrexSettingsViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var message: LocalizedStringKey?
    @State private var isSaving = false

    var body: some View {
        Form {
            Section {
                TextField(String(localized: "settings.centrex.email.placeholder"), text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } footer: {
                if let message {
                    Text(message).foregroundStyle(.red)
                } else {
                    Text("settings.centrex.email.footer")
                }
            }
        }
        .navigationTitle(String(localized: "settings.centrex.email"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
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
        .onAppear { email = viewModel.settings?.email ?? "" }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        switch await viewModel.setEmail(email) {
        case .saved:
            dismiss()
        case .invalidInput:
            message = "settings.centrex.email.invalid"
        case .failed:
            message = "settings.centrex.saveError"
        }
    }
}

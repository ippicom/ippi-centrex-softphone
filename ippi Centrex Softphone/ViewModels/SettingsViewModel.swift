//
//  SettingsViewModel.swift
//  ippi Centrex Softphone
//
//  Created by ippi on 16/02/2026.
//

import Foundation

@MainActor
@Observable
final class SettingsViewModel {
    // MARK: - Properties
    
    var showLogoutConfirmation: Bool = false
    var showClearHistoryConfirmation: Bool = false
    var showChangePassword: Bool = false
    var newPassword: String = ""
    var isChangingPassword: Bool = false
    var passwordChangeError: String?
    
    private let environment: AppEnvironment

    init() {
        self.environment = .shared
    }

    init(environment: AppEnvironment) {
        self.environment = environment
    }
    
    // MARK: - Computed Properties
    
    var currentAccount: Account? {
        environment.currentAccount
    }
    
    var accountUsername: String {
        currentAccount?.username ?? String(localized: "account.notloggedin")
    }

    /// "Ma fiche" name from the centrex phonebook, or the SIP username
    var accountDisplayName: String {
        environment.phonebookStore.me?.displayName ?? accountUsername
    }

    /// "Poste 101 · entreprise.bx.ippi.com"
    var accountDetails: String? {
        Self.accountDetails(
            extensionNumber: environment.phonebookStore.me?.extensionNumber,
            domain: currentAccount?.domain
        )
    }

    static func accountDetails(extensionNumber: String?, domain: String?) -> String? {
        var parts: [String] = []
        if let extensionNumber, !extensionNumber.isEmpty {
            parts.append(String(format: String(localized: "settings.account.extension"), extensionNumber))
        }
        if let domain, !domain.isEmpty {
            parts.append(domain)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    
    var registrationState: SIPRegistrationState {
        currentAccount?.registrationState ?? .none
    }
    
    var isRegistered: Bool {
        registrationState == .registered
    }

    /// The status button is turning the connection off or on (unregister, push API): can take
    /// several seconds when the API is slow, so the button shows it is working
    var isTogglingConnection: Bool {
        environment.isTogglingConnection
    }
    
    var canConnect: Bool {
        registrationState == .none || registrationState == .cleared || registrationState == .failed
    }
    
    var appVersion: String { Constants.App.versionLabel }
    
    // MARK: - Actions
    
    func logout() async {
        await environment.logout()
    }
    
    func clearCallHistory() async {
        await environment.callHistoryService.clearAll()
    }
    
    func toggleConnection() async {
        do {
            try await environment.toggleConnection()
        } catch {
            Log.general.failure("Failed to reconnect", error: error)
        }
    }
    
    // MARK: - Password Change
    
    func changePassword() async {
        guard !newPassword.isEmpty else {
            passwordChangeError = String(localized: "settings.password.error.empty")
            return
        }

        isChangingPassword = true
        passwordChangeError = nil

        do {
            // Get current credentials
            let credentials = try KeychainService.shared.getCredentials()

            // Always unregister first if connected (to cleanly disconnect)
            if isRegistered {
                await environment.sipManager.unregisterAndWait()
            }

            // Register with new password — DON'T save to Keychain yet
            try environment.sipManager.register(
                username: credentials.username,
                password: newPassword,
                domain: credentials.domain
            )

            // Wait for SIP registration to confirm the new password works
            var confirmed = false
            for _ in 0..<150 { // 200ms × 150 = 30s max
                let state = environment.currentAccount?.registrationState
                if state == .registered {
                    confirmed = true
                    break
                }
                if state == .failed {
                    break
                }
                try await Task.sleep(for: .milliseconds(200))
            }

            guard confirmed else {
                // Re-register with old password to restore connection
                try? environment.sipManager.register(
                    username: credentials.username,
                    password: credentials.password,
                    domain: credentials.domain
                )
                passwordChangeError = String(localized: "settings.password.error.rejected")
                isChangingPassword = false
                return
            }

            // SIP confirmed — now safe to persist to Keychain
            let newCredentials = StoredCredentials(
                username: credentials.username,
                password: newPassword,
                domain: credentials.domain
            )
            do {
                try KeychainService.shared.saveCredentials(newCredentials)
            } catch {
                // SIP accepted the password but Keychain write failed.
                // Re-register with old password to stay consistent with stored credentials.
                Log.general.failure("Keychain write failed after SIP password change — rolling back", error: error)
                await environment.sipManager.unregisterAndWait()
                try? environment.sipManager.register(
                    username: credentials.username,
                    password: credentials.password,
                    domain: credentials.domain
                )
                passwordChangeError = String(localized: "settings.password.error.save")
                isChangingPassword = false
                return
            }

            // Clear and close
            newPassword = ""
            showChangePassword = false

            Log.general.success("Password changed successfully")
        } catch {
            Log.general.failure("Failed to change password", error: error)
            passwordChangeError = error.localizedDescription
        }

        isChangingPassword = false
    }
    
    func cancelPasswordChange() {
        newPassword = ""
        passwordChangeError = nil
        showChangePassword = false
    }
    
    // MARK: - SRTP Settings

    var isSRTPEnabled: Bool {
        UserDefaults.standard.bool(forKey: Constants.UserDefaultsKeys.srtpEnabled)
    }

    var isTogglingEncryption: Bool = false
    var encryptionErrorMessage: String?

    /// Toggle SRTP on the server (the source of truth), then apply the value it stored.
    /// Applies to the next calls, no re-registration needed. On error, nothing changes.
    func toggleEncryptedCalls(_ enabled: Bool) async {
        isTogglingEncryption = true
        defer { isTogglingEncryption = false }

        do {
            try await environment.setRTPEncryption(enabled)
            Log.general.success("SRTP \(isSRTPEnabled ? "enabled" : "disabled")")
        } catch is CancellationError {
        } catch {
            Log.general.failure("Could not change the audio encryption", error: error)
            encryptionErrorMessage = String(localized: "settings.centrex.saveError")
        }
    }

    // MARK: - STUN Settings
    
    var isSTUNEnabled: Bool {
        get {
            UserDefaults.standard.bool(forKey: Constants.UserDefaultsKeys.stunEnabled)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: Constants.UserDefaultsKeys.stunEnabled)
            // Update SIP manager immediately
            environment.sipManager.updateSTUNEnabled(newValue)
            Log.general.call("STUN \(newValue ? "enabled" : "disabled") by user")
        }
    }
}

//
//  LoginViewModel.swift
//  ippi Centrex Softphone
//
//  Created by ippi on 16/02/2026.
//

import Foundation

@MainActor
@Observable
final class LoginViewModel {
    // MARK: - Types

    /// Login fields after cleaning
    struct Credentials: Equatable {
        let username: String
        let sipDomain: String
    }

    // MARK: - Properties

    var domain: String = ""
    var username: String = ""
    var password: String = ""
    var isLoading: Bool = false
    var errorMessage: String?
    var showError: Bool = false

    private let environment: AppEnvironment

    init() {
        self.environment = .shared
    }

    init(environment: AppEnvironment) {
        self.environment = environment
    }

    // MARK: - Computed Properties

    /// All fields filled. The domain may come from a full login pasted in the username field.
    var isFormValid: Bool {
        let trimmedUsername = username.trimmingCharacters(in: .whitespaces)
        let hasDomain = !domain.trimmingCharacters(in: .whitespaces).isEmpty || trimmedUsername.contains("@")
        return !trimmedUsername.isEmpty && hasDomain && password.count >= 3
    }

    // MARK: - Credentials

    /// Clean the typed fields. The user may paste a full SIP login ("alice@entreprise.bx.ippi.com")
    /// in the username field: its domain is used when the domain field is empty.
    /// Returns nil when the username is empty or the domain is not a valid centrex label.
    static func resolveCredentials(domain: String, username: String,
                                   environment: CentrexAPIEnvironment = .current) -> Credentials? {
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        var user = trimmedUsername
        var domainInput = domain
        if let atIndex = trimmedUsername.firstIndex(of: "@") {
            user = String(trimmedUsername[..<atIndex])
            if domain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                domainInput = String(trimmedUsername[trimmedUsername.index(after: atIndex)...])
            }
        }
        guard !user.isEmpty, let label = CentrexDomain.sanitize(domainInput, in: environment) else {
            return nil
        }
        return Credentials(username: user, sipDomain: CentrexDomain.sipDomain(for: label, in: environment))
    }

    // MARK: - Actions

    func login() async {
        guard !isLoading else { return }
        guard isFormValid else {
            showError(message: String(localized: "login.error.form"))
            return
        }
        guard let credentials = Self.resolveCredentials(domain: domain, username: username) else {
            showError(message: String(localized: "login.error.domain"))
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            try await environment.login(
                username: credentials.username,
                password: password,
                domain: credentials.sipDomain
            )
            Log.general.success("Login successful for \(credentials.username)@\(credentials.sipDomain)")
        } catch {
            Log.general.failure("Login failed", error: error)
            showError(message: error.localizedDescription)
        }

        isLoading = false
    }

    func clearError() {
        errorMessage = nil
        showError = false
    }

    // MARK: - Private Methods

    private func showError(message: String) {
        errorMessage = message
        showError = true
    }
}

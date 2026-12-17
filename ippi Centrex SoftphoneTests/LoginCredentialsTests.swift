//
//  LoginCredentialsTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct LoginCredentialsTests {
    @Test func domainFieldAndUsername() {
        let credentials = LoginViewModel.resolveCredentials(domain: "Entreprise", username: " alice ", environment: .production)
        #expect(credentials == LoginViewModel.Credentials(username: "alice", sipDomain: "entreprise.bx.ippi.com"))
    }

    @Test func fullLoginPastedWithEmptyDomain() {
        let credentials = LoginViewModel.resolveCredentials(domain: "", username: "alice@entreprise.bx.ippi.com", environment: .production)
        #expect(credentials == LoginViewModel.Credentials(username: "alice", sipDomain: "entreprise.bx.ippi.com"))
    }

    @Test func domainFieldWinsOverPastedDomain() {
        let credentials = LoginViewModel.resolveCredentials(domain: "acme", username: "alice@entreprise.bx.ippi.com", environment: .production)
        #expect(credentials == LoginViewModel.Credentials(username: "alice", sipDomain: "acme.bx.ippi.com"))
    }

    @Test func invalidDomainIsRejected() {
        #expect(LoginViewModel.resolveCredentials(domain: "world line", username: "alice", environment: .production) == nil)
    }

    @Test func emptyUsernameIsRejected() {
        #expect(LoginViewModel.resolveCredentials(domain: "entreprise", username: "  ", environment: .production) == nil)
        #expect(LoginViewModel.resolveCredentials(domain: "entreprise", username: "@entreprise", environment: .production) == nil)
    }

    @Test func nonCentrexDomainPastedIsRejected() {
        #expect(LoginViewModel.resolveCredentials(domain: "", username: "alice@sip.ippi.com", environment: .production) == nil)
    }
}

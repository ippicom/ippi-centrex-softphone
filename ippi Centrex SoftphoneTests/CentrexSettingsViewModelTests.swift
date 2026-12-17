//
//  CentrexSettingsViewModelTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CentrexSettingsViewModelTests {
    private func loadedViewModel(_ service: FakeUserSettingsService) async -> CentrexSettingsViewModel {
        let viewModel = CentrexSettingsViewModel(service: service)
        await viewModel.load()
        return viewModel
    }

    @Test func loadsSettings() async {
        let viewModel = await loadedViewModel(FakeUserSettingsService())
        #expect(viewModel.loadState == .loaded)
        #expect(viewModel.settings?.language == .french)
    }

    @Test func loadFailureIsReported() async {
        let service = FakeUserSettingsService()
        service.fetchError = .network
        let viewModel = await loadedViewModel(service)
        #expect(viewModel.loadState == .failed)
        #expect(viewModel.settings == nil)
    }

    @Test func languageChangeIsSent() async {
        let service = FakeUserSettingsService()
        let viewModel = await loadedViewModel(service)

        await viewModel.setLanguage(.english)

        #expect(service.sentLanguages == [.english])
        #expect(viewModel.settings?.language == .english)
    }

    @Test func failedSaveRestoresPreviousValue() async {
        let service = FakeUserSettingsService()
        let viewModel = await loadedViewModel(service)
        service.updateError = .network

        await viewModel.setLanguage(.spanish)

        #expect(viewModel.settings?.language == .french)
        #expect(viewModel.saveErrorMessage != nil)
    }

    @Test func forwardingNumberIsSentAsE164() async {
        let service = FakeUserSettingsService()
        let viewModel = await loadedViewModel(service)

        let outcome = await viewModel.setForwardingNumber("06 12 34 56 78")

        #expect(outcome == .saved)
        #expect(service.sentForwardings == [.number("+33612345678")])
        #expect(viewModel.settings?.forwarding == .number("+33612345678"))
    }

    @Test func invalidForwardingNumberIsRefusedLocally() async {
        let service = FakeUserSettingsService()
        let viewModel = await loadedViewModel(service)

        #expect(await viewModel.setForwardingNumber("101") == .invalidInput)
        #expect(await viewModel.setForwardingNumber("abc") == .invalidInput)
        #expect(service.sentForwardings.isEmpty)
    }

    @Test func failedForwardingSaveIsReportedToTheCaller() async {
        let service = FakeUserSettingsService()
        let viewModel = await loadedViewModel(service)
        service.updateError = .network

        #expect(await viewModel.setForwarding(.voicemail) == .failed)
        #expect(viewModel.settings?.forwarding == CentrexForwarding.none)
    }

    @Test func invalidEmailIsRefusedLocally() async {
        let service = FakeUserSettingsService()
        let viewModel = await loadedViewModel(service)

        #expect(await viewModel.setEmail("agent@societe") == .invalidInput)
        #expect(await viewModel.setEmail("  ") == .invalidInput)
        #expect(service.sentEmails.isEmpty)
    }

    /// Settings › Centrex reloads on each visit: a change made in the webphone shows up
    @Test func reloadPicksUpWebphoneChanges() async {
        let service = FakeUserSettingsService()
        let viewModel = await loadedViewModel(service)

        service.settings.forwarding = .voicemail
        await viewModel.load()

        #expect(viewModel.settings?.forwarding == .voicemail)
        #expect(viewModel.loadState == .loaded)
    }

    /// A failed reload keeps the values on screen instead of replacing them with an error
    @Test func failedReloadKeepsShownValues() async {
        let service = FakeUserSettingsService()
        let viewModel = await loadedViewModel(service)

        service.fetchError = .network
        await viewModel.load()

        #expect(viewModel.loadState == .loaded)
        #expect(viewModel.settings?.language == .french)
    }
}

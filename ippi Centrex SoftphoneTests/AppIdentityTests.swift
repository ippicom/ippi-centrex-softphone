//
//  AppIdentityTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct AppIdentityTests {
    @Test func bundleIdentifierIsCentrex() {
        #expect(Bundle.main.bundleIdentifier == "com.ippi.centrex")
    }

    /// Xcode product: "ippi Centrex Softphone.app" (crash reports and logs carry this name)
    @Test func executableIsIppiCentrexSoftphone() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "CFBundleExecutable") as? String == "ippi Centrex Softphone")
    }

    @Test func displayNameIsIppiCentrex() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String == "ippi Centrex")
    }

    @Test func sharedIdentifiersUseCentrexNamespace() {
        #expect(Constants.AppGroup.identifier == "group.com.ippi.centrex")
        #expect(Constants.Keychain.service == "com.ippi.centrex")
        #expect(Constants.App.bundleIdentifier == "com.ippi.centrex")
        #expect(Constants.App.name == "ippi Centrex Softphone")
        #expect(Constants.App.userAgent == "ippi-centrex-ios/1.0")
    }

    /// AGPL: the Licences screen must point to this app's public source, not ippi Centrex Softphone's
    @Test func sourceCodeURLIsCentrexPublicRepo() {
        #expect(Constants.App.sourceCodeURL.absoluteString == "https://github.com/ippicom/ippi-centrex-softphone")
    }
}

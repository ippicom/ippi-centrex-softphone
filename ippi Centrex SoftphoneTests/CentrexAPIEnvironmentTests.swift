//
//  CentrexAPIEnvironmentTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CentrexAPIEnvironmentTests {
    @Test func baseURLs() {
        #expect(CentrexAPIEnvironment.production.baseURL.absoluteString == "https://api.ippi.com/ipbx-user")
        #expect(CentrexAPIEnvironment.recette.baseURL.absoluteString == Secrets.Recette.apiBaseURL)
    }

    @Test func platformOfASIPDomain() {
        #expect(CentrexAPIEnvironment.of(sipDomain: "entreprise.bx.ippi.com") == .production)
        #expect(CentrexAPIEnvironment.of(sipDomain: "Entreprise" + Secrets.Recette.sipDomainSuffix.uppercased()) == .recette)
        #expect(CentrexAPIEnvironment.of(sipDomain: "sip.ippi.com") == nil)
    }

    // MARK: - Platform of the installation

    /// A provisioning profile: a binary CMS envelope around an XML plist
    private func profile(apsEnvironment: String?) -> Data {
        let entitlements = apsEnvironment.map { "<key>aps-environment</key><string>\($0)</string>" } ?? ""
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict>
        <key>Name</key><string>iOS Team Provisioning Profile: com.ippi.centrex</string>
        <key>Entitlements</key><dict>\(entitlements)<key>application-identifier</key><string>79W2NEHLC6.com.ippi.centrex</string></dict>
        </dict></plist>
        """
        return Data([0x30, 0x82, 0x2F, 0x00, 0x06, 0x09]) + Data(plist.utf8) + Data([0xA0, 0x82, 0x03, 0x00])
    }

    @Test func readsTheAPSEnvironmentOfAProfile() {
        #expect(CentrexAPIEnvironment.apsEnvironment(ofProfileData: profile(apsEnvironment: "development")) == "development")
        #expect(CentrexAPIEnvironment.apsEnvironment(ofProfileData: profile(apsEnvironment: "production")) == "production")
        #expect(CentrexAPIEnvironment.apsEnvironment(ofProfileData: profile(apsEnvironment: nil)) == nil)
        #expect(CentrexAPIEnvironment.apsEnvironment(ofProfileData: Data("not a profile".utf8)) == nil)
        #expect(CentrexAPIEnvironment.apsEnvironment(ofProfileAt: nil) == nil)
        #expect(CentrexAPIEnvironment.apsEnvironment(ofProfileAt: URL(fileURLWithPath: "/nonexistent/embedded.mobileprovision")) == nil)
    }

    @Test func developmentProfileOrSimulatorMeansRecette() {
        #expect(CentrexAPIEnvironment.detect(apsEnvironment: "development", isSimulator: false) == .recette)
        #expect(CentrexAPIEnvironment.detect(apsEnvironment: nil, isSimulator: true) == .recette)
    }

    @Test func storeBuildOrUnknownProfileMeansProduction() {
        // TestFlight and App Store: no embedded profile
        #expect(CentrexAPIEnvironment.detect(apsEnvironment: nil, isSimulator: false) == .production)
        #expect(CentrexAPIEnvironment.detect(apsEnvironment: "production", isSimulator: false) == .production)
        #expect(CentrexAPIEnvironment.detect(apsEnvironment: "something-else", isSimulator: false) == .production)
    }

    @Test func storedAccountMustBelongToThePlatform() {
        #expect(CentrexAPIEnvironment.production.owns(sipDomain: "entreprise.bx.ippi.com"))
        #expect(!CentrexAPIEnvironment.production.owns(sipDomain: "entreprise\(Secrets.Recette.sipDomainSuffix)"))
        #expect(CentrexAPIEnvironment.recette.owns(sipDomain: "entreprise\(Secrets.Recette.sipDomainSuffix)"))
        #expect(!CentrexAPIEnvironment.recette.owns(sipDomain: "entreprise.bx.ippi.com"))
        #expect(!CentrexAPIEnvironment.production.owns(sipDomain: "sip.ippi.com"))
    }

    @Test func simulatorRunsOnRecette() {
        #expect(CentrexAPIEnvironment.current == .recette)
    }
}

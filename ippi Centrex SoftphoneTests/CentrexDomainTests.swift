//
//  CentrexDomainTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

struct CentrexDomainTests {
    @Test(arguments: [
        ("entreprise", "entreprise"),
        ("  Entreprise ", "entreprise"),
        ("entreprise.bx.ippi.com", "entreprise"),
        (" Entreprise.BX.ippi.com ", "entreprise"),
        ("entreprise.bx.ippi.com.", "entreprise"),
        ("my-company2", "my-company2"),
    ])
    func sanitizeAcceptsValidLabels(input: String, expected: String) {
        #expect(CentrexDomain.sanitize(input, in: .production) == expected)
    }

    @Test(arguments: [
        "",
        "   ",
        ".bx.ippi.com",
        "-entreprise",
        "entreprise-",
        "world line",
        "world_line",
        "entreprise.fr",
        "élysée",
        String(repeating: "a", count: 64),
    ])
    func sanitizeRejectsInvalidLabels(input: String) {
        #expect(CentrexDomain.sanitize(input, in: .production) == nil)
    }

    @Test func sipDomainAppendsSuffix() {
        #expect(CentrexDomain.sipDomain(for: "entreprise", in: .production) == "entreprise.bx.ippi.com")
    }

    @Test(arguments: [
        ("entreprise.bx.ippi.com", true),
        ("ENTREPRISE.BX.IPPI.COM", true),
        ("entreprise\(Secrets.Recette.sipDomainSuffix)", true),
        ("bx.ippi.com", false),
        (String(Secrets.Recette.sipDomainSuffix.dropFirst()), false),
        (".bx.ippi.com", false),
        ("sip.ippi.com", false),
        ("example.com", false),
    ])
    func isCentrexDomain(domain: String, expected: Bool) {
        #expect(CentrexDomain.isCentrexDomain(domain) == expected)
    }

    @Test func recetteUsesItsOwnSuffix() {
        #expect(CentrexDomain.sipDomain(for: "entreprise", in: .recette) == "entreprise\(Secrets.Recette.sipDomainSuffix)")
        #expect(CentrexDomain.sanitize("entreprise\(Secrets.Recette.sipDomainSuffix)", in: .recette) == "entreprise")
        #expect(CentrexDomain.sanitize("entreprise.bx.ippi.com", in: .recette) == nil)
    }

    /// The proxy follows the domain's platform, not the current environment
    @Test func recetteDomainsUseTheRecetteProxy() {
        #expect(CentrexDomain.sipProxyAddress(for: "entreprise\(Secrets.Recette.sipDomainSuffix)") == "sip:\(Secrets.Recette.sipProxyHost);transport=tls")
    }

    /// Customer domains are a DNS wildcard no certificate covers: TLS goes to the platform's own name
    @Test func productionDomainsUseTheProductionTLSHost() {
        #expect(CentrexDomain.sipProxyAddress(for: "entreprise.bx.ippi.com") == "sip:tls-bx.ippi.com;transport=tls")
    }
}

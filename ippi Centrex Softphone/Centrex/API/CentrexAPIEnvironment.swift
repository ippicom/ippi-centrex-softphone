//
//  CentrexAPIEnvironment.swift
//  ippi Centrex Softphone
//

import Foundation

/// Which centrex platform the app talks to: its ipbx-user API and its SIP domains.
///
/// The centrex picks the APNs gateway from its own platform (recette → sandbox, production →
/// production), so the platform must follow the kind of APNs token iOS hands out, which comes
/// from the signing, not from the build configuration:
/// - run from Xcode (development profile, any configuration) or simulator → `.recette`
/// - TestFlight / App Store (Beta or Release archive, no embedded profile) → `.production`
/// The build configuration only sets the log level (VERBOSE_LOGGING in Debug and Beta).
nonisolated enum CentrexAPIEnvironment: String, CaseIterable, Identifiable, Sendable {
    case production
    case recette

    var id: String { rawValue }

    var baseURL: URL {
        switch self {
        case .production:
            return URL(string: "https://api.ippi.com/ipbx-user")!
        case .recette:
            return URL(string: Secrets.Recette.apiBaseURL)!
        }
    }

    /// Suffix of the customer SIP domains: "entreprise" → "entreprise.bx.ippi.com"
    var sipDomainSuffix: String {
        switch self {
        case .production:
            return ".bx.ippi.com"
        case .recette:
            return Secrets.Recette.sipDomainSuffix
        }
    }

    /// SIP TLS host (port 5061) of the platform. The customer domains (<label><suffix>) are a
    /// DNS wildcard no certificate covers: the app connects to this dedicated name, which the
    /// platform's certificate covers, and keeps <label><suffix> as SIP domain.
    var sipProxyHost: String {
        switch self {
        case .production:
            return "tls-bx.ippi.com"
        case .recette:
            return Secrets.Recette.sipProxyHost
        }
    }

    /// Platform a SIP domain belongs to, from its suffix
    static func of(sipDomain: String) -> CentrexAPIEnvironment? {
        let lowercased = sipDomain.lowercased()
        return allCases.first { lowercased.hasSuffix($0.sipDomainSuffix) && lowercased.count > $0.sipDomainSuffix.count }
    }

    /// Platform of this installation, read once from the embedded provisioning profile
    static let current: CentrexAPIEnvironment = {
        #if targetEnvironment(simulator)
        return detect(apsEnvironment: nil, isSimulator: true)
        #else
        return detect(
            apsEnvironment: apsEnvironment(ofProfileAt: Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")),
            isSimulator: false
        )
        #endif
    }()

    /// Simulator or development profile → recette; anything else (no profile, a distribution
    /// profile, a profile that can't be read) → production, so a store build never lands on recette
    static func detect(apsEnvironment: String?, isSimulator: Bool) -> CentrexAPIEnvironment {
        if isSimulator { return .recette }
        return apsEnvironment == "development" ? .recette : .production
    }

    /// Whether a stored account's SIP domain belongs to this platform. An account saved by a build
    /// of the other platform (TestFlight installed over an Xcode build, or the reverse) does not.
    func owns(sipDomain: String) -> Bool {
        Self.of(sipDomain: sipDomain) == self
    }

    /// `aps-environment` entitlement of a provisioning profile; nil when there is none
    /// (TestFlight and App Store builds carry no embedded profile) or it can't be read
    static func apsEnvironment(ofProfileAt url: URL?) -> String? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return apsEnvironment(ofProfileData: data)
    }

    /// The profile is a CMS-signed envelope around a plain XML plist: extract and parse the plist
    static func apsEnvironment(ofProfileData data: Data) -> String? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), options: [], in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                  from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil
              ) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any] else { return nil }
        return entitlements["aps-environment"] as? String
    }
}

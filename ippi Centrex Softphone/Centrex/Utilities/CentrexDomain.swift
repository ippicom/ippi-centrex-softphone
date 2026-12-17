//
//  CentrexDomain.swift
//  ippi Centrex Softphone
//

import Foundation

/// Centrex SIP domains: each IPBX customer has its own `<label>.bx.ippi.com` domain
/// (`<label>` + the recette suffix on recette, see CentrexAPIEnvironment).
enum CentrexDomain: Sendable {
    /// Suffix appended to the customer label typed at login
    nonisolated static var suffix: String { CentrexAPIEnvironment.current.sipDomainSuffix }

    private nonisolated static let allowedCharacters = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-")

    /// Clean a domain typed by the user and return its label ("entreprise"),
    /// or nil if it is not a valid DNS label.
    /// Accepts "entreprise", " Entreprise ", "entreprise.bx.ippi.com" and "entreprise.bx.ippi.com.".
    nonisolated static func sanitize(_ input: String, in environment: CentrexAPIEnvironment = .current) -> String? {
        var label = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if label.hasSuffix(".") {
            label.removeLast()
        }
        if label.hasSuffix(environment.sipDomainSuffix) {
            label = String(label.dropLast(environment.sipDomainSuffix.count))
        }
        guard (1...63).contains(label.count),
              !label.hasPrefix("-"),
              !label.hasSuffix("-"),
              label.unicodeScalars.allSatisfy({ allowedCharacters.contains($0) }) else {
            return nil
        }
        return label
    }

    /// Full SIP domain for a sanitized label: "entreprise" → "entreprise.bx.ippi.com"
    nonisolated static func sipDomain(for label: String, in environment: CentrexAPIEnvironment = .current) -> String {
        label + environment.sipDomainSuffix
    }

    /// SIP proxy the app connects to (TLS), picked from the domain's platform so that an account
    /// keeps its proxy whatever the current environment (see CentrexAPIEnvironment.sipProxyHost)
    nonisolated static func sipProxyAddress(for domain: String) -> String {
        let environment = CentrexAPIEnvironment.of(sipDomain: domain) ?? .current
        return "sip:\(environment.sipProxyHost);transport=tls"
    }

    /// Whether a SIP domain belongs to the ippi centrex ("<label>.bx.ippi.com", or the recette suffix)
    nonisolated static func isCentrexDomain(_ domain: String) -> Bool {
        CentrexAPIEnvironment.of(sipDomain: domain) != nil
    }
}

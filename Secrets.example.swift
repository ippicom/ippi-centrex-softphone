//
//  Secrets.example.swift
//  ippi Centrex Softphone
//
//  Copy this file to "ippi Centrex Softphone/Utilities/Secrets.swift" and fill in your values.
//

import Foundation

nonisolated enum Secrets {
    /// Test platform used by builds run from Xcode (development profile, sandbox APNs tokens).
    /// Without one, keep these placeholders: Xcode builds then reach no server, store builds
    /// (TestFlight, App Store) use the production platform.
    enum Recette {
        static let apiBaseURL = "https://api-dev.example.com/ipbx-user"
        static let sipDomainSuffix = ".ipbx-dev.example.com"
        static let sipProxyHost = "tls-dev.example.com"
    }
}

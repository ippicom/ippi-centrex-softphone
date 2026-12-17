//
//  CentrexAPIError.swift
//  ippi Centrex Softphone
//

import Foundation

/// Errors from the ipbx-user API. Messages stay generic: details go to the logs, never personal data.
enum CentrexAPIError: LocalizedError, Equatable {
    /// Token refused twice, or SIP credentials rejected by create-token
    case notAuthenticated
    /// Response `code` other than OK
    case server(code: String)
    /// No answer from the server (offline, timeout, TLS)
    case network
    /// Not the expected JSON
    case invalidResponse
    /// No credentials in the Keychain (logged out)
    case missingCredentials

    var errorDescription: String? {
        switch self {
        case .network:
            return String(localized: "centrex.error.network")
        case .notAuthenticated, .server, .invalidResponse, .missingCredentials:
            return String(localized: "centrex.error.generic")
        }
    }
}

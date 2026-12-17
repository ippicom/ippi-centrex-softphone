//
//  Constants.swift
//  ippi Centrex Softphone
//
//  Created by ippi on 16/02/2026.
//

import Foundation

enum Constants {
    // MARK: - SIP Configuration
    /// The SIP domain is per account ("<label>.bx.ippi.com", see CentrexDomain),
    /// stored with the credentials in the Keychain.
    enum SIP {
        static let transportType = "TLS"
        static let udpPort = 0   // Disabled
        static let tcpPort = 0   // Disabled
        static let tlsPort = -1  // -1 = random port for TLS
        static let registrationExpiry: Int32 = 300  // 5 minutes
        static let callTimeout: TimeInterval = 60   // Max time waiting for call to connect
        static let registrationTimeout: TimeInterval = 30  // Max time for registration
    }
    
    // MARK: - NAT / STUN Configuration
    enum NAT {
        static let stunServer = "stun.l.google.com"
        static let stunPort: Int32 = 19302
        static let stunServerURL = "stun:\(stunServer):\(stunPort)"
    }
    
    // MARK: - UserDefaults Keys
    enum UserDefaultsKeys {
        static let stunEnabled = "stunEnabled"
        static let srtpEnabled = "srtpEnabled"
    }
    
    // MARK: - Keychain
    enum Keychain {
        static let service = "com.ippi.centrex"
        static let accountKey = "sipAccount"
        static let passwordKey = "sipPassword"
    }
    
    // MARK: - App Info
    enum App {
        static let name = "ippi Centrex Softphone"
        /// "1.0.1 (10)", followed by "· Dev" or "· Beta": these builds carry the same
        /// number as the TestFlight/App Store one
        static var versionLabel: String {
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
            let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
            #if DEBUG
            let kind = " · Dev"
            #elseif VERBOSE_LOGGING
            let kind = " · Beta"
            #else
            let kind = ""
            #endif
            return "\(version) (\(build))\(kind)"
        }
        static let bundleIdentifier = "com.ippi.centrex"
        static let userAgent = "ippi-centrex-ios/1.0"
        /// Public AGPL source of this app (shown in Licences)
        static let sourceCodeURL = URL(string: "https://github.com/ippicom/ippi-centrex-softphone")!
        /// ippi's privacy policy: French page for French, English page otherwise (no other languages online)
        static var privacyPolicyURL: URL {
            Locale.current.language.languageCode == .french
                ? URL(string: "https://www.ippi.com/fr/politique-de-confidentialite")!
                : URL(string: "https://www.ippi.com/en/privacy-policy")!
        }
    }
    
    // MARK: - CallKit
    enum CallKit {
        static let localizedName = "ippi Centrex"
        static let maximumCallsPerCallGroup = 2  // Supports call-waiting (hold + active)
        static let maximumCallGroups = 2  // Conference (one group) + a call on hold
        static let supportsVideo = false
    }
    
    // MARK: - Audio
    enum Audio {
        static let defaultRingtone = "ringtone"
        static let dtmfDuration: TimeInterval = 0.2
    }

    // MARK: - App Group
    enum AppGroup {
        static let identifier = "group.com.ippi.centrex"
    }
}

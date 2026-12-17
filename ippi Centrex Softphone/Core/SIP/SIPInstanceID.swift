//
//  SIPInstanceID.swift
//  ippi Centrex Softphone
//

import Foundation

/// Stable `+sip.instance` of this device (RFC 5626 / 5627).
///
/// liblinphone draws a new one each time the core is created without a config
/// file, so the registrar could not tell that a new REGISTER comes from the
/// same device and replace its old contact. It is generated once and kept in
/// UserDefaults; a reinstall gives a new one, which is fine.
///
/// The value is the bare UUID: liblinphone adds the `urn:uuid:` prefix itself.
enum SIPInstanceID {
    static let defaultsKey = "sipInstanceID"

    static func current(in defaults: UserDefaults = .standard) -> String {
        if let stored = defaults.string(forKey: defaultsKey), UUID(uuidString: stored) != nil {
            return stored
        }
        let id = UUID().uuidString.lowercased()
        defaults.set(id, forKey: defaultsKey)
        return id
    }
}

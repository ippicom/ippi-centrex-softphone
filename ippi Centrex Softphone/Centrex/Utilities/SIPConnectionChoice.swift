//
//  SIPConnectionChoice.swift
//  ippi Centrex Softphone
//

import Foundation

/// The user turned the SIP connection off with the status button (Dialer, Settings).
/// Remembered across launches: while off, no automatic REGISTER (back to the foreground, launch)
/// and no push (disable-apn), until the user turns it back on. A technical unregister
/// (background, network loss) does not touch it: the push token must keep waking the app.
struct SIPConnectionChoice {
    static let key = "sipConnectionDisabledByUser"

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isDisabledByUser: Bool {
        get { defaults.bool(forKey: Self.key) }
        nonmutating set { defaults.set(newValue, forKey: Self.key) }
    }
}

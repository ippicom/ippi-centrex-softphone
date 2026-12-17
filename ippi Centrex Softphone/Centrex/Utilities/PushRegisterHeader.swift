//
//  PushRegisterHeader.swift
//  ippi Centrex Softphone
//

import Foundation

/// X-APP header of the SIP REGISTER: the VoIP push token (lowercase hex, 64 characters).
/// The push server uses it to match the wake-up REGISTER with the pending call,
/// so it must follow every token iOS delivers.
enum PushRegisterHeader {
    static let name = "X-APP"

    /// The SIP server accepts ^[A-Za-z0-9._~+-]{32,255}$; anything else would be rejected.
    private static let allowed = CharacterSet(charactersIn:
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._~+-")

    /// The header value for this token, or nil if the server would refuse it.
    static func value(for token: String?) -> String? {
        guard let token, (32...255).contains(token.count),
              token.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return nil
        }
        return token
    }

    /// True when the REGISTER in place was built with another value (nil: no header).
    /// liblinphone only puts a custom header in a REGISTER built after it was set:
    /// refreshRegister() replays the old request, so a new value needs a new account.
    static func needsUpdate(sent: String?, new: String?) -> Bool {
        sent != new
    }
}

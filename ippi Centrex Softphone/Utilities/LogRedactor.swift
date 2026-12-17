//
//  LogRedactor.swift
//  ippi Centrex Softphone
//

import Foundation

/// Removes secrets from log lines before they are written to the exportable log file.
/// liblinphone's SIP traces carry the digest answer (a hash of the password), the VoIP push
/// token (X-APP), the SRTP keys (a=crypto) and DTMF digits (voicemail codes, PINs).
nonisolated enum LogRedactor {
    static let mask = "<redacted>"

    static func redact(_ message: String) -> String {
        // Fast path: most lines carry none of these markers
        let lowered = message.lowercased()
        guard lowered.contains("authorization:") || lowered.contains("x-app:")
                || lowered.contains("inline:") || lowered.contains("dtmf")
                || lowered.contains("signal=") else {
            return message
        }
        var result = message
        // One-line DTMF messages: hide the keys (standalone digits, *, #, A-D), keep the rest
        if lowered.contains("dtmf") && !lowered.contains("\n") {
            result = replace(#"(?<![\w*#])[0-9A-D*#]{1,32}(?![\w*#])"#, in: result, with: mask)
        }
        // "Authorization: Digest username=…, response=…" (also Proxy-Authorization)
        result = replace(#"(?im)^((?:proxy-)?authorization:[ \t]*\w+)[^\r\n]*"#, in: result, with: "$1 \(mask)")
        // VoIP push token: the first characters are enough to compare two REGISTERs
        result = replace(#"(?im)^(x-app:[ \t]*[A-Za-z0-9]{0,6})[^\r\n]*"#, in: result, with: "$1…")
        // SDES keys: "a=crypto:1 AES_CM_128_HMAC_SHA1_80 inline:KEY|2^31"
        result = replace(#"inline:[^\s\r\n]+"#, in: result, with: "inline:\(mask)")
        // SIP INFO DTMF body "Signal=5"
        result = replace(#"(?im)^(signal[ \t]*=)[^\r\n]*"#, in: result, with: "$1\(mask)")
        return result
    }

    private static func replace(_ pattern: String, in text: String, with template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: template)
    }
}

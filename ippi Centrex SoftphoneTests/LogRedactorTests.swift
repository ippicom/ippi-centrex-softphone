//
//  LogRedactorTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

struct LogRedactorTests {
    @Test func ordinaryLinesAreUntouched() {
        let line = "Registration state changed: registered"
        #expect(LogRedactor.redact(line) == line)
    }

    @Test func digestAnswerIsHidden() {
        let trace = "REGISTER sip:entreprise.bx.ippi.com SIP/2.0\r\nAuthorization: Digest username=\"Alice_Martin\", response=\"0123abcd\"\r\nCSeq: 2 REGISTER"
        let redacted = LogRedactor.redact(trace)
        #expect(redacted.contains("Authorization: Digest <redacted>"))
        #expect(!redacted.contains("0123abcd"))
        #expect(redacted.contains("CSeq: 2 REGISTER"))
    }

    @Test func proxyAuthorizationIsHidden() {
        let redacted = LogRedactor.redact("INVITE sip:100@x SIP/2.0\nProxy-Authorization: Digest response=\"secret\"")
        #expect(!redacted.contains("secret"))
    }

    @Test func pushTokenKeepsOnlyItsStart() {
        let redacted = LogRedactor.redact("REGISTER sip:x SIP/2.0\r\nX-APP: abcdef0123456789abcdef0123456789abcdef\r\nExpires: 3600")
        #expect(redacted.contains("X-APP: abcdef…"))
        #expect(!redacted.contains("0123456789abcdef0123"))
        #expect(redacted.contains("Expires: 3600"))
    }

    @Test func srtpKeysAreHidden() {
        let redacted = LogRedactor.redact("v=0\r\na=crypto:1 AES_CM_128_HMAC_SHA1_80 inline:WVNfX19zZW1jdGwgKCkgewkyMjA7fQp9CnVubGVz|2^31\r\nm=audio")
        #expect(redacted.contains("a=crypto:1 AES_CM_128_HMAC_SHA1_80 inline:<redacted>"))
        #expect(!redacted.contains("WVNfX19z"))
    }

    @Test func dtmfKeysAreHidden() {
        #expect(LogRedactor.redact("Sending dtmf 5 on call 0x1234") == "Sending dtmf <redacted> on call 0x1234")
        #expect(!LogRedactor.redact("linphone_call_send_dtmfs(): 1234#").contains("1234#"))
        let info = LogRedactor.redact("INFO sip:x SIP/2.0\r\nContent-Type: application/dtmf-relay\r\n\r\nSignal=7\r\nDuration=250")
        #expect(info.contains("Signal=<redacted>"))
        #expect(!info.contains("Signal=7"))
    }
}

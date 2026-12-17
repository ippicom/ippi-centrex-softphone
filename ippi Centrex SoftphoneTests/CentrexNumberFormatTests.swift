//
//  CentrexNumberFormatTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CentrexNumberFormatTests {
    @Test(arguments: [
        ("101", "101"),
        ("  101  ", "101"),
        ("15", "15"),
        ("3949", "3949"),
        ("*31", "*31"),
        ("*310612345678", "*310612345678"),
        ("#21#", "#21#"),
        ("0612345678", "+33612345678"),
        ("06 12 34 56 78", "+33612345678"),
        ("06-12-34-56-78", "+33612345678"),
        ("+33 1 23 45 67 89", "+33123456789"),
        ("alice", "alice"),
        ("alice@entreprise.bx.ippi.com", "alice@entreprise.bx.ippi.com"),
    ])
    func dialDestination(input: String, expected: String) {
        #expect(CentrexNumberFormat.dialDestination(for: input) == expected)
    }

    /// Separators found in iPhone contacts (copied from the Phone app, other apps, the web)
    @Test(arguments: [
        ("06\u{00A0}12\u{00A0}34\u{00A0}56\u{00A0}78", "+33612345678"),
        ("06/12/34/56/78", "+33612345678"),
        ("\u{202D}+33 6 12 34 56 78\u{202C}", "+33612345678"),
        ("06\u{2011}12\u{2011}34\u{2011}56\u{2011}78", "+33612345678"),
        ("1\u{00A0}01", "101"),
    ])
    func dialDestinationStripsUnusualSeparators(input: String, expected: String) {
        #expect(CentrexNumberFormat.dialDestination(for: input) == expected)
    }

    @Test(arguments: [
        ("101", true),
        ("123456", true),
        ("1234567", false),
        ("+101", false),
        ("", false),
        ("10a", false),
    ])
    func isShortNumber(input: String, expected: Bool) {
        #expect(CentrexNumberFormat.isShortNumber(input) == expected)
    }

    @Test(arguments: [
        ("33612345678", "+33612345678"),
        ("0612345678", "0612345678"),
        ("101", "101"),
        ("+33612345678", "+33612345678"),
    ])
    func restoringPlus(stored: String, expected: String) {
        #expect(CentrexNumberFormat.restoringPlus(stored) == expected)
    }

    @Test(arguments: [
        ("33612345678", "+33612345678"),
        ("0612345678", "+33612345678"),
        ("101", "101"),
    ])
    func phonebookDialDestination(stored: String, expected: String) {
        #expect(CentrexNumberFormat.phonebookDialDestination(for: stored) == expected)
    }

    @Test func displayPhonebookNumber() {
        #expect(CentrexNumberFormat.displayPhonebookNumber("33612345678") == "+33 6 12 34 56 78")
        #expect(CentrexNumberFormat.displayPhonebookNumber("101") == "101")
    }

    @Test(arguments: [
        ("33612345678", "+33612345678"),
        ("+33612345678", "+33612345678"),
        ("0612345678", "+33612345678"),
        ("06 12 34 56 78", "+33612345678"),
        ("101", "101"),
    ])
    func matchKey(number: String, expected: String) {
        #expect(CentrexNumberFormat.matchKey(for: number) == expected)
    }

    @Test(arguments: [
        ("06 12 34 56 78", "33612345678"),
        ("+33 6 12 34 56 78", "33612345678"),
        ("0033612345678", "33612345678"),
        ("101", "101"),
        ("bureau", "bureau"),
    ])
    func phonebookFormat(input: String, expected: String) {
        #expect(CentrexNumberFormat.phonebookFormat(input) == expected)
    }

    @Test(arguments: [
        ("06 12 34 56 78", "+33612345678"),
        ("+33612345678", "+33612345678"),
        ("0033612345678", "+33612345678"),
    ])
    func forwardingFormatAccepts(input: String, expected: String) {
        #expect(CentrexNumberFormat.forwardingFormat(input) == expected)
    }

    @Test(arguments: ["101", "", "abc", "12"])
    func forwardingFormatRejects(input: String) {
        #expect(CentrexNumberFormat.forwardingFormat(input) == nil)
    }
}

//
//  SystemCallRequestTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Intents
import Testing
@testable import ippi_Centrex_Softphone

struct SystemCallRequestTests {
    private func intent(handle: String?) -> INStartCallIntent {
        let contacts = handle.map { value in
            [INPerson(personHandle: INPersonHandle(value: value, type: .phoneNumber), nameComponents: nil,
                      displayName: nil, image: nil, contactIdentifier: nil, customIdentifier: nil)]
        }
        return INStartCallIntent(callRecordFilter: nil, callRecordToCallBack: nil, audioRoute: .unknown,
                                 destinationType: .normal, contacts: contacts, callCapability: .audioCall)
    }

    @Test func numberFromRecentsIsDialedWithoutSeparators() {
        #expect(SystemCallRequest.destination(of: intent(handle: "06 12 34 56 78")) == CentrexNumberFormat.dialDestination(for: "06 12 34 56 78"))
    }

    @Test func extensionIsKept() {
        #expect(SystemCallRequest.destination(of: intent(handle: "101")) == "101")
    }

    @Test func intentWithoutContactGivesNothing() {
        #expect(SystemCallRequest.destination(of: intent(handle: nil)) == nil)
        #expect(SystemCallRequest.destination(of: intent(handle: "  ")) == nil)
    }
}

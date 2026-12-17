//
//  ScreenshotDemo.swift
//  ippi Centrex Softphone
//
//  App Store screenshots with made-up data (docs/app-store/README.md).
//  Debug builds only, and only when launched with `-screenshotDemo YES`:
//  never in Beta (TestFlight) or Release (App Store).
//

#if DEBUG
import Foundation

enum ScreenshotDemo {
    /// Screen to open at launch: `-screenshotScene call`
    enum Scene: String {
        case dialer, call, transfer, recents, contacts, voicemail, settings
        /// For the App Store video: goes through the tabs, then a call and its transfer sheet
        case tour
    }

    static var isActive: Bool {
        UserDefaults.standard.bool(forKey: "screenshotDemo")
    }

    static var scene: Scene {
        guard isActive else { return .dialer }
        return Scene(rawValue: UserDefaults.standard.string(forKey: "screenshotScene") ?? "") ?? .dialer
    }

    static var domain: String { l("entreprise.bx.ippi.com", "company.bx.ippi.com") }

    /// French or English made-up data, following the app language
    private static func l(_ french: String, _ english: String) -> String {
        isFrench ? french : english
    }

    static var account: Account {
        Account(username: l("Claire_Martin", "Laura_Scott"), domain: domain, displayName: l("Claire Martin", "Laura Scott"), registrationState: .registered)
    }

    /// Call shown on the call and transfer screens
    static var call: VoIPCall {
        var call = VoIPCall(
            remoteAddress: "sip:101@\(domain)",
            displayName: l("Thomas Bernard", "James Carter"),
            direction: .incoming,
            state: .connected
        )
        call.connectTime = Date().addingTimeInterval(-134)
        return call
    }

    /// Today at 9:41, the time of the status bar in the screenshots
    private static var now: Date {
        Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: Date()) ?? Date()
    }

    private static var isFrench: Bool {
        Locale.preferredLanguages.first?.hasPrefix("fr") ?? false
    }

    // MARK: - Data

    // Numbers reserved for fiction: 01 99 00 xx xx (ARCEP) in French,
    // 555-0100 to 555-0199 (NANP) in English
    private static var northwind: String { l("33199001020", "12125550120") }
    private static var mercer: String { l("33199001045", "12125550145") }
    private static var mark: String { l("33199001234", "14155550123") }
    private static var rachel: String { l("33199005678", "16465550156") }

    static var contacts: [PhonebookContact] {
        func user(_ id: Int, _ first: String, _ last: String, _ ext: String) -> PhonebookContact {
            PhonebookContact(
                id: "u\(id)", phonebookId: id, kind: .ipbxUser, firstName: first, lastName: last, company: "",
                numbers: [.init(serverId: nil, label: "", number: ext)],
                isMe: false, isOwner: false, isShared: false
            )
        }
        func external(_ id: Int, _ first: String, _ last: String, _ company: String, _ kind: PhonebookContact.Kind,
                      _ label: String, _ number: String, shared: Bool = false) -> PhonebookContact {
            PhonebookContact(
                id: "e\(id)", phonebookId: id, kind: kind, firstName: first, lastName: last, company: company,
                numbers: [.init(serverId: id * 10, label: label, number: number)],
                isMe: false, isOwner: kind == .externalContact, isShared: shared
            )
        }
        let office = l("Bureau", "Office")
        return [
            PhonebookContact(
                id: "me", phonebookId: 1, kind: .ipbxUser, firstName: l("Claire", "Laura"), lastName: l("Martin", "Scott"), company: "",
                numbers: [.init(serverId: nil, label: "", number: "104")],
                isMe: true, isOwner: true, isShared: false
            ),
            user(101, l("Thomas", "James"), l("Bernard", "Carter"), "101"),
            user(102, l("Sophie", "Emily"), l("Laurent", "Clarke"), "102"),
            user(103, l("Julien", "Daniel"), l("Moreau", "Wright"), "103"),
            user(105, l("Camille", "Olivia"), l("Petit", "Bennett"), "105"),
            user(106, l("Nicolas", "Michael"), l("Durand", "Hayes"), "106"),
            user(107, l("Émilie", "Sarah"), l("Roux", "Mitchell"), "107"),
            user(108, l("Antoine", "Andrew"), l("Lefèvre", "Collins"), "108"),
            user(109, l("Léa", "Hannah"), l("Garnier", "Brooks"), "109"),
            external(201, "", "", l("Atelier Dupont", "Northwind Design"), .companyContact, office, northwind),
            external(202, "", "", l("Cabinet Mercier", "Mercer & Partners"), .companyContact, office, mercer),
            external(203, l("Marc", "Mark"), l("Fontaine", "Foster"), "", .externalContact, l("Bureau", "Mobile"), mark),
            external(204, l("Isabelle", "Rachel"), l("Girard", "Turner"), l("Groupe Vasseur", "Vance Group"), .externalContact, l("Bureau", "Mobile"), rachel, shared: true),
        ]
    }

    /// The history and the voicemail give external numbers with a "+" (the phonebook without)
    static var history: [ServerCallRecord] {
        func record(_ minutesAgo: Double, _ duration: Int, _ direction: ServerCallRecord.Direction,
                    _ number: String) -> ServerCallRecord {
            ServerCallRecord(
                id: UUID().uuidString, date: now.addingTimeInterval(-minutesAgo * 60), duration: duration,
                direction: direction, remoteNumber: number, isInternal: number.count <= 4
            )
        }
        return [
            record(12, 134, .incoming, "101"),
            record(35, 0, .incoming, "+" + mark),
            record(70, 312, .outgoing, "+" + northwind),
            record(110, 45, .outgoing, "102"),
            record(150, 0, .incoming, "105"),
            record(17 * 60, 620, .incoming, "+" + rachel),
            record(18 * 60, 88, .outgoing, "103"),
            record(20 * 60, 203, .incoming, "+" + mercer),
            record(41 * 60, 37, .outgoing, "106"),
            record(43 * 60, 0, .incoming, "anonymous"),
            record(65 * 60, 412, .outgoing, "+" + mark),
        ]
    }

    static var voicemails: [VoicemailMessage] {
        return [
            VoicemailMessage(id: "v1", callerNumber: "+" + mark, callerName: l("Marc Fontaine", "Mark Foster"),
                             date: now.addingTimeInterval(-35 * 60), duration: 34, isNew: true),
            VoicemailMessage(id: "v2", callerNumber: "105", callerName: l("Camille Petit", "Olivia Bennett"),
                             date: now.addingTimeInterval(-150 * 60), duration: 18, isNew: true),
            VoicemailMessage(id: "v3", callerNumber: "+" + mercer, callerName: l("Cabinet Mercier", "Mercer & Partners"),
                             date: now.addingTimeInterval(-20 * 3600), duration: 52, isNew: false),
            VoicemailMessage(id: "v4", callerNumber: "anonymous", callerName: "",
                             date: now.addingTimeInterval(-43 * 3600), duration: 21, isNew: false),
        ]
    }

    static var settings: CentrexUserSettings {
        CentrexUserSettings(
            email: l("claire.martin@example.com", "laura.scott@example.com"),
            language: isFrench ? .french : .english,
            forwarding: .voicemail,
            timeZoneIdentifier: "Europe/Paris",
            extensionNumber: "104"
        )
    }
}

// MARK: - Services returning the made-up data

struct DemoPhonebookService: PhonebookServicing {
    func fetchContacts() async throws -> [PhonebookContact] { ScreenshotDemo.contacts }
    func addContact(_ request: AddPhonebookContactRequest) async throws {}
    func updateContact(_ request: UpdatePhonebookContactRequest) async throws {}
    func deleteContact(phonebookId: Int) async throws {}
}

struct DemoServerHistoryService: ServerHistoryServicing {
    func fetchRecords() async throws -> [ServerCallRecord] { ScreenshotDemo.history }
}

struct DemoVoicemailService: VoicemailServicing {
    func fetchMessages() async throws -> [VoicemailMessage] { ScreenshotDemo.voicemails }
    func fetchAudio(messageID: String) async throws -> Data { Data() }
    func deleteMessage(messageID: String) async throws {}
}

struct DemoUserSettingsService: UserSettingsServicing {
    func fetchSettings() async throws -> CentrexUserSettings { ScreenshotDemo.settings }
    func updateLanguage(_ language: CentrexLanguage) async throws {}
    func updateForwarding(_ forwarding: CentrexForwarding) async throws {}
    func updateEmail(_ email: String) async throws {}
}

struct DemoRTPEncryptionService: RTPEncryptionServicing {
    func fetchEnabled() async throws -> Bool { true }
    func setEnabled(_ enabled: Bool) async throws -> Bool { enabled }
}
#endif

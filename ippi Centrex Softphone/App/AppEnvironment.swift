//
//  AppEnvironment.swift
//  ippi Centrex Softphone
//
//  Created by ippi on 16/02/2026.
//

import Foundation
import SwiftUI
import CallKit
import AVFoundation
#if os(iOS)
import UIKit
import UserNotifications
import FirebaseCore
#endif

@MainActor
@Observable
final class AppEnvironment {
    // MARK: - Singleton
    static let shared = AppEnvironment()
    
    // MARK: - Managers
    let sipManager: SIPManager
    let callKitManager: CallKitManager
    let audioManager: AudioSessionManager
    #if os(iOS)
    let pushKitManager: PushKitManager
    let ringtonePlayer: RingtonePlayer
    #endif
    
    // MARK: - Services
    let callService: CallService
    let contactsService: ContactsService
    let callHistoryService: CallHistoryService
    /// Push token registration with the centrex (unavailable until the IVOZ API ships)
    let pushService: any CentrexPushServicing
    /// ipbx-user API (centrex end-user API) and what it feeds
    let centrexAPI: CentrexAPIClient
    let phonebookStore: PhonebookStore
    let userSettingsService: any UserSettingsServicing
    let rtpEncryptionService: any RTPEncryptionServicing
    let centrexSession: CentrexSession
    let serverHistoryStore: ServerHistoryStore
    let voicemailStore: VoicemailStore
    let voicemailPlayer = VoicemailPlayer()
    #if os(iOS)
    let crashReporting: CrashReportingService
    #endif
    
    // MARK: - State
    var isLoggedIn: Bool = false
    var isInitializing: Bool = true  // True until splash screen phase is complete
    var needsOnboarding: Bool = false
    var currentAccount: Account?

    /// Navigation target set by notification tap — consumed by MainTabView/MainSidebarView
    var pendingNavigation: NavigationTarget?

    /// Unseen missed call count, synced to App Group storage and app badge.
    var unseenMissedCallCount: Int {
        didSet {
            Self.sharedDefaults?.set(unseenMissedCallCount, forKey: Self.badgeCountKey)
            #if os(iOS)
            UNUserNotificationCenter.current().setBadgeCount(unseenMissedCallCount) { error in
                if let error {
                    Log.general.failure("Failed to set badge count: \(error.localizedDescription)")
                }
            }
            #endif
        }
    }

    /// Shared UserDefaults for App Group (NSE + main app)
    private static let sharedDefaults = UserDefaults(suiteName: Constants.AppGroup.identifier)
    private static let badgeCountKey = "unseenMissedCallCount"
    
    // Multi-call support: array of active calls
    var activeCalls: [VoIPCall] = []

    /// Message for the call screen after a failed transfer, merge or consultation call
    var callNotice: CallNotice?
    /// Message about a call that has ended (failed blind transfer), shown on the main screen
    var endedCallNotice: CallNotice?

    /// Calls mixed in the local conference (spec 9.4)
    var conferenceCalls: [VoIPCall] {
        activeCalls.filter { $0.isInConference && $0.state != .ended && $0.state != .error }
    }
    
    /// The currently focused/foreground call (for UI display)
    var currentCall: VoIPCall? {
        // Return the call that is connected or most recently active
        activeCalls.first { $0.state == .connected } ??
        activeCalls.first { $0.state != .paused && $0.state != .ended } ??
        activeCalls.first
    }
    
    /// Legacy compatibility - returns the current call (read-only, use updateOrAddCall/removeCall to modify)
    var activeCall: VoIPCall? {
        currentCall
    }
    
    // Pending incoming call from PushKit (to sync with SIP via callId)
    #if os(iOS)
    private(set) var pendingIncomingCallUUID: UUID?
    private(set) var pendingIncomingCallId: String?

    /// UUID of the incoming call whose ringtone is handled by CallKit.
    /// Set by PushKitManager when CallKit reports the call, cleared after processing in handleCallStateChange.
    /// Per-call to avoid suppressing ringtone for a second incoming call arriving in foreground.
    var callKitHandlingIncomingUUID: UUID?

    /// Periodic task that logs audio session state during the ringing phase,
    /// to diagnose reports of silent ringing with Bluetooth A2DP routes.
    private var ringingDiagnosticsTask: Task<Void, Never>?
    #endif
    
    // MARK: - Call Waiters (continuation-based, replaces polling)

    /// Continuations waiting for a specific call UUID to appear
    private var callWaiters: [UUID: CheckedContinuation<VoIPCall?, Never>] = [:]

    /// Wait for a call with the given UUID to appear, with timeout.
    /// Returns immediately if the call already exists.
    func waitForCall(uuid: UUID, timeout: TimeInterval = 15) async -> VoIPCall? {
        // Check if already available
        if let existing = call(for: uuid) { return existing }

        // Register a continuation that handleCallStateChange will resume
        return await withCheckedContinuation { continuation in
            callWaiters[uuid] = continuation

            // Schedule timeout to avoid hanging forever
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(timeout))
                guard let self else { return }
                // If still waiting, resume with nil
                if let waiter = callWaiters.removeValue(forKey: uuid) {
                    Log.callKit.call("waitForCall timed out for UUID: \(uuid)")
                    waiter.resume(returning: nil)
                }
            }
        }
    }

    /// Resume any continuation waiting for a call with the given UUID
    private func notifyCallWaiters(for call: VoIPCall) {
        if let waiter = callWaiters.removeValue(forKey: call.uuid) {
            Log.callKit.notice("waitForCall resolved: uuid=\(call.uuid.uuidString.prefix(8))…, state=\(call.state.displayText)")
            waiter.resume(returning: call)
        } else if !callWaiters.isEmpty && call.state == .incoming {
            // UUID mismatch: an incoming call arrived but waiters expect a different UUID
            // (e.g. duplicate push created a different CallKit UUID).
            // Resume all waiters with nil immediately so the fallback in
            // handleAnswerCall can grab this call before it's destroyed.
            let waitingFor = callWaiters.keys.map { $0.uuidString.prefix(8) }.joined(separator: ", ")
            Log.callKit.call("Incoming call (uuid=\(call.uuid.uuidString.prefix(8))…) but waiters expect: [\(waitingFor)…] — resuming waiters for fallback")
            let staleWaiters = callWaiters
            callWaiters.removeAll()
            for (_, waiter) in staleWaiters {
                waiter.resume(returning: nil)
            }
        }
    }

    // MARK: - Multi-Call Management

    /// Add or update a call in the active calls list
    func updateOrAddCall(_ call: VoIPCall) {
        if let index = activeCalls.firstIndex(where: { $0.uuid == call.uuid }) {
            activeCalls[index] = call
        } else {
            activeCalls.append(call)
        }
        // Resume any continuation waiting for this call UUID
        notifyCallWaiters(for: call)
    }
    
    /// Remove a call from the active calls list
    func removeCall(uuid: UUID) {
        activeCalls.removeAll { $0.uuid == uuid }
    }
    
    /// Get a specific call by UUID
    func call(for uuid: UUID) -> VoIPCall? {
        activeCalls.first { $0.uuid == uuid }
    }
    
    /// Check if there's a call on hold
    var hasCallOnHold: Bool {
        activeCalls.contains { $0.isOnHold || $0.state == .paused }
    }
    
    /// Get the call that's on hold (if any)
    var heldCall: VoIPCall? {
        activeCalls.first { $0.isOnHold || $0.state == .paused }
    }
    
    /// Number of active calls
    var activeCallCount: Int {
        activeCalls.filter { $0.state != .ended && $0.state != .error }.count
    }

    // MARK: - Initialization
    
    private init() {
        // Configure Firebase before CrashReportingService accesses Crashlytics
        #if os(iOS)
        FirebaseApp.configure()
        self.crashReporting = CrashReportingService.shared
        #endif

        self.unseenMissedCallCount = Self.sharedDefaults?.integer(forKey: Self.badgeCountKey) ?? 0

        // Initialize managers
        self.sipManager = SIPManager()
        self.callKitManager = CallKitManager()
        self.audioManager = AudioSessionManager()
        #if os(iOS)
        self.pushKitManager = PushKitManager()
        self.ringtonePlayer = RingtonePlayer()
        #endif

        // Initialize services
        self.callService = CallService()
        self.contactsService = ContactsService()
        self.callHistoryService = CallHistoryService()
        let centrexAPI = CentrexAPIClient(credentials: { try KeychainService.shared.getCredentials() })
        self.centrexAPI = centrexAPI
        self.pushService = CentrexAPIPushService(client: centrexAPI)
        let centrexSession = CentrexSession()
        self.centrexSession = centrexSession
        #if DEBUG
        if ScreenshotDemo.isActive {
            // App Store screenshots: made-up data, nothing sent to the API or saved
            self.phonebookStore = PhonebookStore(
                service: DemoPhonebookService(),
                cache: PhonebookCache(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("demo-phonebook.json"))
            )
            self.userSettingsService = DemoUserSettingsService()
            self.rtpEncryptionService = DemoRTPEncryptionService()
            self.serverHistoryStore = ServerHistoryStore(service: DemoServerHistoryService())
            self.voicemailStore = VoicemailStore(service: DemoVoicemailService())
            setupConnections()
            Log.general.warning("Screenshot demo mode")
            return
        }
        #endif
        self.phonebookStore = PhonebookStore(
            service: CentrexPhonebookService(client: centrexAPI),
            cache: PhonebookCache(fileURL: PhonebookCache.defaultURL),
            sharedDefaults: UserDefaults(suiteName: Constants.AppGroup.identifier)
        )
        self.userSettingsService = CentrexUserSettingsService(client: centrexAPI)
        self.rtpEncryptionService = CentrexRTPEncryptionService(client: centrexAPI)
        self.serverHistoryStore = ServerHistoryStore(
            service: CentrexServerHistoryService(client: centrexAPI, session: centrexSession)
        )
        self.voicemailStore = VoicemailStore(
            service: CentrexVoicemailService(client: centrexAPI, session: centrexSession)
        )
        
        // Setup connections between components
        setupConnections()

        // Before anything reads the Keychain (restore, PushKit wake-up)
        discardSessionOfOtherPlatform()

        #if os(iOS)
        setupPushTokenRefresh()
        #endif

        Log.general.success("AppEnvironment initialized")
    }
    
    /// An account saved by a build of the other platform (TestFlight installed over an Xcode build,
    /// or the reverse) would REGISTER on one platform and call the API of the other: forget it
    /// locally, without any API call, and show the login screen.
    private func discardSessionOfOtherPlatform() {
        guard let credentials = try? KeychainService.shared.getCredentials(),
              !CentrexAPIEnvironment.current.owns(sipDomain: credentials.domain) else { return }
        Log.general.warning("Stored account \(credentials.domain) is not on \(CentrexAPIEnvironment.current.rawValue) — logging out locally")

        // Synchronously, so that no restore or push wake-up registers with it
        try? KeychainService.shared.deleteCredentials()
        // Push tokens and choice belong to the other platform
        UserDefaults.standard.removeObject(forKey: "lastVoipToken")
        UserDefaults.standard.removeObject(forKey: "lastApnsToken")
        UserDefaults.standard.set(false, forKey: "pushNotificationsEnabled")

        Task { await clearLocalSession() }
    }

    // MARK: - Setup
    
    private func setupConnections() {
        // Connect CallKit to SIP manager
        callKitManager.delegate = callService

        // Caller names: the centrex phonebook first, then the iPhone contacts
        contactsService.externalNameLookup = { [weak self] number in
            self?.phonebookStore.name(forNumber: number)
        }
        
        // Connect SIP manager callbacks
        sipManager.onRegistrationStateChanged = { [weak self] state in
            self?.handleRegistrationStateChange(state)
        }

        sipManager.onCallStateChanged = { [weak self] call in
            self?.handleCallStateChange(call)
        }

        sipManager.onTransferStateChanged = { [weak self] uuid, state in
            self?.callService.handleTransferStateChanged(callID: uuid, state: state)
        }

        sipManager.onCallCreatedByTransfer = { [weak self] call in
            self?.callService.declareCallCreatedByTransfer(call)
        }

        #if os(iOS)
        audioManager.onRouteChanged = { [weak self] route in
            self?.crashReporting.updateAudioRoute(route)
        }
        #endif
    }
    
    // MARK: - Registration

    /// Shared SIP registration: initialize, register, update account state
    private func registerWithCredentials(username: String, password: String, domain: String) throws {
        try sipManager.initialize()
        try sipManager.register(username: username, password: password, domain: domain)
        currentAccount = Account(username: username, domain: domain, registrationState: .progress)
        isLoggedIn = true
    }

    /// Pending credentials to save after registration succeeds
    private var pendingCredentials: StoredCredentials?
    /// After an API refusal, how long SIP may still register (15 × 200 ms = 3 s)
    private static let apiRefusalGraceTicks = 15
    /// Verdict of the API on the credentials of the login in progress
    private var loginCredentialCheck: CentrexAPIClient.CredentialCheck = .unknown

    func login(username: String, password: String, domain: String) async throws {
        Log.general.call("Attempting login for \(username)@\(domain)")

        // A failed attempt stops its SIP stack in the background: wait for the end of it,
        // so the new stack never starts on top of the old one
        await sipManager.shutdownAsync()

        // Store credentials temporarily — only persisted to Keychain after SIP auth succeeds
        let credentials = StoredCredentials(username: username, password: password, domain: domain)
        pendingCredentials = credentials
        SIPConnectionChoice().isDisabledByUser = false

        // SIP decides. The API only speeds up a refusal: the SIP server answers an unknown user
        // with a 404 that liblinphone never reports, so without it that case waits for the
        // timeout. An API that is down or slow changes nothing, and an API refusal still leaves
        // SIP a short grace period, in case the two platforms ever disagree on an account.
        loginCredentialCheck = .unknown
        let apiCheck = Task { [centrexAPI] in
            let verdict = await centrexAPI.checkCredentials(credentials)
            if !Task.isCancelled { self.loginCredentialCheck = verdict }
        }
        defer { apiCheck.cancel() }
        // The SIP server refused the credentials (401, 403, 404): nothing to unregister then.
        // Any other failure (timeout, 408, 5xx, API refusal) keeps the unregister, in case a
        // REGISTER went through without the app hearing about it.
        var refusedBySIP = false
        var apiRefusalGraceTicks = 0

        // Initialize and register SIP, but DON'T set isLoggedIn yet —
        // LoginView must stay visible with spinner until registration completes.
        do {
            try sipManager.initialize()
            try sipManager.register(username: username, password: password, domain: domain)
            currentAccount = Account(username: username, domain: domain, registrationState: .progress)

            // Wait for SIP registration to complete (success or failure), 30 s max
            var didRegister = false
            for _ in 0..<150 {
                let state = currentAccount?.registrationState
                if state == .registered {
                    didRegister = true
                    break
                }
                if state == .failed {
                    let code = sipManager.lastRegistrationError?.code ?? 0
                    refusedBySIP = [401, 403, 404].contains(code)
                    throw SIPError.registrationFailed
                }
                if loginCredentialCheck == .rejected {
                    apiRefusalGraceTicks += 1
                    if apiRefusalGraceTicks > Self.apiRefusalGraceTicks {
                        Log.general.call("Login refused by the API (AUTHENTICATION_FAILED), no SIP answer")
                        throw SIPError.registrationFailed
                    }
                }
                try await Task.sleep(for: .milliseconds(200))
            }
            if !didRegister {
                throw SIPError.registrationFailed
            }
        } catch {
            // The login screen stays: stop the SIP stack and its retries, otherwise a later
            // retry could register this account behind the login screen. The error shows right
            // away; the stack stops in the background and the next login waits for it.
            Log.general.call("Login failed — stopping the SIP stack in the background")
            pendingCredentials = nil
            currentAccount = nil
            let unregister = !refusedBySIP
            Task { await sipManager.shutdownAsync(unregister: unregister) }
            throw error
        }

        // Now transition: set onboarding flag BEFORE isLoggedIn so ContentView
        // goes directly to OnboardingView, not the dialer.
        #if os(iOS)
        needsOnboarding = true
        crashReporting.setUser(username)
        #endif
        isLoggedIn = true
        #if os(iOS)
        refreshPushHeaderIfNeeded()  // a VoIP token delivered while login was waiting
        #endif

        // Centrex data: time zone and extension, phonebook (caller names), voicemails
        Task { await refreshCentrexData() }
    }
    
    func completeOnboarding() {
        needsOnboarding = false
    }

    func logout() async {
        Log.general.call("Logging out")

        // Full shutdown: waits for core to finish async tasks before continuing.
        // Done before disable-apn: the unregister (Expires: 0) still carries X-APP,
        // which makes the server recreate the push entry.
        await sipManager.shutdownAsync()

        // Disable push on server before losing credentials (best-effort: don't block logout)
        #if os(iOS)
        if pushService.isAvailable {
            try? await disablePushOnServer()
        }
        pushKitManager.unregister()
        UserDefaults.standard.set(false, forKey: "pushNotificationsEnabled")
        #endif
        await clearLocalSession()
    }

    /// Local part of the logout: credentials, account data and caches, no server call
    private func clearLocalSession() async {
        SIPConnectionChoice().isDisabledByUser = false

        // Disable SRTP so next login starts unencrypted
        UserDefaults.standard.set(false, forKey: Constants.UserDefaultsKeys.srtpEnabled)

        // Delete credentials from Keychain
        try? KeychainService.shared.deleteCredentials()

        // Purge local call history and missed-call badge: the next account
        // (possibly another centrex user on the same iPhone) must not see them
        await callHistoryService.clearAll()
        unseenMissedCallCount = 0
        // Missed-call notifications would otherwise be imported into the next account's history
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        // Logs hold this account's numbers and SIP traces (export included)
        LogFileManager.shared.deleteAllLogs()

        // Forget the centrex API session and phonebook (memory and disk).
        // delete-token is not called: it would also log the user out of the webphone.
        centrexAPI.forgetToken()
        phonebookStore.clear()
        voicemailPlayer.stop()
        voicemailStore.clear()
        serverHistoryStore.clear()
        centrexSession.reset()

        currentAccount = nil
        isLoggedIn = false

        #if os(iOS)
        crashReporting.setUser(nil)
        #endif
    }
    
    private(set) var isTogglingConnection = false
    /// Longest the status button waits for the push API before going on (seconds)
    private static let pushAPIWait: Double = 5

    /// Toggle SIP connection (status button). Turning it off is remembered (SIPConnectionChoice)
    /// and also stops push: the user no longer wants to be called. Turning it back on
    /// takes the login path: enable-apn, then a REGISTER carrying X-APP.
    func toggleConnection() async throws {
        // A second tap while the first one is still running (unregister, push API) is ignored
        guard !isTogglingConnection else { return }
        isTogglingConnection = true
        defer { isTogglingConnection = false }
        let state = currentAccount?.registrationState ?? .none
        if state == .registered {
            Log.general.call("SIP connection turned off by the user")
            SIPConnectionChoice().isDisabledByUser = true
            await sipManager.unregisterAndWait()
            // After the unregister: its Expires: 0 still carries X-APP and would recreate the push entry
            #if os(iOS)
            if pushService.isAvailable, UserDefaults.standard.bool(forKey: "pushNotificationsEnabled") {
                // Not waited for beyond 5 s either: the unregister is done, disable-apn finishes on its own
                let disable = Task { try? await disablePushOnServer() }
                if await TaskDeadline.value(of: disable, within: Self.pushAPIWait) == nil {
                    Log.pushKit.warning("disable-apn still running after \(Self.pushAPIWait) s — not waiting")
                }
            }
            #endif
        } else if state == .none || state == .cleared || state == .failed {
            Log.general.call("SIP connection turned on by the user")
            SIPConnectionChoice().isDisabledByUser = false
            let credentials = try KeychainService.shared.getCredentials()
            #if os(iOS)
            if pushService.isAvailable, UserDefaults.standard.bool(forKey: "pushNotificationsEnabled") {
                // Push stays best-effort: the connection comes back even if enable-apn fails.
                // A slow API is not waited for beyond 5 s: enable-apn
                // goes on in the background and the next REGISTER refresh carries X-APP anyway.
                let push = Task { await enablePushNotifications() }
                switch await TaskDeadline.value(of: push, within: Self.pushAPIWait) {
                case .failed(let reason):
                    Log.pushKit.failure("Push not restored with the connection: \(reason)")
                case nil:
                    Log.pushKit.warning("enable-apn still running after \(Self.pushAPIWait) s — reconnecting without waiting")
                default:
                    break
                }
            }
            #endif
            // The SIP stack may be stopped (connection off at launch): initialize then register
            try registerWithCredentials(
                username: credentials.username,
                password: credentials.password,
                domain: credentials.domain
            )
        }
    }

    /// Try to restore session from saved credentials
    private var isRestoringSession = false
    
    /// Initialize app with splash screen: minimum 1.25s display, then go to login or dialer
    func initializeApp() async {
        Log.general.call("initializeApp() started")
        
        // Start timer for minimum splash duration
        let splashStart = Date()
        let minimumSplashDuration: TimeInterval = 1.25

        #if DEBUG
        if ScreenshotDemo.isActive {
            currentAccount = ScreenshotDemo.account
            isLoggedIn = true
            needsOnboarding = false
            await refreshCentrexData()
            await serverHistoryStore.refresh()
            await preloadContacts()
            if ScreenshotDemo.scene == .call || ScreenshotDemo.scene == .transfer {
                activeCalls = [ScreenshotDemo.call]
            }
            isInitializing = false
            return
        }
        #endif

        // Try to restore session
        await restoreSession()

        // Centrex data (the on-disk phonebook is already loaded for caller names)
        if isLoggedIn {
            Task { await refreshCentrexData() }
        }

        // Note: PushKit + APNs re-registration at launch is handled by ippi_Centrex_SoftphoneApp.init()

        // Preload contacts for caller ID / history reconciliation
        await preloadContacts()
        
        // Ensure minimum splash duration
        let elapsed = Date().timeIntervalSince(splashStart)
        if elapsed < minimumSplashDuration {
            let remaining = minimumSplashDuration - elapsed
            try? await Task.sleep(for: .seconds(remaining))
        }
        
        #if os(iOS)
        await processPendingNotifications()
        #endif

        // Mark initialization complete - this will dismiss splash screen
        isInitializing = false
        Log.general.call("initializeApp() complete - isLoggedIn=\(isLoggedIn)")
    }
    
    /// Preload contacts phone index for caller ID (lightweight — no thumbnails)
    private func preloadContacts() async {
        // Only load if permission already granted (don't prompt during splash)
        guard contactsService.isAuthorized else {
            Log.contacts.call("Contacts not authorized, skipping preload")
            return
        }

        do {
            try await contactsService.preloadPhoneIndex()
        } catch {
            Log.contacts.failure("Failed to preload contacts phone index", error: error)
        }
    }
    
    func restoreSession() async {
        Log.general.call("restoreSession() called - isLoggedIn=\(isLoggedIn), registrationState=\(sipManager.registrationState.rawValue), isRestoringSession=\(isRestoringSession)")
        
        // Prevent multiple concurrent restore attempts
        guard !isRestoringSession else {
            Log.general.call("Session restore already in progress, skipping")
            return
        }
        
        // Skip if already logged in and actively registered (allow retry from idle/failed states)
        let state = sipManager.registrationState
        let needsRegistration = !isLoggedIn || state == .none || state == .cleared || state == .failed
        guard needsRegistration else {
            Log.general.call("Already logged in and registered, skipping restore")
            return
        }
        
        // Connection turned off by the user: show the account as disconnected, no REGISTER
        if SIPConnectionChoice().isDisabledByUser {
            Log.general.call("SIP connection turned off by the user — not registering")
            if !isLoggedIn, let credentials = try? KeychainService.shared.getCredentials() {
                currentAccount = Account(username: credentials.username, domain: credentials.domain, registrationState: .cleared)
                isLoggedIn = true
                #if os(iOS)
                crashReporting.setUser(credentials.username)
                #endif
            }
            return
        }

        isRestoringSession = true
        defer { isRestoringSession = false }
        
        Log.general.call("Attempting to restore session - passed all guards")
        
        do {
            let credentials = try KeychainService.shared.getCredentials()
            Log.general.call("Retrieved credentials for: \(credentials.username)")

            try registerWithCredentials(
                username: credentials.username,
                password: credentials.password,
                domain: credentials.domain
            )

            #if os(iOS)
            crashReporting.setUser(credentials.username)
            #endif

            Log.general.success("Session restored for \(credentials.username)")
        } catch KeychainError.itemNotFound {
            Log.general.call("No stored credentials found - showing login")
        } catch {
            Log.general.failure("Failed to restore session", error: error)
        }
    }
    
    // MARK: - Audio encryption

    /// Aligns the media encryption on the server value. The centrex is strict both ways
    /// (Terminals.rtpEncryption, read by the SIP server on each initial INVITE): a mismatch makes calls fail.
    /// On error, the last known value stays.
    func syncRTPEncryption() async {
        do {
            applyRTPEncryption(try await rtpEncryptionService.fetchEnabled())
        } catch is CancellationError {
        } catch {
            Log.centrex.failure("Could not read the audio encryption setting, keeping the current one", error: error)
        }
    }

    /// Changes the setting on the server, then applies the value it stored
    func setRTPEncryption(_ enabled: Bool) async throws {
        applyRTPEncryption(try await rtpEncryptionService.setEnabled(enabled))
    }

    private func applyRTPEncryption(_ enabled: Bool) {
        let key = Constants.UserDefaultsKeys.srtpEnabled
        if UserDefaults.standard.bool(forKey: key) != enabled {
            Log.centrex.call("Audio encryption \(enabled ? "enabled" : "disabled") on the server")
        }
        UserDefaults.standard.set(enabled, forKey: key)
        sipManager.updateMediaEncryption(enabled)
    }

    // MARK: - Centrex data

    /// After login, at launch and back to the foreground: time zone and extension (show-user),
    /// voicemails (then every 10 minutes while active), phonebook
    func refreshCentrexData() async {
        await syncRTPEncryption()
        if let settings = try? await userSettingsService.fetchSettings() {
            if let identifier = settings.timeZoneIdentifier, let timeZone = TimeZone(identifier: identifier) {
                centrexSession.timeZone = timeZone
            }
            if let extensionNumber = settings.extensionNumber, !extensionNumber.isEmpty {
                centrexSession.extensionNumber = extensionNumber
            }
        }
        if centrexSession.extensionNumber == nil {
            centrexSession.extensionNumber = phonebookStore.me?.extensionNumber
        }
        voicemailStore.startPolling()
        await phonebookStore.refresh()
    }

    // MARK: - Event Handlers
    
    private func handleRegistrationStateChange(_ state: SIPRegistrationState) {
        Log.sip.call("Registration state changed: \(state.rawValue)")
        currentAccount?.registrationState = state

        #if os(iOS)
        crashReporting.updateSIPState(state)
        if state == .failed {
            crashReporting.recordSIPError(
                NSError(domain: "SIP", code: -1, userInfo: [NSLocalizedDescriptionKey: "Registration failed"]),
                context: "registration"
            )
        }
        #endif

        // Persist credentials only after successful registration
        if state == .registered, let credentials = pendingCredentials {
            do {
                try KeychainService.shared.saveCredentials(credentials)
                Log.general.success("Credentials saved after successful registration")
            } catch {
                Log.general.failure("Failed to save credentials after registration", error: error)
            }
            pendingCredentials = nil
        } else if state == .failed, pendingCredentials != nil {
            Log.general.call("Clearing pending credentials after registration failure")
            pendingCredentials = nil
        }

        #if os(iOS)
        // A VoIP token delivered while the REGISTER was in progress is sent now
        if state == .registered {
            refreshPushHeaderIfNeeded()
        }
        #endif
    }
    
    private func handleCallStateChange(_ call: VoIPCall) {
        Log.sip.call("Call state changed: \(call.uuid) -> \(call.state.displayText)")

        // A call takes over the audio session: stop any voicemail playback without
        // releasing the session (the ringtone or the call owns it now)
        if call.state != .ended && call.state != .error {
            voicemailPlayer.interruptForCall()
        }

        switch call.state {
        case .connected:
            #if os(iOS)
            ringtonePlayer.stopRinging()
            stopRingingDiagnostics()
            #endif

            // Answered with the microphone refused (outgoing calls are blocked before dialing):
            // the call goes on, but the user must know the other side hears nothing
            // (once per call: a call resumed from hold connects again)
            if AVAudioApplication.shared.recordPermission == .denied,
               microphoneNoticeShown.insert(call.uuid).inserted {
                Log.audio.warning("Call connected without microphone permission")
                callNotice = .microphoneDenied
            }

            // Report to CallKit that outgoing call is now connected
            if call.direction == .outgoing {
                callKitManager.reportOutgoingCallConnected(uuid: callService.callKitUUID(for: call.uuid))
                Log.callKit.call("Reported outgoing call connected to CallKit: \(call.uuid)")
            }
            updateOrAddCall(call)

        case .ended, .error:
            #if os(iOS)
            ringtonePlayer.stopRinging()
            stopRingingDiagnostics()
            #endif

            // Report call ended to CallKit
            // CallKit knows the call under its own UUID when the answer went through the
            // UUID fallback (push and SIP gave different UUIDs)
            let reason: CXCallEndedReason = call.state == .error ? .failed : .remoteEnded
            let callKitUUID = callService.callKitUUID(for: call.uuid)
            callKitManager.reportCallEnded(uuid: callKitUUID, reason: reason)
            callService.forgetCallKitMapping(forSIPUUID: call.uuid)
            Log.callKit.call("Reported call ended to CallKit: \(callKitUUID)\(callKitUUID != call.uuid ? " (SIP \(call.uuid))" : "")")

            #if os(iOS)
            if call.state == .error {
                crashReporting.recordCallError(
                    NSError(domain: "Call", code: -1, userInfo: [NSLocalizedDescriptionKey: "Call failed"]),
                    callUUID: call.uuid
                )
            }
            #endif

            // Save to history
            Task {
                await callHistoryService.addEntry(from: call)
            }

            // Remove from active calls
            removeCall(uuid: call.uuid)

            // A message about these calls must not show up on the next call screen
            if activeCallCount == 0 {
                callNotice = nil
            }
            
            #if os(iOS)
            if activeCallCount == 0 {
                // CallKit deactivates the session it gave (handleAudioSessionDeactivated). The app
                // only deactivates a session it activated itself: a call answered or placed without
                // CallKit (CallKit refused it, simulator), or audio taken back after a GSM call.
                if audioManager.isActivatedByApp {
                    sipManager.activateAudioSession(false)
                    try? audioManager.deactivateSession()
                }

                // If app is in background, shut down SIP entirely — push will handle incoming calls
                if UIApplication.shared.applicationState == .background {
                    Log.general.call("All calls ended in background - shutting down SIP")
                    shutdownSIPForBackground()
                } else {
                    refreshPushHeaderIfNeeded()  // skipped during the call
                }
            }
            #endif
            
        case .incoming:
            if endedBeforeInvite.remove(call.uuid) != nil {
                Log.general.call("Declining the INVITE of a pushed call already ended by the user")
                if callKitHandlingIncomingUUID == call.uuid {
                    callKitHandlingIncomingUUID = nil
                }
                try? sipManager.hangup(call: call)
                break
            }
            updateOrAddCall(call)

            #if os(iOS)
            let callKitHandlesThis = callKitHandlingIncomingUUID == call.uuid
            if callKitHandlesThis {
                callKitHandlingIncomingUUID = nil
            } else if !callKitManager.isKnownToCallKit(call.uuid) {
                // INVITE received over the open SIP connection before (or without) its push:
                // report it to CallKit like every call, so it rings with the iOS UI
                reportIncomingCallToCallKit(call)
            }
            #endif

        default:
            updateOrAddCall(call)
        }

        callService.trackCallStateChange(call)

        #if os(iOS)
        crashReporting.updateCallState(currentCall)
        crashReporting.updateCallCount(activeCallCount)
        #endif
    }
    
    #if os(iOS)
    /// Report an INVITE that arrived without a push to CallKit. If iOS refuses it, ring in the app
    /// instead (foreground only), so the call is never silent.
    private func reportIncomingCallToCallKit(_ call: VoIPCall) {
        let handle = SIPAddressHelper.displayableUser(from: call.remoteAddress)
        let name = call.displayName ?? contactsService.findContactName(for: handle)
        Task {
            do {
                try await callKitManager.reportIncomingCall(uuid: call.uuid, handle: handle, hasVideo: false, callerName: name)
                Log.general.call("Incoming call without push reported to CallKit: \(call.uuid)")
                // The caller may have hung up while iOS was registering the call
                if !activeCalls.contains(where: { $0.uuid == call.uuid && $0.state != .ended && $0.state != .error }) {
                    callKitManager.reportCallEnded(uuid: call.uuid, reason: .remoteEnded)
                    Log.general.call("Call ended before CallKit showed it — ending it in CallKit too")
                }
            } catch {
                Log.general.failure("CallKit refused the incoming call, ringing in the app", error: error)
                guard UIApplication.shared.applicationState == .active,
                      activeCalls.contains(where: { $0.uuid == call.uuid && $0.state == .incoming }) else { return }
                let otherCallInProgress = activeCalls.contains {
                    $0.uuid != call.uuid && $0.state != .ended && $0.state != .error && $0.state != .incoming
                }
                ringtonePlayer.startRinging(duringCall: otherCallInProgress)
            }
        }
    }

    /// Sync badge counter from shared storage (NSE may have incremented it).
    func syncBadgeFromSharedStorage() {
        let sharedCount = Self.sharedDefaults?.integer(forKey: Self.badgeCountKey) ?? 0
        if sharedCount != unseenMissedCallCount {
            Log.general.call("Syncing badge from shared storage: \(unseenMissedCallCount) → \(sharedCount)")
            unseenMissedCallCount = sharedCount
        }
    }

    /// Sync badge from shared storage and process delivered missed-call notifications into history.
    /// An account is saved on this iPhone (logged in, or about to be restored at launch)
    var hasStoredAccount: Bool { (try? KeychainService.shared.getCredentials()) != nil }

    func processPendingNotifications() async {
        // Logged out: the notifications belong to no account (logout removes them anyway).
        // Keychain rather than isLoggedIn: at launch this runs before the session is restored.
        guard hasStoredAccount else { return }
        syncBadgeFromSharedStorage()
        await callHistoryService.processMissedCallNotifications()
    }

    /// Set pending incoming call info (from PushKit, before SIP call arrives)
    func setPendingIncomingCall(uuid: UUID, callId: String?) {
        Log.general.call("Setting pending incoming call UUID: \(uuid), callId: \(callId ?? "nil")")
        pendingIncomingCallUUID = uuid
        pendingIncomingCallId = callId
        sipManager.setPendingIncomingCall(uuid: uuid, callId: callId)
    }

    /// How long a pushed call may ring without its SIP INVITE (same as SIPManager's pending TTL)
    static let pushedCallInviteDeadline: Double = 30

    /// A pushed call whose INVITE never comes (caller hung up before the iPhone registered,
    /// server unreachable) would ring on the CallKit screen until the user dismisses it.
    func endPushedCallIfNoInvite(uuid: UUID) {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Self.pushedCallInviteDeadline))
            guard let self else { return }
            guard PushedCallDeadline.shouldEnd(
                knownToCallKit: callKitManager.isKnownToCallKit(uuid),
                hasConnected: callKitManager.hasConnected(uuid),
                hasSIPCall: callService.hasSIPCall(forCallKitUUID: uuid),
                waitingForInvite: sipManager.isWaitingForInvite(of: uuid)
            ) else { return }
            endUnmatchedPushedCall(uuid, reason: "no INVITE after \(Int(Self.pushedCallInviteDeadline)) s")
        }
    }

    /// iOS asks for a call (Phone app Recents, Siri). At launch the session is still being
    /// restored: wait for the registration (10 s max) before dialing.
    func startCallRequestedBySystem(_ activity: NSUserActivity, source: String) {
        guard let destination = SystemCallRequest.destination(in: activity) else {
            Log.general.warning("Call requested by iOS (\(source), \(activity.activityType)) without a destination")
            return
        }
        startCallRequestedBySystem(destination: destination, source: "\(source), \(activity.activityType)")
    }

    /// Same request delivered twice (intent handler, then the activity): one call only
    private var lastSystemCallRequest: (destination: String, date: Date)?

    func startCallRequestedBySystem(destination: String, source: String) {
        if let last = lastSystemCallRequest, last.destination == destination, Date().timeIntervalSince(last.date) < 5 {
            Log.general.call("Call requested by iOS (\(source)) — duplicate, ignored")
            return
        }
        lastSystemCallRequest = (destination, Date())
        Log.general.call("Call requested by iOS (\(source))")
        Task {
            var attempts = 0
            while !(isLoggedIn && sipManager.registrationState == .registered), attempts < 50 {
                attempts += 1
                try? await Task.sleep(for: .milliseconds(200))
            }
            guard isLoggedIn, sipManager.registrationState == .registered else {
                Log.general.failure("Call requested by iOS dropped — not connected")
                return
            }
            do {
                _ = try await callService.dial(destination)
            } catch {
                Log.general.failure("Call requested by iOS failed", error: error)
            }
        }
    }

    /// Longest a push wake-up waits for the encryption setting before registering (seconds)
    private static let encryptionSyncWait: Double = 2

    /// Calls already warned about the refused microphone
    private var microphoneNoticeShown: Set<UUID> = []

    /// Pushed calls the user declined or hung up before their INVITE arrived: the INVITE is declined
    private var endedBeforeInvite: Set<UUID> = []

    /// The user ended a pushed call whose INVITE hasn't arrived: decline it when it comes,
    /// instead of letting it ring unseen while the caller hears it ring
    func pushedCallEndedBeforeInvite(_ uuid: UUID) {
        Log.general.call("Pushed call \(uuid.uuidString.prefix(8))… ended before its INVITE — it will be declined")
        endedBeforeInvite.insert(uuid)
        stopRingingDiagnostics()
        if let waiter = callWaiters.removeValue(forKey: uuid) {
            waiter.resume(returning: nil)
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Self.pushedCallInviteDeadline))
            self?.endedBeforeInvite.remove(uuid)
        }
    }

    private func endUnmatchedPushedCall(_ uuid: UUID, reason: String) {
        Log.general.warning("Ending pushed call \(uuid.uuidString.prefix(8))…: \(reason)")
        stopRingingDiagnostics()
        callKitManager.reportCallEnded(uuid: uuid, reason: .unanswered)
        if pendingIncomingCallUUID == uuid {
            clearPendingIncomingCall()
        }
        if callKitHandlingIncomingUUID == uuid {
            callKitHandlingIncomingUUID = nil
        }
    }

    /// Clear pending incoming call info (after call is matched)
    func clearPendingIncomingCall() {
        pendingIncomingCallUUID = nil
        pendingIncomingCallId = nil
        sipManager.clearPendingIncomingCall()
    }

    #if os(iOS)
    /// Start periodic audio-state logging during the ringing phase.
    /// Only runs when verbose logging is enabled — gated to avoid prod log spam.
    /// Used to diagnose silent-ringtone reports on Bluetooth A2DP routes.
    func startRingingDiagnostics() {
        guard LogFileManager.shared.isVerboseLogging else { return }
        ringingDiagnosticsTask?.cancel()
        Log.audio.info("Ringing diagnostics: start — should be audible from now on")
        audioManager.logAudioSessionState()
        ringingDiagnosticsTask = Task { @MainActor [weak self] in
            var tick = 1
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                if Task.isCancelled { break }
                Log.audio.info("Ringing diagnostics tick \(tick) — still expecting audible ringtone")
                self?.audioManager.logAudioSessionState()
                tick += 1
            }
        }
    }

    func stopRingingDiagnostics() {
        guard ringingDiagnosticsTask != nil else { return }
        ringingDiagnosticsTask?.cancel()
        ringingDiagnosticsTask = nil
        Log.audio.info("Ringing diagnostics: stop")
    }
    #endif

    // MARK: - Push Token Management

    /// REGISTER again when the REGISTER doesn't carry the X-APP it should: a VoIP token delivered
    /// after it was built or renewed, or push turned off (header to remove). The push server
    /// matches the wake-up REGISTER with the pending call through X-APP.
    /// Same path as a launch (new account built with the header). Never during a call, a pushed
    /// call waiting for its INVITE, a connection toggle, while the user turned the connection off,
    /// or while a REGISTER is in progress (two parallel REGISTERs unregister each other) —
    /// the `.registered` transition, login and the end of the last call call this again.
    func refreshPushHeaderIfNeeded() {
        guard !isRefreshingPushHeader, sipManager.pushHeaderIsOutdated() else { return }
        guard canRegisterAgainForPushHeader, let credentials = try? KeychainService.shared.getCredentials() else {
            Log.sip.call("X-APP outdated — will be sent at the next REGISTER")
            return
        }
        isRefreshingPushHeader = true
        let removesPushEntry = sipManager.isSendingPushHeader
            && !UserDefaults.standard.bool(forKey: "pushNotificationsEnabled")
        Log.sip.call(removesPushEntry ? "Push off — registering again without X-APP" : "New VoIP token — registering again with X-APP")
        Task {
            defer { isRefreshingPushHeader = false }
            // Clean unregister first (as for a password change): the old account's "cleared"
            // must not arrive after the new account's "registered"
            await sipManager.unregisterAndWait()
            // The unregister (Expires: 0) still carried X-APP and recreated the push entry
            if removesPushEntry {
                try? await pushService.disablePush()
            }
            // Logged out, connection turned off, or someone else registered meanwhile
            guard isLoggedIn, !SIPConnectionChoice().isDisabledByUser,
                  sipManager.registrationState == .cleared || sipManager.registrationState == .none else { return }
            do {
                try sipManager.register(username: credentials.username, password: credentials.password, domain: credentials.domain)
            } catch {
                Log.sip.failure("Could not register again for the X-APP header", error: error)
            }
        }
    }
    private var isRefreshingPushHeader = false

    private var canRegisterAgainForPushHeader: Bool {
        isLoggedIn
            && sipManager.registrationState == .registered
            && !sipManager.hasActiveCall
            // SIPManager's pending call: cleared when the INVITE matches, expires otherwise
            // (AppEnvironment's own pendingIncomingCallUUID is never cleared after a match)
            && !sipManager.isWaitingForPushedCall
            && !isTogglingConnection
            && !SIPConnectionChoice().isDisabledByUser
    }

    /// Background shutdown. If the REGISTER still carries X-APP while push is off (the re-register
    /// couldn't run), its Expires: 0 recreates the push entry: call disable-apn once it is done.
    func shutdownSIPForBackground() {
        guard sipManager.isSendingPushHeader, !UserDefaults.standard.bool(forKey: "pushNotificationsEnabled") else {
            sipManager.shutdown()
            return
        }
        Log.sip.call("Push off but REGISTER still carries X-APP — disable-apn after the shutdown")
        let backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "disable-apn after shutdown")
        Task {
            await sipManager.shutdownAsync()
            try? await pushService.disablePush()
            UIApplication.shared.endBackgroundTask(backgroundTask)
        }
    }

    /// Settings push switch off: disable-apn, stop PushKit, then REGISTER without X-APP
    /// (the account's REGISTER would otherwise keep recreating the push entry).
    func disablePushNotifications() async throws {
        do {
            try await disablePushOnServer()
        } catch CentrexPushError.missingToken {
            // This iPhone registered nothing on the server: nothing to disable there
        }
        pushKitManager.unregister()
        UserDefaults.standard.removeObject(forKey: "lastVoipToken")
        UserDefaults.standard.removeObject(forKey: "lastApnsToken")
        UserDefaults.standard.set(false, forKey: "pushNotificationsEnabled")
        refreshPushHeaderIfNeeded()
    }

    /// Wire up callback to resync backend when iOS refreshes push tokens
    private func setupPushTokenRefresh() {
        // X-APP header of the REGISTER: follows every VoIP token, even when it reaches us
        // after the first REGISTER (first launch, login) or changes
        pushKitManager.onVoipTokenUpdate = { [weak self] _ in
            self?.refreshPushHeaderIfNeeded()
        }
        pushKitManager.onTokenRefresh = { [weak self] voipToken, apnsToken in
            // Skip resync if push is unavailable or disabled, missing credentials, or APNs token unavailable —
            // avoids overwriting a valid token with an empty string
            guard let self,
                  self.pushService.isAvailable,
                  UserDefaults.standard.bool(forKey: "pushNotificationsEnabled"),
                  !SIPConnectionChoice().isDisabledByUser,
                  (try? KeychainService.shared.getCredentials()) != nil,
                  let apnsToken else {
                Log.pushKit.call("Token refresh skipped — push unavailable or disabled, missing credentials, or APNs token unavailable")
                return
            }
            let pushService = self.pushService
            Task {
                do {
                    try await pushService.enablePush(voipToken: voipToken, standardToken: apnsToken)
                    Log.pushKit.success("Push tokens resynced with server after refresh")
                } catch {
                    Log.pushKit.failure("Failed to resync push tokens after refresh", error: error)
                }
            }
        }
    }

    // MARK: - Push Notifications

    enum PushEnableResult {
        case success
        case notificationsDenied  // VoIP works but standard notifications denied
        case failed(String)
    }

    func enablePushNotifications() async -> PushEnableResult {
        guard pushService.isAvailable else {
            return .failed(String(localized: "settings.push.error.enable"))
        }
        // Push was off and enabling fails: don't leave PushKit registered (iOS would keep
        // delivering pushes to an app that doesn't expect them)
        let wasEnabled = UserDefaults.standard.bool(forKey: "pushNotificationsEnabled")
        let result = await registerAndEnablePush()
        if !wasEnabled, !UserDefaults.standard.bool(forKey: "pushNotificationsEnabled") {
            Log.pushKit.call("Push not enabled — unregistering PushKit")
            pushKitManager.unregister()
        }
        return result
    }

    private func registerAndEnablePush() async -> PushEnableResult {

        // Register for VoIP pushes (no permission needed)
        pushKitManager.registerForVoIPPushes()

        // Request APNs standard notifications (shows permission dialog if not determined)
        let status = await pushKitManager.registerForAPNs()

        // Wait for both tokens (polling 200ms, max 10s)
        for _ in 0..<50 {
            if pushKitManager.voipTokenString != nil && pushKitManager.apnsTokenString != nil {
                break
            }
            try? await Task.sleep(for: .milliseconds(200))
        }

        guard let voipToken = pushKitManager.voipTokenString,
              let standardToken = pushKitManager.apnsTokenString else {
            Log.pushKit.failure("Tokens not available after waiting")
            return .failed(String(localized: "settings.push.error.enable"))
        }

        // If notifications were denied, don't register push on server.
        // The user must first enable notifications in iOS Settings.
        if status == .denied {
            return .notificationsDenied
        }

        // Connection turned off by the user: keep the preference, enable-apn will run when
        // the connection comes back (toggleConnection)
        if SIPConnectionChoice().isDisabledByUser {
            UserDefaults.standard.set(true, forKey: "pushNotificationsEnabled")
            return .success
        }

        do {
            try await pushService.enablePush(voipToken: voipToken, standardToken: standardToken)
            UserDefaults.standard.set(true, forKey: "pushNotificationsEnabled")
            // The REGISTER was built without X-APP while push was off: add it now
            refreshPushHeaderIfNeeded()
        } catch {
            Log.pushKit.failure("Failed to enable push on server", error: error)
            return .failed(String(localized: "settings.push.error.enable"))
        }

        return .success
    }

    /// Disable push on server. Throws on failure so callers can decide how to handle it.
    func disablePushOnServer() async throws {
        // disable-apn removes the account's tokens on every platform: only call it when this
        // iPhone registered some (token in memory, or persisted if PushKit was already unregistered)
        guard pushKitManager.voipTokenString != nil
                || UserDefaults.standard.string(forKey: "lastVoipToken") != nil else {
            Log.pushKit.warning("Push not disabled on server — this iPhone never registered a token")
            throw CentrexPushError.missingToken
        }
        try await pushService.disablePush()
        // Purge persisted tokens after successful server-side disable
        UserDefaults.standard.removeObject(forKey: "lastVoipToken")
        UserDefaults.standard.removeObject(forKey: "lastApnsToken")
    }

    /// Wake up SIP stack for incoming call (called from PushKit)
    func wakeUpForIncomingCall() async {
        Log.general.call("Waking up for incoming call (registrationState=\(sipManager.registrationState), isLoggedIn=\(isLoggedIn))")

        // Connection turned off by the user: a push sent before disable-apn took effect.
        // CallKit already shows the call (iOS requires it): end it instead of registering.
        if SIPConnectionChoice().isDisabledByUser {
            Log.general.call("SIP connection turned off by the user — ending the pushed call")
            stopRingingDiagnostics()
            if let uuid = pendingIncomingCallUUID {
                // Not .unanswered: the user chose not to be called, it isn't a missed call
                callKitManager.reportCallEnded(uuid: uuid, reason: .remoteEnded)
                clearPendingIncomingCall()
            }
            callKitHandlingIncomingUUID = nil
            return
        }

        // The setting may have changed in the webphone while the app was closed, and the centrex
        // refuses a mismatch. With SRTP mandatory, liblinphone even answers 488 to a plain-RTP
        // INVITE before the app sees it (the pushed call would ring in the void): the REGISTER
        // below waits for the value, 2 s at most.
        let encryptionSync = Task { await syncRTPEncryption() }

        // If SIP is already initialized and registered, just refresh
        if sipManager.registrationState == .registered {
            sipManager.wakeUp()
            return
        }

        // If registration is already in progress (e.g. restoreSession or duplicate push),
        // don't create a second registration — that causes two parallel REGISTERs
        // which fight each other and both end up unregistering.
        // Check isInitialized (true after initialize(), false after shutdown()) to catch
        // the case where restoreSession already started registration but the async
        // registrationState callback hasn't fired yet.
        if sipManager.isInitialized || sipManager.registrationState == .progress {
            Log.general.call("SIP already initialized or registering — skipping duplicate wake-up")
            return
        }

        // Otherwise, need to re-initialize and register
        if await TaskDeadline.value(of: encryptionSync, within: Self.encryptionSyncWait) == nil {
            Log.centrex.warning("Audio encryption setting not read within \(Self.encryptionSyncWait) s — registering with the last known value")
        }
        // Someone else (session restore) may have started registering during the wait
        if sipManager.isInitialized || sipManager.registrationState == .progress {
            Log.general.call("SIP started registering during the encryption check — skipping duplicate wake-up")
            return
        }
        do {
            let credentials = try KeychainService.shared.getCredentials()

            try registerWithCredentials(
                username: credentials.username,
                password: credentials.password,
                domain: credentials.domain
            )

            Log.general.success("SIP stack woken up for incoming call")
        } catch KeychainError.itemNotFound {
            Log.general.failure("No credentials available for incoming call")
            if let uuid = pendingIncomingCallUUID {
                endUnmatchedPushedCall(uuid, reason: "no credentials")
            }
        } catch {
            Log.general.failure("Failed to wake up SIP stack", error: error)
            if let uuid = pendingIncomingCallUUID {
                endUnmatchedPushedCall(uuid, reason: "SIP wake-up failed")
            }
        }
    }
    #endif
}

// MARK: - Environment Key

private struct AppEnvironmentKey: EnvironmentKey {
    static let defaultValue = AppEnvironment.shared
}

extension EnvironmentValues {
    var appEnvironment: AppEnvironment {
        get { self[AppEnvironmentKey.self] }
        set { self[AppEnvironmentKey.self] = newValue }
    }
}

// MARK: - Navigation Target

enum NavigationTarget: Equatable {
    case history
}

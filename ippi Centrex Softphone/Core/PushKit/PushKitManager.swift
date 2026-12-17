//
//  PushKitManager.swift
//  ippi Centrex Softphone
//
//  Created by ippi on 16/02/2026.
//

#if os(iOS)
import Foundation
import PushKit
import UIKit
import UserNotifications

@MainActor
final class PushKitManager: NSObject {
    // MARK: - Properties
    
    private var registry: PKPushRegistry?
    private(set) var voipToken: Data?
    private(set) var apnsToken: Data?
    
    /// Notification authorization status
    enum NotificationStatus {
        case notDetermined
        case authorized
        case denied
        case provisional
    }
    
    private(set) var notificationStatus: NotificationStatus = .notDetermined

    /// Called when a token is refreshed by the system — used to resync with backend
    var onTokenRefresh: ((_ voipToken: String, _ apnsToken: String?) -> Void)?

    /// Called on every VoIP token iOS delivers (first one included), nil when iOS invalidates it — keeps the REGISTER X-APP header current
    var onVoipTokenUpdate: ((_ voipToken: String?) -> Void)?
    
    // MARK: - Initialization
    
    override init() {
        super.init()
        Log.pushKit.success("PushKitManager initialized")
    }
    
    // MARK: - VoIP Push Registration
    
    func registerForVoIPPushes() {
        Log.pushKit.call("Registering for VoIP pushes")
        
        registry = PKPushRegistry(queue: .main)
        registry?.delegate = self
        registry?.desiredPushTypes = [.voIP]
    }
    
    // MARK: - APNs Standard Registration
    
    /// Map UNAuthorizationStatus to our NotificationStatus enum
    private func mapAuthorizationStatus(_ status: UNAuthorizationStatus) -> NotificationStatus {
        switch status {
        case .notDetermined: return .notDetermined
        case .authorized: return .authorized
        case .denied: return .denied
        case .provisional: return .provisional
        case .ephemeral: return .authorized
        @unknown default: return .denied
        }
    }

    /// Request notification permission and register for APNs
    func registerForAPNs() async -> NotificationStatus {
        Log.pushKit.call("Registering for APNs standard notifications")
        #if DEBUG
        // Screenshots: no permission alert over the screen
        if ScreenshotDemo.isActive { return .authorized }
        #endif

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        if settings.authorizationStatus == .notDetermined {
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                notificationStatus = granted ? .authorized : .denied
                Log.pushKit.success("Notification permission: \(granted ? "granted" : "denied")")
            } catch {
                Log.pushKit.failure("Failed to request notification permission", error: error)
                notificationStatus = .denied
            }
        } else {
            notificationStatus = mapAuthorizationStatus(settings.authorizationStatus)
        }

        // Register for remote notifications to get APNs token (regardless of permission status)
        UIApplication.shared.registerForRemoteNotifications()

        return notificationStatus
    }

    /// Check current notification authorization status without requesting
    func checkNotificationStatus() async -> NotificationStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationStatus = mapAuthorizationStatus(settings.authorizationStatus)
        return notificationStatus
    }
    
    /// Called by AppDelegate when APNs token is received
    func didRegisterForRemoteNotifications(deviceToken: Data) {
        let oldToken = apnsTokenString
        apnsToken = deviceToken
        Log.pushKit.success("Received APNs token")

        let newToken = Self.formatToken(deviceToken)
        let voipFallback = voipTokenString ?? UserDefaults.standard.string(forKey: "lastVoipToken")
        handleTokenUpdate(kind: "apns", oldTokenString: oldToken, newToken: newToken, counterpartToken: voipFallback)
    }
    
    /// Called by AppDelegate when APNs registration fails
    func didFailToRegisterForRemoteNotifications(error: Error) {
        Log.pushKit.failure("Failed to register for APNs", error: error)
        apnsToken = nil
    }
    
    func unregister() {
        Log.pushKit.call("Unregistering from VoIP pushes")
        registry?.desiredPushTypes = []
        registry = nil
        voipToken = nil
        
        UIApplication.shared.unregisterForRemoteNotifications()
        apnsToken = nil
    }
    
    // MARK: - Token Formatting

    private nonisolated static func formatToken(_ token: Data) -> String {
        token.map { String(format: "%02.2hhx", $0) }.joined()
    }

    var voipTokenString: String? {
        guard let token = voipToken else { return nil }
        return Self.formatToken(token)
    }

    var apnsTokenString: String? {
        guard let token = apnsToken else { return nil }
        return Self.formatToken(token)
    }

    // Legacy compatibility
    var pushToken: Data? { voipToken }
    var tokenString: String? { voipTokenString }

    // MARK: - Token Change Detection

    /// Persist a new token string and notify `onTokenRefresh` if the token changed.
    /// `kind` is "voip" or "apns" (used for UserDefaults key and logging).
    /// `counterpartToken` is the other token to pass alongside in the refresh callback.
    private func handleTokenUpdate(
        kind: String,
        oldTokenString: String?,
        newToken: String,
        counterpartToken: String?
    ) {
        let persistKey = kind == "voip" ? "lastVoipToken" : "lastApnsToken"
        let previousToken = oldTokenString ?? UserDefaults.standard.string(forKey: persistKey)
        UserDefaults.standard.set(newToken, forKey: persistKey)

        // A first token (none persisted, e.g. after a logout purged it) counts as new: onTokenRefresh
        // applies its own guards (push enabled, credentials) before calling enable-apn
        guard previousToken != newToken else { return }

        let voip = kind == "voip" ? newToken : counterpartToken
        let apns = kind == "apns" ? newToken : counterpartToken
        guard let voip else { return }

        Log.pushKit.call("\(kind.uppercased()) token changed — notifying for backend resync")
        onTokenRefresh?(voip, apns)
    }
}

// MARK: - PKPushRegistryDelegate

extension PushKitManager: PKPushRegistryDelegate {
    nonisolated func pushRegistry(_ registry: PKPushRegistry, didUpdate pushCredentials: PKPushCredentials, for type: PKPushType) {
        guard type == .voIP else { return }
        
        let token = pushCredentials.token
        Log.pushKit.success("Received VoIP push token")
        
        Task { @MainActor in
            let oldToken = self.voipTokenString
            self.voipToken = token
            let newToken = Self.formatToken(token)
            let apnsFallback = self.apnsTokenString ?? UserDefaults.standard.string(forKey: "lastApnsToken")
            self.handleTokenUpdate(kind: "voip", oldTokenString: oldToken, newToken: newToken, counterpartToken: apnsFallback)
            self.onVoipTokenUpdate?(newToken)
        }
    }
    
    nonisolated func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
        guard type == .voIP else { return }
        
        Log.pushKit.call("VoIP push token invalidated")
        
        Task { @MainActor in
            self.voipToken = nil
            // The persisted copy would keep being announced in X-APP: drop it and register
            // again without the header (a new token, if iOS gives one, brings it back)
            UserDefaults.standard.removeObject(forKey: "lastVoipToken")
            self.onVoipTokenUpdate?(nil)
        }
    }
    
    /// iOS 26.4+: iOS tells whether this push must be reported to CallKit (`mustReport`).
    /// When this method exists, iOS 26.4+ calls it instead of the one below.
    @available(iOS 26.4, *)
    nonisolated func pushRegistry(
        _ registry: PKPushRegistry,
        didReceiveIncomingVoIPPushWith payload: PKPushPayload,
        metadata: PKVoIPPushMetadata,
        withCompletionHandler completion: @escaping () -> Void
    ) {
        handleVoIPPush(payload, mustReport: metadata.mustReport, completion: completion)
    }

    /// Before iOS 26.4
    nonisolated func pushRegistry(
        _ registry: PKPushRegistry,
        didReceiveIncomingPushWith payload: PKPushPayload,
        for type: PKPushType,
        completion: @escaping () -> Void
    ) {
        guard type == .voIP else {
            completion()
            return
        }
        handleVoIPPush(payload, mustReport: nil, completion: completion)
    }

    /// `mustReport`: iOS's answer on 26.4+, nil before (we then decide ourselves)
    private nonisolated func handleVoIPPush(
        _ payload: PKPushPayload,
        mustReport: Bool?,
        completion: @escaping () -> Void
    ) {
        Log.pushKit.call("Received VoIP push notification (mustReport: \(mustReport.map(String.init) ?? "n/a, before iOS 26.4"))")
        
        let payloadDict = payload.dictionaryPayload as? [String: Any] ?? [:]
        
        Log.pushKit.debug("VoIP push payload: \(payloadDict)")
        
        // Parse payload to extract caller info.
        // "from" can be a SIP URI ("sip:06...@domain") or a plain number.
        let rawFrom = payloadDict["from"] as? String ?? payloadDict["caller"] as? String ?? "Unknown"
        let callerHandle = SIPAddressHelper.extractPhoneNumber(from: rawFrom)
        let pushCallerName = payloadDict["caller_name"] as? String ?? payloadDict["display_name"] as? String
        let pushCallId = payloadDict["callId"] as? String ?? payloadDict["call-id"] as? String

        // PKPushRegistry is configured with queue: .main, so this callback runs on the main thread.
        // Verify this assumption explicitly — if it ever changes, we crash here with a clear message
        // rather than a confusing assumeIsolated trap.
        dispatchPrecondition(condition: .onQueue(.main))

        let (isAppActive, hasActiveCall, callKitManager, displayName, existingCallUUID, existingKnownToCallKit) = MainActor.assumeIsolated {
            let env = AppEnvironment.shared

            // Resolve display name: local contact > push payload name > formatted number
            let name: String? = env.contactsService.findContactName(for: callerHandle)
                ?? pushCallerName
                ?? {
                    let formatted = PhoneNumberFormatter.format(callerHandle)
                    return formatted != callerHandle ? formatted : nil
                }()

            // Check if SIP already received this call (INVITE arrived before push)
            let existingUUID = env.sipManager.existingUUID(forCallId: pushCallId)

            return (
                UIApplication.shared.applicationState == .active,
                env.activeCallCount > 0,
                env.callKitManager,
                name,
                existingUUID,
                existingUUID.map { env.callKitManager.isKnownToCallKit($0) } ?? false
            )
        }

        // Every call goes through CallKit, app in the foreground included (same screens, Recents,
        // Dynamic Island and GSM handling whatever the app state). The INVITE may have arrived
        // first over the open SIP connection and already been reported: nothing more to do, unless
        // iOS 26.4+ insists (mustReport true), where a duplicate report is harmless.
        if existingKnownToCallKit && mustReport != true {
            Log.pushKit.call("Call already reported to CallKit from its INVITE — not reporting the push again")
            completion()
            return
        }

        // iOS 26.4+: nothing to report, app not in the foreground and no call in progress —
        // the push arrived too late (network delay), the call is most likely over
        if mustReport == false && !isAppActive && !hasActiveCall {
            Log.pushKit.call("Late VoIP push (mustReport false, no call in progress) — not reporting it")
            completion()
            return
        }

        // Reuse existing UUID if SIP already resolved this call, otherwise generate new one.
        // Also check if there's already a pending call with the same callId (duplicate push)
        // to avoid overwriting the pending UUID with a new one.
        let existingPendingUUID: UUID? = MainActor.assumeIsolated {
            let env = AppEnvironment.shared
            if let pushCallId, pushCallId == env.pendingIncomingCallId, let pending = env.pendingIncomingCallUUID {
                return pending
            }
            return nil
        }
        let callUUID = existingCallUUID ?? existingPendingUUID ?? UUID()
        if existingCallUUID != nil {
            Log.pushKit.call("SIP call already exists for callId — reusing UUID: \(callUUID)")
        } else if existingPendingUUID != nil {
            Log.pushKit.call("Duplicate push for same callId — reusing pending UUID: \(callUUID)")
        }

        // Set pending call UUID SYNCHRONOUSLY (we're on main thread) so it's available
        // when the SIP INVITE arrives — avoids race condition with Task scheduling
        if existingCallUUID == nil && existingPendingUUID == nil {
            MainActor.assumeIsolated {
                AppEnvironment.shared.setPendingIncomingCall(uuid: callUUID, callId: pushCallId)
            }
        }

        // Tell AppEnvironment that CallKit is handling the ringtone for this specific call,
        // so we don't play our own foreground ringtone on top of CallKit's.
        MainActor.assumeIsolated {
            AppEnvironment.shared.callKitHandlingIncomingUUID = callUUID
        }

        // Report to CallKit IMMEDIATELY (required for PushKit or app will be terminated)
        callKitManager.reportIncomingCallSync(
            uuid: callUUID,
            handle: callerHandle,
            hasVideo: false,
            callerName: displayName
        ) { error in
            // Call completion AFTER CallKit has been notified
            completion()

            if error == nil {
                // Continue setup in background
                Task { @MainActor in
                    AppEnvironment.shared.endPushedCallIfNoInvite(uuid: callUUID)
                    AppEnvironment.shared.startRingingDiagnostics()
                    await AppEnvironment.shared.wakeUpForIncomingCall()
                }
            } else {
                Log.pushKit.failure("Failed to report incoming call to CallKit", error: error!)
            }
        }
    }
}
#endif

//
//  SystemCallRequest.swift
//  ippi Centrex Softphone
//

import Foundation
import Intents

/// A call asked by iOS: tapping one of our calls in the Phone app's Recents (CallKit puts them
/// there), Siri, or a contact card. iOS hands over an INStartCallIntent.
enum SystemCallRequest {
    static let activityType = "INStartCallIntent"
    /// Older name, still sent by some iOS paths
    static let audioActivityType = "INStartAudioCallIntent"

    /// The number or extension to call, nil if the activity carries none
    static func destination(in activity: NSUserActivity) -> String? {
        switch activity.interaction?.intent {
        case let intent as INStartCallIntent:
            return destination(of: intent)
        case let intent?:
            guard let value = (intent as? LegacyCallIntent)?.contacts?.first?.personHandle?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
            return CentrexNumberFormat.dialDestination(for: value)
        default:
            return nil
        }
    }

    static func destination(of intent: INStartCallIntent) -> String? {
        guard let value = intent.contacts?.first?.personHandle?.value?
            .trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return CentrexNumberFormat.dialDestination(for: value)
    }
}

/// In-app handling of INStartCallIntent (declared in INIntentsSupported): iOS asks the app
/// itself, then brings it to the foreground with the call request
final class StartCallIntentHandler: NSObject, INStartCallIntentHandling {
    func handle(intent: INStartCallIntent) async -> INStartCallIntentResponse {
        if let destination = SystemCallRequest.destination(of: intent) {
            await MainActor.run { AppEnvironment.shared.startCallRequestedBySystem(destination: destination, source: "intent") }
        }
        return INStartCallIntentResponse(code: .continueInApp, userActivity: nil)
    }
}

/// INStartAudioCallIntent is deprecated since iOS 13, but some iOS paths still send it. Reading
/// its contacts through this protocol keeps the deprecated type out of the calling code, and the
/// conformance, marked deprecated, raises no warning.
private protocol LegacyCallIntent {
    var contacts: [INPerson]? { get }
}

@available(iOS, deprecated: 13.0)
extension INStartAudioCallIntent: LegacyCallIntent {}

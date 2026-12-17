//
//  ConferenceParticipantsView.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// Conference (spec 9.4): each participant with their own hang-up button
struct ConferenceParticipantsView: View {
    let participants: [VoIPCall]
    let name: (VoIPCall) -> String
    let onHangUp: (UUID) -> Void

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.ippiBlue.opacity(0.15))
                    .frame(width: 100, height: 100)
                Image(systemName: "person.3.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(Color.ippiBlue)
            }

            Text("call.conference")
                .font(.title)
                .fontWeight(.semibold)

            VStack(spacing: 10) {
                ForEach(participants) { call in
                    HStack(spacing: 12) {
                        Image(systemName: "person.fill")
                            .foregroundStyle(Color.ippiBlue)
                        Text(name(call))
                            .font(.body)
                            .lineLimit(1)
                        Spacer()
                        Button {
                            onHangUp(call.uuid)
                        } label: {
                            Image(systemName: "phone.down.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Color.red)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("call.hangup"))
                        .accessibilityValue(Text(name(call)))
                    }
                }
            }
            .padding(.horizontal, 32)
        }
    }
}

//
//  RetryRow.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// "X indisponible · Réessayer" row shown in a list when an API call failed:
/// the same everywhere (Réglages, Contacts, Messagerie, Historique), with a spinner while retrying
struct RetryRow: View {
    let title: LocalizedStringKey
    let isLoading: Bool
    let retry: () async -> Void

    var body: some View {
        Button {
            Task { await retry() }
        } label: {
            HStack {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .frame(width: 24)
                Text(title)
                    .foregroundStyle(.primary)
                Spacer()
                if isLoading {
                    ProgressView()
                } else {
                    Text("common.retry")
                        .foregroundStyle(Color.ippiBlue)
                }
            }
        }
        .disabled(isLoading)
    }
}

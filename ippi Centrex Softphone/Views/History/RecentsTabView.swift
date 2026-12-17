//
//  RecentsTabView.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// Récents: calls of this iPhone (local history) or all calls of the extension (centrex history)
struct RecentsTabView: View {
    private enum Source: Hashable {
        case iPhone, server
    }

    @State private var source: Source = .iPhone
    /// One search bar for both sources, so it stays put when switching (as in Contacts)
    @State private var searchText = ""

    init() {
        #if DEBUG
        if ScreenshotDemo.isActive { _source = State(initialValue: .server) }
        #endif
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker(selection: $source) {
                Text("history.source.iphone").tag(Source.iPhone)
                Text("history.source.server").tag(Source.server)
            } label: {
                EmptyView()
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            switch source {
            case .iPhone:
                CallHistoryView(sharedSearchText: searchText)
            case .server:
                ServerHistoryListView(searchText: searchText)
            }
        }
        .background { AppBackgroundGradient() }
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: String(localized: "history.search"))
    }
}

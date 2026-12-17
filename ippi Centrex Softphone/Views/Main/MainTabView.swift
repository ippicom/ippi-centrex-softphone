//
//  MainTabView.swift
//  ippi Centrex Softphone
//
//  Created by ippi on 16/02/2026.
//

import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: Tab = .dialer
    @Environment(\.appEnvironment) private var environment
    
    // Reset to dialer tab when view appears (after login)
    init() {
        _selectedTab = State(initialValue: .dialer)
        #if DEBUG
        switch ScreenshotDemo.scene {
        case .recents: _selectedTab = State(initialValue: .history)
        case .contacts: _selectedTab = State(initialValue: .contacts)
        case .voicemail: _selectedTab = State(initialValue: .voicemail)
        case .settings: _selectedTab = State(initialValue: .settings)
        default: break
        }
        #endif
    }
    
    enum Tab: CaseIterable {
        case dialer
        case history
        case contacts
        case voicemail
        case settings
        
        var icon: String {
            switch self {
            case .dialer: return "circle.grid.3x3.fill"
            case .history: return "clock.fill"
            case .contacts: return "person.crop.circle.fill"
            case .voicemail: return "recordingtape"
            case .settings: return "gearshape.fill"
            }
        }
        
        var label: String {
            switch self {
            case .dialer: return String(localized: "tab.dialer")
            case .history: return String(localized: "tab.history")
            case .contacts: return String(localized: "tab.contacts")
            case .voicemail: return String(localized: "tab.voicemail")
            case .settings: return String(localized: "tab.settings")
            }
        }
    }
    
    var body: some View {
        TabView(selection: $selectedTab) {
            DialerView()
                .tabItem {
                    Label(Tab.dialer.label, systemImage: Tab.dialer.icon)
                }
                .tag(Tab.dialer)
            
            NavigationStack {
                RecentsTabView()
            }
            .tabItem {
                Label(Tab.history.label, systemImage: Tab.history.icon)
            }
            .tag(Tab.history)
            .badge(environment.unseenMissedCallCount)
            
            NavigationStack {
                ContactsTabView()
            }
            .tabItem {
                Label(Tab.contacts.label, systemImage: Tab.contacts.icon)
            }
            .tag(Tab.contacts)

            NavigationStack {
                VoicemailListView()
            }
            .tabItem {
                Label(Tab.voicemail.label, systemImage: Tab.voicemail.icon)
            }
            .tag(Tab.voicemail)
            .badge(environment.voicemailStore.unreadCount)
            
            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label(Tab.settings.label, systemImage: Tab.settings.icon)
            }
            .tag(Tab.settings)
        }
        .fullScreenCover(isPresented: hasActiveCallBinding) {
            ActiveCallView()
                .presentationBackground(Color.appGroupedBackground)
        }
        .alert(
            environment.endedCallNotice?.message ?? "",
            isPresented: Binding(
                get: { environment.endedCallNotice != nil && environment.activeCallCount == 0 },
                set: { if !$0 { environment.endedCallNotice = nil } }
            )
        ) {
            Button("common.ok", role: .cancel) {}
        }
        #if DEBUG
        .task {
            guard ScreenshotDemo.scene == .tour else { return }
            // Same order as the screenshots: keypad, call, transfer, then the tabs
            try? await Task.sleep(for: .seconds(2.5))
            environment.activeCalls = [ScreenshotDemo.call]
            try? await Task.sleep(for: .seconds(6.5)) // call, then the transfer sheet (ActiveCallView)
            selectedTab = .history // hidden behind the call, shown when it ends
            environment.activeCalls = []
            for tab in [Tab.contacts, .voicemail, .settings] {
                try? await Task.sleep(for: .seconds(2.5))
                withAnimation { selectedTab = tab }
            }
        }
        #endif
        .onChange(of: selectedTab) { _, newTab in
            if newTab == .history {
                environment.unseenMissedCallCount = 0
            }
        }
        .onChange(of: environment.unseenMissedCallCount) { _, newCount in
            if selectedTab == .history && newCount > 0 {
                environment.unseenMissedCallCount = 0
            }
        }
        .onChange(of: environment.pendingNavigation) { _, target in
            guard let target else { return }
            switch target {
            case .history: selectedTab = .history
            }
            environment.pendingNavigation = nil
        }
    }
    
    private var hasActiveCallBinding: Binding<Bool> {
        Binding(
            get: { environment.activeCallCount > 0 },
            set: { _ in }
        )
    }
}

#Preview {
    MainTabView()
}

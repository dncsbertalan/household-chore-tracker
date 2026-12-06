//
//  RootView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 07..
//

import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @Environment(\.locale) private var locale


    var body: some View {
        @Bindable var appState = appState
        
        if !appState.isAuthenticated {
            WelcomeMainView()
        } else {
            TabView(selection: $appState.selectedTab) {
                HouseholdTabView()
                    .id(appState.sessionRevision)
                    .tabItem { Label("tab.name.household", systemImage: "house") }
                    .tag(AppState.Tab.household)
                
                ChoreTabView()
                    .tabItem { Label("tab.name.chores", systemImage: "checklist") }
                    .tag(AppState.Tab.chores)
                
                ProfileTabView()
                    .tabItem { Label("tab.name.profile", systemImage: "person") }
                    .tag(AppState.Tab.profile)
            }
            // Recreate screen models so stored validation messages also use the new language.
            .id(locale)
            .task(id: appState.sessionRevision) {
                await appState.loadCurrentUser(from: container.currentUserRepository)
            }
        }
    }
}

private let previewAppState: AppState = {
    let appState = AppState()
    appState.isAuthenticated = true
    return appState
}()

#Preview("logged in") {
    RootView()
        .environment(previewAppState)
        .environment(\.container, DependencyContainer.mock())
}

#Preview {
    RootView()
        .environment(AppState())
        .environment(\.container, DependencyContainer.mock())
}

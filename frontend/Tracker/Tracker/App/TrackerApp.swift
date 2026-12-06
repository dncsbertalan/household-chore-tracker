//
//  TrackerApp.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 07..
//

import SwiftUI
import SwiftData

@main
struct TrackerApp: App {
    @Environment(\.scenePhase) private var phase
    @AppStorage(AppLanguage.storageKey)
    private var language = AppLanguage.system.rawValue
    
    private var selectedLanguage: AppLanguage {
        AppLanguage(rawValue: language) ?? .system
    }
    
    @State var appState: AppState = AppState()
    @State var container: DependencyContainer = DependencyContainer()
    
    
    private struct Lifecycle: Equatable {
        let authenticated: Bool
        let revision: Int
        let online: Bool
        let phase: ScenePhase
    }

    private var lifecycle: Lifecycle {
        Lifecycle(authenticated: appState.isAuthenticated, revision: appState.sessionRevision,
                  online: appState.isOnline, phase: phase)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .background(NotificationPresenter(manager: container.serverEvents.notifications))
                .onChange(of: lifecycle, initial: true) {
                    container.serverEvents.update(state: appState, foreground: phase == .active)
                }
                .onChange(of: phase) {
                    if phase == .active && appState.isAuthenticated { container.serverEvents.foregrounded() }
                }
                .task {
                    container.serverEvents.monitorNetwork(for: appState)
                    await appState.restoreAuthentication(from: container.tokenStore)
                }
        }
        .environment(\.locale, selectedLanguage.locale)
        .environment(\.container, container)
        .environment(appState)
    }
}

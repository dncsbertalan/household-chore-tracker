//
//  ProfileView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 07..
//

import SwiftUI

struct ProfileTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var router = ProfileRouter()
    
    var body: some View {
        NavigationStack(path: $router.path) {
            ProfileView()
                .navigationDestination(for: ProfileRoute.self) { route in
                    destination(for: route)
                }
        }
        .sheet(item: $router.sheet) { sheet in
            sheetDestination(for: sheet)
        }
        .environment(router)
    }
    
    @ViewBuilder
    private func destination(for route: ProfileRoute) -> some View {
        switch route {
        case .language:
            LanguageSettingsView()
        case .main:
            ProfileView()
        #if DEBUG
        case .developer:
            DeveloperView()
        #endif
        }
    }
    
    @ViewBuilder
    private func sheetDestination(for sheet: ProfileSheet) -> some View {
        NavigationStack {
            switch sheet {
            case .login:
                LoginView(authService: container.authService, appState: appState)
                
            case .register:
                LoginView(authService: container.authService, appState: appState)
            }
        }
    }
}

#Preview {
    ProfileTabView()
        .environment(AppState())
}

//
//  CurrentUserView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 08..
//

import SwiftUI
import PhotosUI

struct CurrentUserView: View {
    @Environment(AppState.self) private var appState
    @State private var selection: PhotosPickerItem?
    @State private var isConfirmingLogout = false
    @State private var viewModel: CurrentUserViewModel
    
    init(viewModel: CurrentUserViewModel) {
        _viewModel = State(initialValue: viewModel)
    }
    
    var body: some View {
        ScrollView {
            if viewModel.isLoading {
                ProgressView("profile.loading")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.huge)
            } else if let user = viewModel.user {
                profileHeader(for: user)
                
            }
            
            Spacer()
            
            StatusBadge(title: "Authenticated: \(appState.isAuthenticated.description)", tint: Theme.Colors.success)
            
            StatusBadge(title: "Current user: \(appState.currentUserId)", tint: Theme.Colors.success)
            
            StatusBadge(title: "Current user error: \(appState.currentUserError?.localizedLowercase)", tint: Theme.Colors.success)
            
            if appState.isAuthenticated {
                Button(role: .destructive, action: {
                    if viewModel.pendingChangeCount > 0 {
                        isConfirmingLogout = true
                    } else {
                        Task { await viewModel.logout() }
                    }
                }) {
                    HStack(spacing: Theme.Spacing.sm) {
                        if viewModel.isLoggingOut {
                            ProgressView()
                        }
                        Text("profile.logOut")
                    }
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget)
                    .contentShape(Rectangle())
                }
                .foregroundStyle(Theme.Colors.danger)
                .buttonStyle(.bordered)
                .disabled(viewModel.isLoggingOut)
            }
        }
        .padding()
        .confirmationDialog("Changes waiting to sync", isPresented: $isConfirmingLogout, titleVisibility: .visible) {
            Button("Wait and sync") { Task { await viewModel.syncPendingChanges() } }
            Button("Discard and sign out", role: .destructive) { Task { await viewModel.logout() } }
        } message: {
            Text("\(viewModel.pendingChangeCount) changes made offline haven't reached the server yet. Signing out now discards them.")
        }
        .refreshable {
            await viewModel.load()
        }
        .task {
            await viewModel.load()
        }
    }
    
    private func profileHeader(for user: CurrentUserResponse) -> some View {
        var name = PersonNameComponents()
        name.givenName = user.firstName
        name.familyName = user.lastName
        let displayName = PersonNameComponentsFormatter.localizedString(from: name, style: .medium)
        
        return VStack(spacing: Theme.Spacing.lg) {
            AvatarView(firstName: user.firstName, lastName: user.lastName, imageURL: user.profileImageUrl, userID: user.id, size: Theme.AvatarSize.large)
            
            PhotosPicker(selection: $selection, matching: .images) {
                Label("profile.changePicture", systemImage: "photo")
            }
            .disabled(viewModel.isUploading || !appState.isOnline)
            .task(id: selection) {
                guard let selection else { return }
                await viewModel.changePicture(selection)
                if !Task.isCancelled { self.selection = nil }
            }
            if viewModel.isUploading { ProgressView() }
            if let error = viewModel.errorMessage {
                Text(error).font(.footnote).foregroundStyle(Theme.Colors.danger)
            }

            VStack {
                Text(displayName)
                    .font(.title.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                
                Text(user.email)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.lg)
    }
}

private let previewAppState: AppState = {
    let appState = AppState()
    appState.isAuthenticated = true
    return appState
}()

#Preview {
    CurrentUserWrapperView()
        .environment(previewAppState)
        .environment(\.container, DependencyContainer.mock())
}

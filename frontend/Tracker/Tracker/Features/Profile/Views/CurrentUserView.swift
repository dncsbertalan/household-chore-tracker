//
//  CurrentUserView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 08..
//

import SwiftUI

/// The profile tab: who is signed in, app settings, sync state, and logging out at the bottom.
struct CurrentUserView: View {
    @Environment(AppState.self) private var appState
    @AppStorage(AppLanguage.storageKey) private var language = AppLanguage.system.rawValue
    @State private var viewModel: CurrentUserViewModel
    @State private var isEditingPicture = false
    @State private var isConfirmingLogout = false
    @State private var isSyncing = false

    init(viewModel: CurrentUserViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        List {
            if let user = viewModel.user {
                Section { header(for: user) }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            } else if viewModel.isLoading {
                ProgressView("profile.loading")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.huge)
                    .listRowBackground(Color.clear)
            }

            if let error = viewModel.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(Theme.Colors.danger)
            }

            Section("Settings") {
                NavigationLink(value: ProfileRoute.language) {
                    LabeledContent {
                        Text((AppLanguage(rawValue: language) ?? .system).displayName)
                    } label: {
                        Label("app.language.selector", systemImage: "globe")
                    }
                }
            }

            syncSection

            Section("About") {
                LabeledContent {
                    Text(Self.appVersion)
                } label: {
                    Label("Version", systemImage: "info.circle")
                }
            }

            #if DEBUG
            Section {
                NavigationLink(value: ProfileRoute.developer) {
                    Label("Developer", systemImage: "hammer")
                        .badge(viewModel.pendingChangeCount)
                }
            }
            #endif

            if appState.isAuthenticated {
                Section { logoutButton }
            }
        }
        .listSectionSpacing(Theme.Spacing.xl)
        .smoothScrollEdges()
        .alert(viewModel.pendingChangeCount > 0 ? "Changes waiting to sync" : "Log out?",
               isPresented: $isConfirmingLogout) {
            if viewModel.pendingChangeCount > 0 {
                Button("Wait and sync") { Task { await viewModel.syncPendingChanges() } }
                Button("Discard and log out", role: .destructive) { Task { await viewModel.logout() } }
            } else {
                Button("profile.logOut", role: .destructive) { Task { await viewModel.logout() } }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            if viewModel.pendingChangeCount > 0 {
                Text("\(viewModel.pendingChangeCount) changes made offline haven't reached the server yet. Logging out now discards them.")
            } else {
                Text("You'll need to sign in again to see your households and chores.")
            }
        }
        .refreshable { await viewModel.load() }
        .task { await viewModel.load() }
    }

    // MARK: Header

    private func header(for user: CurrentUserResponse) -> some View {
        var name = PersonNameComponents()
        name.givenName = user.firstName
        name.familyName = user.lastName
        let displayName = PersonNameComponentsFormatter.localizedString(from: name, style: .medium)

        return VStack(spacing: Theme.Spacing.md) {
            // Pictures are stored on the server, so changing one needs a connection.
            Button { isEditingPicture = true } label: {
                AvatarView(firstName: user.firstName, lastName: user.lastName, imageURL: user.profileImageUrl,
                           userID: user.id, size: Theme.AvatarSize.large)
                    .overlay(alignment: .bottomTrailing) {
                        if appState.isOnline { editBadge }
                    }
            }
            .buttonStyle(.plain)
            .disabled(!appState.isOnline)
            .accessibilityLabel("profile.changePicture")
            // On the avatar itself, so the source menu points at the picture it changes.
            .pictureEditing(isPresented: $isEditingPicture, title: "Profile picture", shape: .circle,
                            hasPicture: user.profileImageUrl != nil,
                            save: viewModel.changePicture, remove: viewModel.removePicture)

            VStack(spacing: Theme.Spacing.xxs) {
                Text(displayName)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(user.email)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.lg)
    }

    private var editBadge: some View {
        Image(systemName: "camera.fill")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: Theme.AvatarSize.small, height: Theme.AvatarSize.small)
            .background(Theme.Colors.accent, in: Circle())
            .overlay(Circle().stroke(Theme.Colors.groupedBackground, lineWidth: 3))
    }

    // MARK: Sync

    private var syncSection: some View {
        Section("Sync") {
            LabeledContent {
                Text(appState.isOnline ? "Online" : "Offline")
            } label: {
                Label("Connection", systemImage: appState.isOnline ? "wifi" : "wifi.slash")
            }
            if viewModel.pendingChangeCount > 0 {
                LabeledContent {
                    Text(viewModel.pendingChangeCount, format: .number)
                } label: {
                    Label("Changes waiting", systemImage: "arrow.triangle.2.circlepath")
                }
                Button {
                    Task {
                        isSyncing = true
                        await viewModel.syncPendingChanges()
                        isSyncing = false
                    }
                } label: {
                    HStack {
                        Text("Sync now")
                        Spacer()
                        if isSyncing { ProgressView() }
                    }
                }
                .disabled(!appState.isOnline || isSyncing)
            }
        }
    }

    // MARK: Log out

    private var logoutButton: some View {
        Button(role: .destructive) { isConfirmingLogout = true } label: {
            HStack(spacing: Theme.Spacing.sm) {
                if viewModel.isLoggingOut { ProgressView() }
                Text("profile.logOut")
            }
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(Theme.Colors.danger)
        .disabled(viewModel.isLoggingOut)
    }

    private static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }
}

private let previewAppState: AppState = {
    let appState = AppState()
    appState.isAuthenticated = true
    return appState
}()

#Preview {
    NavigationStack {
        CurrentUserWrapperView()
    }
    .environment(previewAppState)
    .environment(\.container, DependencyContainer.mock())
}

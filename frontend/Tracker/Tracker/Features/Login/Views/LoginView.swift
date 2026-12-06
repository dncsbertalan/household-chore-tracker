//
//  LoginView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 07..
//

import SwiftUI

struct LoginView: View {
    @State private var viewModel: LoginViewModel
    
    @FocusState private var focusedField: Field?
    
    private enum Field: Int, Hashable {
        case email
        case password
    }
    
    init(authService: any AuthenticationServiceProtocol, appState: AppState) {
        _viewModel = State(
            initialValue: LoginViewModel(authService: authService, appState: appState)
        )
    }
    
    var body: some View {
        AuthScreenLayout {
            AuthHeader(title: "Welcome back", subtitle: "Sign in to continue to your household.")
        } form: {
            form
        } footer: {
            footer
        }
        .alert("login.signIn.unable.label",isPresented: $viewModel.showError) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "Please try again.")
        }
        .interactiveDismissDisabled(viewModel.isLoggingIn)
    }
    
    private var form: some View {
        VStack(spacing: Theme.Spacing.md) {
            TextField("common.emailAddress",text: $viewModel.email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .authFieldStyle()
                .focused($focusedField, equals: .email)
                .onSubmit {
                    focusedField = .password
                }
            
            SecureField("common.password",text: $viewModel.password)
                .textContentType(.password)
                .submitLabel(.done)
                .authFieldStyle()
                .focused($focusedField, equals: .password)
                .onSubmit {
                    Task { await viewModel.login() }
                    focusedField = nil
                }
        }
    }
    
    
    private var footer: some View {
        VStack(spacing: Theme.Spacing.lg) {
            AuthPrimaryButton(title: "common.signIn", isLoading: viewModel.isLoggingIn) {
                Task { await viewModel.login() }
            }
            .disabled(!viewModel.canLogin)
            
            HStack(spacing: Theme.Spacing.xs) {
                Text("common.noAccount.question")
                    .foregroundStyle(.secondary)
                
                Button("common.noAccount.createAccount") {
                    // Navigate to registration
                }
                .fontWeight(.semibold)
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity)
        }
    }
}

#Preview("full") {
    let container = DependencyContainer()
    
    Color.gray.opacity(0.3)
        .ignoresSafeArea()
        .fullScreenCover(isPresented: .constant(true)) {
            LoginView(authService: container.authService, appState: AppState())
        }
}

#Preview("sheet") {
    let container = DependencyContainer()
    
    Color.gray.opacity(0.3)
        .ignoresSafeArea()
        .sheet(isPresented: .constant(true)) {
            LoginView(authService: container.authService, appState: AppState())
        }
}

#Preview {
    let container = DependencyContainer()

    LoginView(authService: container.authService, appState: AppState())
}

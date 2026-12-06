//
//  LoginView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 07..
//

import SwiftUI

struct RegisterView: View {
    @State private var viewModel: RegisterViewModel
    
    @Environment(WelcomeRouter.self) private var router
    @FocusState private var focusedField: Field?
        
    private enum Field: Int, Hashable {
        case firstName
        case lastName
        case email
        case password
    }
    
    init(authService: any AuthenticationServiceProtocol) {
        _viewModel = State(
            initialValue: RegisterViewModel(authService: authService)
        )
    }
    
    var body: some View {
        AuthScreenLayout {
            AuthHeader(title: "register.welcome", subtitle: "register.label")
        } form: {
            form
        } footer: {
            footer
        }
        .alert("login.signIn.unable.label",isPresented: $viewModel.showError) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "common.tryAgain.please Please try again.")
        }
        .interactiveDismissDisabled(viewModel.isRegistering)
    }
    
    private var form: some View {
        VStack(spacing: Theme.Spacing.md) {
            TextField("common.firstName",text: $viewModel.firstName)
                .textContentType(.givenName)
                .textInputAutocapitalization(.sentences)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .authFieldStyle()
                .focused($focusedField, equals: .firstName)
                .onSubmit {
                    focusedField = .lastName
                }
            
            TextField("common.lastName",text: $viewModel.lastName)
                .textContentType(.familyName)
                .textInputAutocapitalization(.sentences)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .authFieldStyle()
                .focused($focusedField, equals: .lastName)
                .onSubmit {
                    focusedField = .email
                }
            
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
                    focusedField = nil
                }
        }
    }
    
    
    private var footer: some View {
        VStack(spacing: Theme.Spacing.lg) {
            AuthPrimaryButton(title: "common.signUp", isLoading: viewModel.isRegistering) {
                Task { await register() }
            }
            .disabled(!viewModel.canRegister)
        }
    }
    
    private func register() async {
        await viewModel.register()

        if viewModel.registrationSucceeded {
            focusedField = nil
            router.replace(with: .login)
        }
    }
}

#Preview {
    let container = DependencyContainer()

    RegisterView(authService: container.authService)
        .environment(WelcomeRouter())
}

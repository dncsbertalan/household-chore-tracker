import SwiftUI

struct CreateHouseholdRoleView: View {
    @Bindable var viewModel: HouseholdRolesViewModel
    @State private var name = ""
    @State private var permissions: Set<HouseholdPermission> = []
    @State private var preset: HouseholdRolePreset.ID?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HouseholdRoleForm(name: $name, permissions: $permissions) {
            presetSection
        } trailing: {
            EmptyView()
        }
            .disabled(!viewModel.canCreate || viewModel.isSaving)
            .navigationTitle("Create role")
            .navigationBarTitleDisplayMode(.inline)
            .smoothScrollEdges()
            .navigationBarBackButtonHidden(viewModel.isSaving)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isSaving { ProgressView() }
                    else {
                        Button {
                            Task {
                                if await viewModel.create(name: name, permissions: permissions) { dismiss() }
                            }
                        } label: {
                            if viewModel.isSaving {
                                ProgressView()
                            } else {
                                Image(systemName: "checkmark")
                            }
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(!viewModel.canCreate(name: name))
                    }
                }
            }
            .alert("Unable to create role", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("common.ok", role: .cancel) { viewModel.errorMessage = nil }
            } message: { Text(viewModel.errorMessage ?? "") }
    }
}

extension CreateHouseholdRoleView {
    /// Prefills the form from a preset. The name only changes while it is empty or still a preset's name.
    private var presetSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Theme.Spacing.sm) {
                    ForEach(HouseholdRolePreset.all) { item in
                        Button { apply(item) } label: {
                            Label(String(localized: item.name), systemImage: item.systemImage)
                                .font(.subheadline.weight(.medium))
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .tint(preset == item.id ? Theme.Colors.brand : .secondary)
                    }
                }
                .padding(.vertical, Theme.Spacing.xxs)
            }
            .scrollClipDisabled()
        } header: {
            Text("Start from a preset")
        } footer: {
            if let item = HouseholdRolePreset.all.first(where: { $0.id == preset }) {
                Text(item.summary)
            } else {
                Text("Pick a preset to fill in typical permissions, then adjust them.")
            }
        }
    }

    private func apply(_ item: HouseholdRolePreset) {
        let presetNames = HouseholdRolePreset.all.map { String(localized: $0.name) }
        if name.trimmingCharacters(in: .whitespaces).isEmpty || presetNames.contains(name) {
            name = String(localized: item.name)
        }
        permissions = item.permissions
        preset = item.id
    }
}

#Preview {
    CreateHouseholdRolePreview()
}

private struct CreateHouseholdRolePreview: View {
    @State private var viewModel = HouseholdRolesViewModel(
        householdId: PreviewHouseholdRepository.mockedData[0].id, store: DependencyContainer.mock().store, repository: PreviewHouseholdRoleRepository()
    )
    var body: some View {
        NavigationStack { CreateHouseholdRoleView(viewModel: viewModel) }
            .task { await viewModel.load() }
    }
}

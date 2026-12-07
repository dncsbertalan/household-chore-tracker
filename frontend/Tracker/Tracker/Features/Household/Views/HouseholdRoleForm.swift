import SwiftUI

/// Name and permission toggles for a role. `leading` and `trailing` add screen-specific sections around them.
struct HouseholdRoleForm<Leading: View, Trailing: View>: View {
    @Binding var name: String
    @Binding var permissions: Set<HouseholdPermission>
    var isSystemRole = false
    /// When false the name and permissions are read-only; `leading` and `trailing` stay usable.
    var isEditable = true
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    private let groups: [(String, [HouseholdPermission])] = [
        ("Household", [.update, .delete]),
        ("Members", [.memberView, .memberInvite, .memberRemove, .memberAssignRole]),
        ("Roles", [.roleView, .roleCreate, .roleUpdate, .roleDelete]),
        ("Chores", [.choreCreate, .choreUpdate, .choreDelete, .choreAssignMember]),
        ("Completion and approval", [.choreComplete, .choreReopen, .choreApproveCompletion, .choreSelfApproveCompletion])
    ]


    var body: some View {
        Form {
            leading
            Section {
                TextField("Role name", text: $name)
            } header: { Text("Name") } footer: {
                if isSystemRole {
                    Text("System roles cannot be edited.")
                }
            }
            .disabled(!isEditable)
            
            ForEach(groups, id: \.0) { group in
                Section(LocalizedStringKey(group.0)) {
                    ForEach(group.1) { permission in
                        Toggle(isOn: Binding(
                            get: { permissions.contains(permission) },
                            set: { if $0 { permissions.insert(permission) } else { permissions.remove(permission) } }
                        )) { Text(permission.title) }
                    }
                }
                .disabled(!isEditable)
            }
            trailing
        }
    }
}

extension HouseholdRoleForm where Leading == EmptyView, Trailing == EmptyView {
    init(name: Binding<String>, permissions: Binding<Set<HouseholdPermission>>, isSystemRole: Bool = false, isEditable: Bool = true) {
        self.init(name: name, permissions: permissions, isSystemRole: isSystemRole, isEditable: isEditable,
                  leading: { EmptyView() }, trailing: { EmptyView() })
    }
}

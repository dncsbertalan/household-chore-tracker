import SwiftUI

/// The assistant's household, laid out to be edited before anything is created.
struct HouseholdDraftReview: View {
    @Binding var draft: HouseholdDraft
    /// Once the household exists only the starter chores that are still missing can change.
    var householdCreated = false
    var highlights = false

    var body: some View {
        VStack(spacing: Theme.Spacing.xxl) {
            overview
            TitledSection("Roles") {
                Button("Add role", systemImage: "plus") { addRole() }
                    .labelStyle(.iconOnly)
                    .disabled(householdCreated || draft.roles.count >= 6)
            } content: {
                ForEach($draft.roles) { $role in
                    RoleDraftCard(role: $role, index: draft.roles.firstIndex(where: { $0.id == role.id }) ?? 0) {
                        withAnimation(.smooth) { draft.roles.removeAll { $0.id == role.id } }
                    }
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
                }
                .disabled(householdCreated)
                Text("Invite people after creating, then give each of them a role.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            TitledSection("Starter chores") {
                Button("Add chore", systemImage: "plus") { addChore() }
                    .labelStyle(.iconOnly)
                    .disabled(draft.chores.count >= 12)
            } content: {
                if draft.chores.isEmpty {
                    Text("No starter chores. You can add chores any time later.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardStyle()
                }
                ForEach($draft.chores) { $chore in
                    ChoreDraftRow(chore: $chore) {
                        withAnimation(.smooth) { draft.chores.removeAll { $0.id == chore.id } }
                    }
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
                }
            }
        }
        .animation(.smooth, value: draft.roles.count)
        .animation(.smooth, value: draft.chores.count)
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack(spacing: Theme.Spacing.sm) {
                IntelligenceOrb(size: 28)
                Text("Suggested household")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(LinearGradient(colors: [Theme.Colors.intelligence[2], Theme.Colors.intelligence[3]],
                                                    startPoint: .leading, endPoint: .trailing))
            }
            TextField("household.name", text: $draft.name, axis: .vertical)
                .font(.title2.bold())
                .disabled(householdCreated)
            TextField("Description (optional)", text: $draft.description, axis: .vertical)
                .foregroundStyle(.secondary)
                .lineLimit(1...4)
                .disabled(householdCreated)
            if !draft.explanation.isEmpty {
                Label { Text(draft.explanation) } icon: { Image(systemName: "lightbulb.max.fill").foregroundStyle(.yellow) }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(Theme.Spacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.Colors.fill, in: RoundedRectangle(cornerRadius: Theme.CornerRadius.md))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .intelligenceGlow(highlights)
    }

    private func addRole() {
        withAnimation(.smooth) {
            draft.roles.append(.init(name: String(localized: "New role"), description: "",
                                     permissions: [.memberView, .choreComplete], isCreator: false))
        }
    }

    private func addChore() {
        withAnimation(.smooth) {
            draft.chores.append(.init(title: "", description: "", schedule: .every(1, .week)))
        }
    }
}

/// One role: its name, what it may do, and a link to every permission.
private struct RoleDraftCard: View {
    @Binding var role: HouseholdDraft.Role
    let index: Int
    let onDelete: () -> Void

    private static let symbols = ["star.fill", "person.fill", "figure.child", "person.2.fill", "graduationcap.fill", "house.fill"]
    private var tint: Color { Theme.Colors.intelligence[(index * 2) % Theme.Colors.intelligence.count] }

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.md) {
            OptionIllustration(symbol: Self.symbols[index % Self.symbols.count], tint: tint, size: 44)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack {
                    TextField("Role name", text: $role.name).font(.headline)
                    if role.isCreator {
                        StatusBadge(title: "You", systemImage: "crown.fill", tint: Theme.Colors.warning)
                    } else {
                        Button(role: .destructive, action: onDelete) {
                            Image(systemName: "minus.circle.fill").foregroundStyle(Theme.Colors.danger)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Remove \(role.name)"))
                    }
                }
                if !role.description.isEmpty {
                    Text(role.description).font(.footnote).foregroundStyle(.secondary)
                }
                if role.isCreator {
                    Label("Full access", systemImage: "checkmark.shield.fill")
                        .font(.caption.weight(.medium)).foregroundStyle(Theme.Colors.success)
                } else {
                    NavigationLink {
                        HouseholdRoleForm(name: $role.name, permissions: $role.permissions)
                            .navigationTitle(role.name)
                            .smoothScrollEdges()
                            .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        HStack(spacing: Theme.Spacing.xs) {
                            Text("\(role.permissions.count) permissions")
                            Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                        }
                        .font(.caption.weight(.medium))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }
}

/// One starter chore: its title and how often it comes back.
private struct ChoreDraftRow: View {
    @Binding var chore: HouseholdDraft.Chore
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.md) {
            Image(systemName: chore.schedule.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.Colors.brand)
                .frame(width: Theme.Size.rowTile, height: Theme.Size.rowTile)
                .background(Theme.Colors.brand.opacity(Theme.Opacity.badge), in: RoundedRectangle(cornerRadius: Theme.CornerRadius.md))
                .contentTransition(.symbolEffect(.replace))
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                TextField("Chore title", text: $chore.title).font(.subheadline.weight(.semibold))
                Menu {
                    Picker("How often", selection: $chore.schedule) {
                        ForEach(options, id: \.self) { schedule in Text(schedule.label).tag(schedule) }
                    }
                } label: {
                    HStack(spacing: Theme.Spacing.xxs) {
                        Text(chore.schedule.label)
                        Image(systemName: "chevron.up.chevron.down").font(.caption2)
                    }
                    .font(.caption)
                }
            }
            Spacer(minLength: 0)
            Button(role: .destructive, action: onDelete) {
                Image(systemName: "minus.circle.fill").foregroundStyle(Theme.Colors.danger)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Remove \(chore.title)"))
        }
        .padding(.vertical, Theme.Spacing.md)
        .padding(.horizontal, Theme.Spacing.lg)
        .background(Theme.Colors.card, in: RoundedRectangle(cornerRadius: Theme.CornerRadius.xl))
    }

    /// The presets, plus the assistant's own choice when it is not one of them.
    private var options: [StarterSchedule] {
        StarterSchedule.presets.contains(chore.schedule) ? StarterSchedule.presets : [chore.schedule] + StarterSchedule.presets
    }
}

#Preview {
    @Previewable @State var draft = HouseholdDraft(name: "The Sunny Nest", description: "A family of four with a dog.",
        roles: [.init(name: "Parent", description: "Plans the week.", permissions: Set(HouseholdPermission.allCases), isCreator: true),
                .init(name: "Kid", description: "Helps with small tasks.", permissions: [.choreComplete], isCreator: false)],
        chores: [.init(title: "Walk the dog", description: "", schedule: .every(1, .day)),
                 .init(title: "Fix something", description: "", schedule: .whenNeeded)],
        explanation: "Daily routines matter most with a dog.")
    NavigationStack {
        ScrollView { HouseholdDraftReview(draft: $draft, highlights: true).padding() }
            .background(Theme.Colors.groupedBackground)
    }
}

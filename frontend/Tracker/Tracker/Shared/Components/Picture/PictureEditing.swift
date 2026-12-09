import PhotosUI
import SwiftUI

/// The shape a picture is shown in: people are round, households are rounded squares.
enum PictureShape {
    case circle, roundedSquare

    /// The clip for a picture of the given size; `HouseholdPicture` rounds its corners the same way.
    func clip(size: CGFloat) -> AnyShape {
        switch self {
        case .circle: AnyShape(Circle())
        case .roundedSquare: AnyShape(RoundedRectangle(cornerRadius: size * Self.cornerRatio, style: .continuous))
        }
    }

    static let cornerRatio: CGFloat = 0.28
}

extension View {
    /// Changing a profile or household picture: the user picks the library or the camera, sees the new picture
    /// before it is saved, and confirms removing the current one. `save` and `remove` throw to show an error.
    /// Attach it to the button that opens it: the source menu is a popover anchored to this view.
    func pictureEditing(isPresented: Binding<Bool>, title: LocalizedStringKey, shape: PictureShape, hasPicture: Bool,
                        save: @escaping (Data) async throws -> Void,
                        remove: @escaping () async throws -> Void) -> some View {
        modifier(PictureEditing(isPresented: isPresented, title: title, shape: shape, hasPicture: hasPicture,
                                save: save, remove: remove))
    }
}

private struct PictureEditing: ViewModifier {
    @Binding var isPresented: Bool
    let title: LocalizedStringKey
    let shape: PictureShape
    let hasPicture: Bool
    let save: (Data) async throws -> Void
    let remove: () async throws -> Void

    @State private var isShowingLibrary = false
    @State private var isShowingCamera = false
    @State private var selection: PhotosPickerItem?
    /// The camera's photo, prepared once its cover is gone so the confirmation sheet can open.
    @State private var captured: UIImage?
    @State private var candidate: PictureCandidate?
    @State private var isConfirmingRemoval = false
    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            .confirmationDialog(title, isPresented: $isPresented, titleVisibility: .visible) {
                Button("Choose from library") { isShowingLibrary = true }
                if CameraPicker.isAvailable {
                    Button("Take photo") { isShowingCamera = true }
                }
                if hasPicture {
                    Button("Remove picture", role: .destructive) { isConfirmingRemoval = true }
                }
            }
            .photosPicker(isPresented: $isShowingLibrary, selection: $selection, matching: .images)
            .task(id: selection) {
                guard let selection else { return }
                defer { self.selection = nil }
                await prepare { try await selection.loadTransferable(type: Data.self) }
            }
            .fullScreenCover(isPresented: $isShowingCamera, onDismiss: {
                guard let image = captured else { return }
                captured = nil
                Task { await prepare { image.jpegData(compressionQuality: 1) } }
            }) {
                CameraPicker { captured = $0 }.ignoresSafeArea()
            }
            .sheet(item: $candidate) { candidate in
                PictureConfirmationSheet(candidate: candidate, title: title, shape: shape, save: save)
            }
            .alert("Remove picture?", isPresented: $isConfirmingRemoval) {
                Button("Remove", role: .destructive) {
                    Task {
                        do { try await remove() } catch is CancellationError {} catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                }
                Button("common.cancel", role: .cancel) {}
            } message: {
                Text("Everyone will see the default picture instead.")
            }
            .alert("Unable to change the picture", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
            )) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
    }

    private func prepare(_ load: () async throws -> Data?) async {
        do {
            guard let data = try await load() else { throw CocoaError(.fileReadCorruptFile) }
            let jpeg = try await PictureJPEG.prepare(data)
            guard let preview = UIImage(data: jpeg) else { throw CocoaError(.fileReadCorruptFile) }
            candidate = PictureCandidate(jpeg: jpeg, preview: preview)
        } catch is CancellationError {
        } catch {
            errorMessage = String(localized: "The photo couldn't be loaded. Try another one.")
        }
    }
}

/// A picked photo, ready to upload.
private struct PictureCandidate: Identifiable {
    let id = UUID()
    let jpeg: Data
    let preview: UIImage
}

/// Shows the new picture as it will appear, and saves it only when the user confirms.
private struct PictureConfirmationSheet: View {
    let candidate: PictureCandidate
    let title: LocalizedStringKey
    let shape: PictureShape
    let save: (Data) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false
    @State private var errorMessage: String?

    private static let previewSize: CGFloat = 220

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.Spacing.xl) {
                Spacer(minLength: 0)
                Image(uiImage: candidate.preview)
                    .resizable()
                    .scaledToFill()
                    .frame(width: Self.previewSize, height: Self.previewSize)
                    .clipShape(shape.clip(size: Self.previewSize))
                    .overlay { shape.clip(size: Self.previewSize).stroke(.separator, lineWidth: 1) }
                    .accessibilityLabel("New picture")
                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.danger)
                        .multilineTextAlignment(.center)
                }
                Spacer(minLength: 0)
                Button { Task { await confirm() } } label: {
                    HStack(spacing: Theme.Spacing.sm) {
                        if isSaving { ProgressView() }
                        Text("Use this picture")
                    }
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.primaryButton)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .disabled(isSaving)
            }
            .padding(Theme.Spacing.xl)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel", systemImage: "xmark") { dismiss() }
                        .disabled(isSaving)
                }
            }
        }
        .presentationDetents([.large])
        .interactiveDismissDisabled(isSaving)
    }

    private func confirm() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            try await save(candidate.jpeg)
            dismiss()
        } catch is CancellationError {
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

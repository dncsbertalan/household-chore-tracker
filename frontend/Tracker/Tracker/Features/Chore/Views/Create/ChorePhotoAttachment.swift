import PhotosUI
import SwiftUI

/// Lets the user attach one photo of the task, from the library or the camera, and shows it once attached.
struct ChorePhotoAttachment: View {
    @Binding var photo: ChorePhoto?
    let isWorking: Bool
    @State private var selection: PhotosPickerItem?
    @State private var isShowingLibrary = false
    @State private var isShowingCamera = false
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let photo {
                attached(photo)
            } else {
                Menu {
                    Button("Choose from library", systemImage: "photo.on.rectangle") { isShowingLibrary = true }
                    if CameraPicker.isAvailable {
                        Button("Take photo", systemImage: "camera") { isShowingCamera = true }
                    }
                } label: {
                    HStack(spacing: Theme.Spacing.sm) {
                        if isLoading { ProgressView().controlSize(.small) } else { Image(systemName: "photo.badge.plus") }
                        Text("Add a photo")
                    }
                    .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .disabled(isWorking || isLoading)
            }
        }
        .photosPicker(isPresented: $isShowingLibrary, selection: $selection, matching: .images)
        .fullScreenCover(isPresented: $isShowingCamera) {
            CameraPicker { image in attach(image) }.ignoresSafeArea()
        }
        .task(id: selection) { await load(selection) }
        .alert("Unable to use photo", isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) { Button("common.ok", role: .cancel) {} } message: { Text(errorMessage ?? "") }
    }

    private func attached(_ photo: ChorePhoto) -> some View {
        Image(uiImage: photo.preview)
            .resizable()
            .scaledToFill()
            .frame(width: 96, height: 96)
            .clipShape(RoundedRectangle(cornerRadius: Theme.CornerRadius.lg, style: .continuous))
            .intelligenceGlow(isWorking, cornerRadius: Theme.CornerRadius.lg)
            .overlay(alignment: .topTrailing) {
                if !isWorking {
                    Button { withAnimation { self.photo = nil } } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, .black.opacity(0.6))
                    }
                    .offset(x: Theme.Spacing.sm, y: -Theme.Spacing.sm)
                    .accessibilityLabel("Remove photo")
                }
            }
            .transition(.scale.combined(with: .opacity))
            .accessibilityLabel("Attached photo")
    }

    private func load(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        isLoading = true
        defer { isLoading = false; selection = nil }
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
            errorMessage = String(localized: "The photo couldn't be loaded. Try another one.")
            return
        }
        attach(image)
    }

    private func attach(_ image: UIImage) {
        guard let prepared = ChorePhoto(image: image) else {
            errorMessage = String(localized: "The photo is too large to send. Try another one.")
            return
        }
        withAnimation { photo = prepared }
    }
}

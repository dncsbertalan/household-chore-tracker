import SwiftUI

/// A household's picture, or a house tile when it has none.
struct HouseholdPicture: View {
    let imageURL: URL?
    var size: CGFloat = Theme.Size.rowTile

    @Environment(\.container) private var container
    @State private var loaded: (url: URL, image: UIImage)?

    var body: some View {
        Group {
            if let loaded, loaded.url == imageURL {
                Image(uiImage: loaded.image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "house.fill")
                    .font(.system(size: size * 0.42, weight: .medium))
                    .foregroundStyle(Theme.Colors.brand)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.Colors.brand.opacity(Theme.Opacity.badge))
            }
        }
        .task(id: imageURL) {
            loaded = nil
            guard let imageURL, let image = try? await container.avatarImages.image(for: imageURL),
                  !Task.isCancelled else { return }
            loaded = (imageURL, image)
        }
        .frame(width: size, height: size)
        .clipShape(PictureShape.roundedSquare.clip(size: size))
        .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        HouseholdPicture(imageURL: nil)
        HouseholdPicture(imageURL: nil, size: Theme.Size.iconTile)
    }
    .environment(\.container, DependencyContainer.mock())
}

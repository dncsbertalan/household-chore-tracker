import UIKit

@MainActor
final class AvatarImageCache {
    private let client: APIClient
    private let images = NSCache<NSURL, UIImage>()

    init(client: APIClient) {
        self.client = client
        images.totalCostLimit = 32 * 1024 * 1024
    }

    func image(for url: URL) async throws -> UIImage {
        guard url.relativeString == "/api/v1/images/" + url.lastPathComponent,
              UUID(uuidString: url.lastPathComponent) != nil else { throw URLError(.badURL) }
        if let cached = images.object(forKey: url as NSURL) { return cached }
        // URLSession also honors the server's private HTTP cache policy.
        let bytes = try await client.execute(endpoint: String(url.path.dropFirst()), headers: ["Accept": "image/jpeg"])
        guard let image = UIImage(data: bytes), let bitmap = image.cgImage else { throw URLError(.cannotDecodeContentData) }
        images.setObject(image, forKey: url as NSURL, cost: bitmap.height * bitmap.bytesPerRow)
        return image
    }
}

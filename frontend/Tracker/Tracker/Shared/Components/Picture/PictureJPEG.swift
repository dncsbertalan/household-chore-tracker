import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Turns a photo into the JPEG the server stores for profile and household pictures: at most 1024 px on the longer
/// side, upright, without metadata such as location.
enum PictureJPEG {
    @concurrent static func prepare(_ data: Data) async throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1024
              ] as CFDictionary) else { throw CocoaError(.fileReadCorruptFile) }
        let result = NSMutableData()
        guard let output = CGImageDestinationCreateWithData(result, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(output, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(output) else { throw CocoaError(.fileWriteUnknown) }
        return result as Data
    }
}

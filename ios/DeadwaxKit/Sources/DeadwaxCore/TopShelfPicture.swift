#if canImport(ImageIO)
import CoreGraphics
import Foundation
import ImageIO

/// The Top Shelf's covers, Apple's half - so tested on a Mac (TopShelfPictureTests), compiled to nothing on Linux.
extension TopShelf {
    /// A cover's square: its middle, as the app draws one of another shape, `pixels` a side at most and never drawn up. A JPEG;
    /// nil for bytes that are no picture. Off the main thread.
    public static func square(_ cover: Data) -> Data? {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: pixels]
        guard let source = CGImageSourceCreateWithData(cover as CFData, nil),
              let whole = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let middle = middle(width: whole.width, height: whole.height)
        let out = NSMutableData()
        guard let image = whole.cropping(to: CGRect(x: middle.x, y: middle.y, width: middle.side, height: middle.side)),
              let destination = CGImageDestinationCreateWithData(out, "public.jpeg" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? out as Data : nil
    }
}
#endif

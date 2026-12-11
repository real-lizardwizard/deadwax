#if canImport(ImageIO)
import CoreGraphics
import Foundation
import ImageIO

/// (P3a) OwnPicture's ImageIO half, Apple's alone - so tested on a Mac (OwnPicturePreparingTests), compiled to nothing on
/// Linux: a picture chosen made ready by its plan, then read once more by `sendable`. Off the main thread: drawing a 48 MP
/// photo again takes a moment.
extension OwnPicture {
    /// Bytes that passed `sendable`, and the picture's size for the question.
    public struct Ready: Sendable, Equatable {
        public let bytes: Data
        public let kind: Kind
        public let width: Int
        public let height: Int
        /// (P3b) Drawn again smaller to fit its limit (a playlist's): said under the box, with its size.
        public var smaller = false
    }

    public enum Prepared: Sendable, Equatable { case ready(Ready), refused(String) }

    public static func prepare(_ input: Data, within limit: Limit = .cover) -> Prepared {
        guard let source = CGImageSourceCreateWithData(input as CFData, nil), CGImageSourceGetCount(source) > 0 else {
            return .refused(Words.unreadable)
        }
        let how = plan(input)
        var bytes = how == .asIs ? input : nil
        // a strip that didn't work, or left a place behind: drawn again instead
        if how == .strip, let made = stripped(source), !facts(made).location { bytes = made }
        guard let bytes = bytes ?? drawn(source, from: kind(of: input)), let size = pixelSize(bytes) else {
            return .refused(Words.unreadable)
        }
        // (P3b) over a playlist's most at its full size: drawn again at the limit's side, sent if that passes the last word
        if bytes.count > limit.most, let side = limit.side, max(size.width, size.height) > side,
           let made = drawn(source, from: kind(of: input), side: side), let small = pixelSize(made),
           case .send(let kind) = sendable(made, within: limit) {
            return .ready(Ready(bytes: made, kind: kind, width: small.width, height: small.height, smaller: true))
        }
        switch sendable(bytes, within: limit) {
        case .refuse(let words): return .refused(words)
        case .send(let kind): return .ready(Ready(bytes: bytes, kind: kind, width: size.width, height: size.height))
        }
    }

    /// A picture's size as it is seen - its orientation applied - read without drawing it.
    public static func pixelSize(_ bytes: Data) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int, let height = props[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        return (props[kCGImagePropertyOrientation] as? Int ?? 1) > 4 ? (height, width) : (width, height)
    }

    /// Every piece of metadata out - EXIF, XMP, IPTC, GPS's above all - and the compressed picture copied as it is, no
    /// pixel drawn again.
    static func stripped(_ source: CGImageSource) -> Data? {
        let out = NSMutableData()
        guard let type = CGImageSourceGetType(source),
              let destination = CGImageDestinationCreateWithData(out, type, 1, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageDestinationMetadata: CGImageMetadataCreateMutable(), kCGImageDestinationMergeMetadata: false,
            kCGImageMetadataShouldExcludeGPS: true, kCGImageMetadataShouldExcludeXMP: true,
        ]
        return CGImageDestinationCopyImageSource(destination, source, options as CFDictionary, nil) ? out as Data : nil
    }

    /// Drawn again, whole and upright, in its own colours, with none of its metadata (`convertsTo` says as what) - at
    /// its own size, or `side` on its longer side when that is smaller.
    static func drawn(_ source: CGImageSource, from input: Kind?, side most: Int? = nil) -> Data? {
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        let full = max(props[kCGImagePropertyPixelWidth] as? Int ?? 0, props[kCGImagePropertyPixelHeight] as? Int ?? 0)
        let side = min(full, most ?? full)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ]
        let kind = convertsTo(input, hasAlpha: props[kCGImagePropertyHasAlpha] as? Bool ?? false)
        let out = NSMutableData()
        guard side > 0, let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let destination = CGImageDestinationCreateWithData(out, (kind == .jpeg ? "public.jpeg" : "public.png") as CFString,
                                                                 1, nil) else { return nil }
        let encoding: [CFString: Any] = kind == .jpeg ? [kCGImageDestinationLossyCompressionQuality: quality] : [:]
        CGImageDestinationAddImage(destination, image, encoding as CFDictionary)
        return CGImageDestinationFinalize(destination) ? out as Data : nil
    }
}
#endif

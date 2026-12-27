#if canImport(ImageIO)
import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import DeadwaxCore

/// The Top Shelf's covers (T8), as ImageIO makes them - on a Mac alone.
@Suite struct TopShelfPictureTests {
    /// A PNG of three bands - red, green, blue - across its longer side, the green one the middle.
    private func banded(width: Int, height: Int) throws -> Data {
        let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        let across = width >= height, long = max(width, height), short = min(width, height), edge = (long - short) / 2
        for (from, to, colour) in [(0, edge, (1.0, 0.0, 0.0)), (edge, edge + short, (0.0, 1.0, 0.0)), (edge + short, long, (0.0, 0.0, 1.0))] {
            context.setFillColor(red: colour.0, green: colour.1, blue: colour.2, alpha: 1)
            context.fill(across ? CGRect(x: from, y: 0, width: to - from, height: height)
                                : CGRect(x: 0, y: from, width: width, height: to - from))
        }
        let out = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(out, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
        #expect(CGImageDestinationFinalize(destination))
        return out as Data
    }

    /// Its size, and the colour at a point of it (0 to 1 across and down).
    private func look(_ data: Data, at point: (Double, Double)) throws -> (width: Int, height: Int, green: Bool) {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        #expect(CGImageSourceGetType(source) as String? == "public.jpeg")
        let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = try #require(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        let width = Double(image.width), height = Double(image.height)
        context.draw(image, in: CGRect(x: -point.0 * (width - 1), y: -point.1 * (height - 1), width: width, height: height))
        return (image.width, image.height, pixel[1] > 200 && pixel[0] < 90 && pixel[2] < 90)
    }

    @Test func aCoverOfAnotherShapeIsItsMiddleSquare() throws {
        for (width, height) in [(900, 600), (600, 900)] {
            let square = try #require(TopShelf.square(banded(width: width, height: height)))
            for corner in [(0.02, 0.02), (0.98, 0.02), (0.02, 0.98), (0.98, 0.98), (0.5, 0.5)] {
                let seen = try look(square, at: corner)
                #expect(seen.width == 600 && seen.height == 600 && seen.green, "\(width)x\(height) at \(corner)")
            }
        }
    }

    @Test func aSmallCoverIsNeverDrawnUpAndABigOneIsDrawnDown() throws {
        #expect(try look(#require(TopShelf.square(banded(width: 90, height: 90))), at: (0.5, 0.5)).width == 90)
        #expect(try look(#require(TopShelf.square(banded(width: 1500, height: 1500))), at: (0.5, 0.5)).width == 1024)
    }

    @Test func bytesThatAreNoPictureMakeNone() {
        #expect(TopShelf.square(Data("not a picture".utf8)) == nil && TopShelf.square(Data()) == nil)
    }
}
#endif

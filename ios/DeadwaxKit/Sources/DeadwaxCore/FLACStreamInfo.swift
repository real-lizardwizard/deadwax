import Foundation

/// A FLAC file's STREAMINFO block - its rate, bits, channels, length and the MD5 of its decoded
/// audio - read from the first bytes of the file. Phase 0 shows the rate and bits in the Hi-res
/// readout; Phase 2 checks each download's MD5 against it.
public struct FLACStreamInfo: Sendable, Equatable {
    public let minBlockSize: Int
    public let maxBlockSize: Int
    public let sampleRate: Int
    public let channels: Int
    public let bitsPerSample: Int
    /// 0 when the encoder didn't know.
    public let totalSamples: Int64
    /// 16 bytes; all zero when the encoder didn't compute it.
    public let md5: [UInt8]

    public var duration: Double? {
        totalSamples > 0 && sampleRate > 0 ? Double(totalSamples) / Double(sampleRate) : nil
    }

    /// The STREAMINFO of the FLAC that `data` begins (an ID3v2 tag in front is skipped, whatever its length), or nil
    /// when it isn't a FLAC or not enough of it has arrived (42 bytes after the tag). Only those bytes are read.
    public static func parse(_ data: Data) -> FLACStreamInfo? {
        let at = id3v2Length(data)
        guard data.count >= at + 8 + 34 else { return nil }
        let start = data.startIndex + at
        let bytes = [UInt8](data[start..<(start + 8 + 34)])
        // "fLaC", then a block header: last-block flag and type (0 = STREAMINFO), a 24-bit length (34)
        guard bytes[0] == 0x66, bytes[1] == 0x4C, bytes[2] == 0x61, bytes[3] == 0x43, bytes[4] & 0x7F == 0 else { return nil }
        let length = (Int(bytes[5]) << 16) | (Int(bytes[6]) << 8) | Int(bytes[7])
        guard length >= 34 else { return nil }
        let s = Array(bytes[8..<(8 + 34)])
        let minBlock = (Int(s[0]) << 8) | Int(s[1])
        let maxBlock = (Int(s[2]) << 8) | Int(s[3])
        // bytes 10-17: 20 bits of rate, 3 of channels - 1, 5 of bits - 1, 36 of total samples
        let rate = (Int(s[10]) << 12) | (Int(s[11]) << 4) | (Int(s[12]) >> 4)
        let channels = ((Int(s[12]) >> 1) & 0x07) + 1
        let bits = (((Int(s[12]) & 0x01) << 4) | (Int(s[13]) >> 4)) + 1
        var total = Int64(s[13] & 0x0F)
        for byte in s[14...17] { total = (total << 8) | Int64(byte) }
        guard rate > 0 else { return nil }
        return FLACStreamInfo(minBlockSize: minBlock, maxBlockSize: maxBlock, sampleRate: rate,
                              channels: channels, bitsPerSample: bits, totalSamples: total,
                              md5: Array(s[18..<34]))
    }

    /// The length of the ID3v2 tag `data` begins with - its syncsafe size in bytes 6-9, the 10-byte header and (with
    /// one) the 10-byte footer - or 0 without one (or fewer than 10 bytes of it).
    public static func id3v2Length(_ data: Data) -> Int {
        guard data.count >= 10 else { return 0 }
        let b = [UInt8](data.prefix(10))
        guard b[0] == 0x49, b[1] == 0x44, b[2] == 0x33 else { return 0 }
        let size = (Int(b[6] & 0x7F) << 21) | (Int(b[7] & 0x7F) << 14) | (Int(b[8] & 0x7F) << 7) | Int(b[9] & 0x7F)
        return 10 + size + ((b[5] & 0x10) != 0 ? 10 : 0)
    }

    /// The STREAMINFO of the FLAC file at `url` - nil when it isn't a FLAC or can't be read. The one way a downloaded
    /// copy's is read (DownloadModel's arrival and its check, and FLACCut's). (27 Nov, notes/ios.md "A damaged song stops
    /// looping") Its first 10 bytes read, then - past an ID3v2 tag in front, whatever its length, by a seek - the 42 of
    /// "fLaC" and STREAMINFO: a copy with a big cover in its ID3v2 tag is checked, and the tag is never read into memory
    /// (it ran on the main actor at each arrival). 52 bytes at most.
    public static func read(_ url: URL) -> FLACStreamInfo? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let first = try? handle.read(upToCount: 10), !first.isEmpty else { return nil }
        let at = id3v2Length(first)
        if at > 0 { guard (try? handle.seek(toOffset: UInt64(at))) != nil else { return nil } }
        let head = at > 0 ? Data() : first
        guard let rest = try? handle.read(upToCount: 8 + 34 - head.count) else { return nil }
        return parse(head + rest)
    }

    public var md5Known: Bool { md5.contains { $0 != 0 } }
}

/// (27 Nov, notes/ios.md "A damaged song stops looping") The tags a FLAC file may carry after its audio: an ID3v1 tag
/// (`TAG`, the last 128 bytes) and an APEv2 tag (its 32-byte `APETAGEX` footer last, or just before an ID3v1). They are
/// no part of the stream, but CoreAudio counts them as audio, and its last read of such a file fails (-39) - so the
/// sound check decodes a copy cut off before them. Pure; reads only the file's last bytes.
public enum FLACTail {
    /// How many of a file's last bytes the check needs: an ID3v1 tag and an APEv2 footer before it.
    public static let needed = 128 + 32

    /// The bytes of trailing tags at the end of a file `length` long whose last bytes are `tail` (up to `needed` of
    /// them): 0 for none, or for a footer whose size doesn't fit the file.
    public static func tagBytes(_ tail: Data, length: Int64) -> Int64 {
        let b = [UInt8](tail.suffix(needed))
        var end = b.count
        var tags: Int64 = 0
        if end >= 128, b[end - 128] == 0x54, b[end - 127] == 0x41, b[end - 126] == 0x47 {
            tags = 128
            end -= 128
        }
        guard end >= 32 else { return tags }
        let footer = Array(b[(end - 32)..<end])
        guard Array(footer[0..<8]) == Array("APETAGEX".utf8) else { return tags }
        func le(_ at: Int) -> Int64 {
            Int64(footer[at]) | Int64(footer[at + 1]) << 8 | Int64(footer[at + 2]) << 16 | Int64(footer[at + 3]) << 24
        }
        // the size counts the items and the footer; a header, when the flags say there is one, is 32 more
        let size = le(12)
        let hasHeader = (le(20) & (1 << 31)) != 0
        let ape = size + (hasHeader ? 32 : 0)
        guard size >= 32, tags + ape <= length else { return tags }
        return tags + ape
    }
}

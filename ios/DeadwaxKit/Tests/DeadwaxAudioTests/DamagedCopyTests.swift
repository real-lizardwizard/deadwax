#if canImport(AVFAudio)
import AVFAudio
import DeadwaxCore
import Foundation
import Testing
@testable import DeadwaxAudio

// (27 Nov, notes/ios.md "A damaged song stops looping", after the review) The sound check on real files, made here from
// the verifier's own FLACs: a valid FLAC that carries tags after its audio (ID3v1, APEv2, both), a big ID3v2 tag in
// front, a seek table or padding is matched - and the downloaded file is never changed, its clone gone after; a copy
// cut short or with a byte changed fails the check (a mismatch, or a decode that stops short - both damage). A copy with
// stale bytes after its stream is the system decoder's to judge (2 Dec, notes/ios.md "The damaged-copy tests ask the
// decoder first"): damaged where it reads the tail, matched where it stops at STREAMINFO's count - DecoderProbe asks.

/// The verifier's FLACs (DownloadedCopyTests' fixture): the checkout's, else the test bundle's.
private func fixture(_ name: String) throws -> Data {
    let checkout = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/verifier/\(name)")
    if let data = try? Data(contentsOf: checkout) { return data }
    if let bundled = Bundle.module.resourceURL?.appendingPathComponent("Fixtures/verifier/\(name)"),
       let data = try? Data(contentsOf: bundled) {
        return data
    }
    throw AudioFailure("Fixtures/verifier/\(name) is in neither the checkout nor the test bundle")
}

/// A FLAC taken apart: its metadata blocks (type, body) and its audio frames.
private struct FLACParts {
    var blocks: [(type: UInt8, body: Data)]
    var audio: Data

    init(_ flac: Data) throws {
        let b = [UInt8](flac)
        try #require(b.count > 8 && b[0] == 0x66 && b[1] == 0x4C && b[2] == 0x61 && b[3] == 0x43)
        var at = 4
        var blocks: [(type: UInt8, body: Data)] = []
        while true {
            let last = b[at] & 0x80 != 0
            let length = (Int(b[at + 1]) << 16) | (Int(b[at + 2]) << 8) | Int(b[at + 3])
            blocks.append((b[at] & 0x7F, Data(b[(at + 4)..<(at + 4 + length)])))
            at += 4 + length
            if last { break }
        }
        self.blocks = blocks
        audio = Data(b[at...])
    }

    /// Put back together, the last block flagged last.
    var flac: Data {
        var data = Data("fLaC".utf8)
        for (index, block) in blocks.enumerated() {
            let length = block.body.count
            data.append(contentsOf: [(index == blocks.count - 1 ? 0x80 : 0) | block.type, UInt8((length >> 16) & 0xFF),
                                     UInt8((length >> 8) & 0xFF), UInt8(length & 0xFF)])
            data.append(block.body)
        }
        return data + audio
    }

    /// Where each frame begins in `audio`: a sync code whose header's CRC-8 holds.
    var frames: [Int] {
        let b = [UInt8](audio)
        var out: [Int] = []
        for i in 0..<max(b.count - 16, 0) where b[i] == 0xFF && b[i + 1] & 0xFE == 0xF8 {
            guard let length = Self.headerLength(b, i), crc8(b[i..<(i + length)]) == b[i + length] else { continue }
            out.append(i)
        }
        return out
    }

    /// A frame header's length before its CRC-8: sync, codes, the UTF-8 coded number, and the block size and rate the
    /// codes say follow.
    static func headerLength(_ b: [UInt8], _ i: Int) -> Int? {
        let first = b[i + 4]
        let more: Int
        switch first {
        case 0x00...0x7F: more = 0
        case 0xC0...0xDF: more = 1
        case 0xE0...0xEF: more = 2
        case 0xF0...0xF7: more = 3
        case 0xF8...0xFB: more = 4
        case 0xFC...0xFD: more = 5
        case 0xFE: more = 6
        default: return nil
        }
        let block = b[i + 2] >> 4
        let rate = b[i + 2] & 0x0F
        return 5 + more + (block == 6 ? 1 : block == 7 ? 2 : 0) + (rate == 12 ? 1 : rate == 13 || rate == 14 ? 2 : 0)
    }
}

private func crc8(_ bytes: ArraySlice<UInt8>) -> UInt8 {
    var crc: UInt8 = 0
    for byte in bytes {
        crc ^= byte
        for _ in 0..<8 { crc = crc & 0x80 != 0 ? (crc << 1) ^ 0x07 : crc << 1 }
    }
    return crc
}

private func be(_ value: Int, _ bytes: Int) -> [UInt8] { (0..<bytes).reversed().map { UInt8((value >> ($0 * 8)) & 0xFF) } }

/// An ID3v2.3 tag of `total` bytes: a title frame, then zero padding.
private func id3v2(total: Int) -> Data {
    let title = Data([0]) + Data("A song".utf8)
    var frame = Data("TIT2".utf8) + Data(be(title.count, 4)) + Data([0, 0]) + title
    frame.append(Data(repeating: 0, count: total - 10 - frame.count))
    let size = frame.count
    let header = Data([0x49, 0x44, 0x33, 0x03, 0x00, 0x00, UInt8((size >> 21) & 0x7F), UInt8((size >> 14) & 0x7F),
                       UInt8((size >> 7) & 0x7F), UInt8(size & 0x7F)])
    return header + frame
}

/// An ID3v1 tag: "TAG", a title, the rest spaces and a genre.
private let id3v1 = Data("TAG".utf8) + Data("A song".utf8) + Data(repeating: 0x20, count: 118) + Data([0xFF])

/// An APEv2 tag with one item (a title), its header and footer.
private func apev2(header: Bool = true) -> Data {
    let value = Data("A song".utf8)
    let item = Data([UInt8(value.count), 0, 0, 0, 0, 0, 0, 0]) + Data("Title".utf8) + Data([0]) + value
    func block(isHeader: Bool) -> Data {
        var b = Data("APETAGEX".utf8)
        for word in [2000, item.count + 32, 1, (header ? 1 << 31 : 0) | (isHeader ? 1 << 29 : 0)] {
            b.append(contentsOf: (0..<4).map { UInt8((word >> ($0 * 8)) & 0xFF) })
        }
        return b + Data(repeating: 0, count: 8)
    }
    return (header ? block(isHeader: true) : Data()) + item + block(isHeader: false)
}

/// `flac` as a copy through one reused buffer of `block` bytes writes it (the review's damage.py): its last block whole,
/// the bytes past the stream's end left from the block before.
private func reusedBuffer(_ flac: Data, _ block: Int) -> Data {
    var out = Data()
    var buffer = Data(repeating: 0, count: block)
    var at = 0
    while at < flac.count {
        let chunk = flac[at..<min(at + block, flac.count)]
        buffer.replaceSubrange(0..<chunk.count, with: chunk)
        out.append(buffer)
        at += block
    }
    return out
}

/// What a case is: a valid FLAC (matched everywhere), damaged everywhere, or stale bytes after the stream - damaged where
/// the system's decoder reads the tail, matched where it stops at STREAMINFO's count (DecoderProbe says which).
private enum Kind { case valid, damaged, staleTail }

/// STREAMINFO's count of samples (its 36 bits from byte 13), read by the test's own parse; nil when the encoder left 0.
private func streamInfoSamples(_ parts: FLACParts) -> Int64? {
    guard let info = parts.blocks.first, info.type == 0, info.body.count >= 18 else { return nil }
    let b = [UInt8](info.body)
    let count = (Int64(b[13] & 0x0F) << 32) | (Int64(b[14]) << 24) | (Int64(b[15]) << 16) | (Int64(b[16]) << 8) | Int64(b[17])
    return count > 0 ? count : nil
}

/// A reused buffer's bytes after the stream with no whole frame in them: 1,960 bytes of the last frame again, from part
/// way into it ("a stale tail without them").
private func staleTail(_ parts: FLACParts, _ frames: [Int]) -> Data { parts.audio[(frames[2] + 40)..<(frames[2] + 2_000)] }

/// (2 Dec, notes/ios.md "The damaged-copy tests ask the decoder first") What this system's own decoder does with a stale
/// tail, asked directly: AVAudioFile - opened as the check and FileSource open a file, at its own rate in Float32 - reads
/// the 16/44.1 fixture with "a stale tail without them" after it. Never through FLACVerifier, FLACCut, FileSource,
/// StreamSource or anything else of DeadwaxAudio's. `decoderReadsTheTail` unless the decode ends cleanly at STREAMINFO's
/// count of samples: a file it won't open, a read that throws, or more or fewer frames all read the tail. macOS 27 does
/// (its parser gives the last packet, the one the tail follows, no bytes, so the read fails -39 at frame 2048 - and
/// AudioFileStream never gives that packet either); the runner's macOS 26 stopped at the count (inferred from one run's
/// log). Both damaged-copy tests ask it, never a version number, and print its line - the answer, what it saw, and the
/// system's version.
private struct DecoderProbe {
    let decoderReadsTheTail: Bool
    let saw: String

    var line: String {
        "decoder probe: \(decoderReadsTheTail ? "reads the tail" : "stops at STREAMINFO's count") - \(saw) - "
            + ProcessInfo.processInfo.operatingSystemVersionString
    }

    static func run() throws -> DecoderProbe {
        let flac = try fixture("verify-16-44k.flac")
        let parts = try FLACParts(flac)
        let frames = parts.frames
        try #require(frames.count == 3 && frames[0] == 0, "the fixture's three frames of 1024")
        let count = try #require(streamInfoSamples(parts), "STREAMINFO's count of samples")
        // the fixture without the tail first: decoded cleanly to the count, or the probe's answer would mean nothing
        let whole = try decodedDirectly(flac)
        try #require(whole.failure == nil && whole.frames == count, "the fixture itself, decoded directly: \(whole)")
        let stale = try decodedDirectly(flac + staleTail(parts, frames))
        let clean = stale.failure == nil && stale.frames == count
        let failure = stale.failure.map { ", then \($0)" } ?? ""
        return DecoderProbe(decoderReadsTheTail: !clean, saw: "a stale tail decoded \(stale.frames) of \(count) frames\(failure)")
    }

    /// `data` decoded by AVAudioFile alone, from a file in a folder of its own: the frames read to the file's length, and
    /// what stopped it short.
    private static func decodedDirectly(_ data: Data) throws -> (frames: Int64, failure: String?) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("deadwax-probe-\(UUID().uuidString)",
                                                                                   isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("probe.flac")
        try data.write(to: url)
        let file: AVAudioFile
        do {
            file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        } catch {
            return (0, "it wouldn't open (\((error as NSError).code))")
        }
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4_096))
        var frames: Int64 = 0
        while file.framePosition < file.length {
            do {
                try file.read(into: buffer, frameCount: 4_096)
            } catch {
                return (frames, "a read failed (\((error as NSError).code))")
            }
            guard buffer.frameLength > 0 else { break }
            frames += Int64(buffer.frameLength)
        }
        return (frames, nil)
    }
}

/// Each case of `flac`, by name - and what it is.
private func cases(_ flac: Data) throws -> [(name: String, data: Data, kind: Kind)] {
    let parts = try FLACParts(flac)
    let frames = parts.frames
    try #require(frames.count == 3 && frames[0] == 0, "the fixture's three frames of 1024")
    var seeked = parts
    let points = frames.enumerated().map { index, offset -> Data in
        Data(be(index * 1024, 8) + be(offset, 8) + be(1024, 2))
    }
    seeked.blocks.insert((3, points.reduce(Data(), +)), at: 1)
    var padded = parts
    padded.blocks.append((1, Data(repeating: 0, count: 8_192)))
    let audioStart = flac.count - parts.audio.count
    // a reused buffer's bytes after the stream (the review's 23 files): from part way into a frame, with a whole frame
    // in them or none - and, apart, whole frames alone from a frame's start
    let withWhole = parts.audio[(frames[1] - 1_000)..<(frames[2] + 1_000)]
    let partFrame = staleTail(parts, frames)
    var flipped = flac
    let middle = audioStart + frames[1] + (frames[2] - frames[1]) / 2
    flipped[middle] ^= 0x5A
    return [
        ("clean", flac, .valid),
        ("an ID3v1 tail", flac + id3v1, .valid),
        ("an APEv2 tail", flac + apev2(), .valid),
        ("an APEv2 tail, no header", flac + apev2(header: false), .valid),
        ("APEv2 then ID3v1", flac + apev2() + id3v1, .valid),
        ("an ID3v2 tag of 80 KB", id3v2(total: 80_000) + flac, .valid),
        ("an ID3v2 tag of 80 KB and an ID3v1 tail", id3v2(total: 80_000) + flac + id3v1, .valid),
        ("a seek table", seeked.flac, .valid),
        ("padding", padded.flac, .valid),
        ("a stale tail with whole frames", flac + withWhole, .staleTail),
        ("a stale tail without them", flac + partFrame, .staleTail),
        ("a stale tail, then an ID3v1", flac + partFrame + id3v1, .staleTail),
        ("a reused 6144-byte buffer's copy", reusedBuffer(flac, 6_144), .staleTail),
        ("a reused 8192-byte buffer's copy", reusedBuffer(flac, 8_192), .staleTail),
        ("cut short", flac.prefix(flac.count - 200), .damaged),
        ("a byte flipped mid-stream", flipped, .damaged),
    ]
}

/// A folder of the test's own, deleted after: `music` for the copies, `scratch` for the verifier's clones.
private func withFolders(_ body: (_ music: URL, _ scratch: URL) throws -> Void) throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("deadwax-damaged-\(UUID().uuidString)", isDirectory: true)
    let music = root.appendingPathComponent("music", isDirectory: true)
    let scratch = root.appendingPathComponent("scratch", isDirectory: true)
    try FileManager.default.createDirectory(at: music, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    try body(music, scratch)
}

/// The check's failures - a sound that didn't match, a decode that stopped short: the App gives both `.soundMismatch`.
private func isDamage(_ outcome: FLACVerifier.Outcome) -> Bool {
    if outcome == .mismatch { return true }
    if case .damaged = outcome { return true }
    return false
}

@Suite struct DamagedCopyTests {
    @Test func validFLACsAreMatchedAndDamagedOnesFailTheCheck() throws {
        let probe = try DecoderProbe.run()
        print(probe.line)
        try withFolders { music, scratch in
            for name in ["verify-16-44k.flac", "verify-24-96k.flac"] {
                for (index, item) in try cases(try fixture(name)).enumerated() {
                    let url = music.appendingPathComponent("\(index).flac")
                    try item.data.write(to: url)
                    let info = FLACStreamInfo.read(url)
                    let outcome = FLACVerifier.verify(url, info: info, scratch: scratch)
                    print("verifier: \(name) \(item.name): \(item.data.count) bytes - \(outcome)")
                    switch item.kind {
                    case .valid:
                        #expect(outcome == .matched, "\(name), \(item.name): \(outcome)")
                    case .damaged:
                        #expect(info != nil && isDamage(outcome), "\(name), \(item.name): \(outcome)")
                    case .staleTail:
                        // the system's decoder judges: where it reads the tail the copy is damaged; where it stops at
                        // STREAMINFO's count the song decodes whole with the encoder's sound, and matched is the true
                        // verdict. The check and the probe disagreeing fails here, naming both.
                        if probe.decoderReadsTheTail {
                            #expect(info != nil && isDamage(outcome), "\(name), \(item.name): \(outcome), but \(probe.line)")
                        } else {
                            #expect(outcome == .matched, "\(name), \(item.name): \(outcome), but \(probe.line)")
                        }
                    }
                    // the downloaded file is never changed - its length stays the one deadwax gave - and no clone is left
                    #expect(try Data(contentsOf: url) == item.data, "\(name), \(item.name): the copy itself unchanged")
                    #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty, "\(name), \(item.name)")
                }
            }
        }
    }

    @Test func wholeFramesAfterTheStreamFromAFramesStartAreNeverDecoded() throws {
        // What CoreAudio does, pinned: it decodes STREAMINFO's count of samples and stops - whole frames after the last,
        // from a frame's own start, are never read, by the check or by playback (FileSource reads to the same length).
        // The sound is what the encoder hashed, so it is matched: deadwax's own parser on the server is what refuses
        // such a file (notes/ios.md "A damaged song stops looping").
        try withFolders { music, scratch in
            for name in ["verify-16-44k.flac", "verify-24-96k.flac"] {
                let flac = try fixture(name)
                let parts = try FLACParts(flac)
                let frames = parts.frames
                let url = music.appendingPathComponent(name)
                try (flac + parts.audio[frames[1]..<frames[2]] + parts.audio[frames[0]..<frames[1]]).write(to: url)
                let outcome = FLACVerifier.verify(url, info: FLACStreamInfo.read(url), scratch: scratch)
                print("verifier: \(name) whole frames after the stream, from a frame's start: \(outcome)")
                #expect(outcome == .matched, "\(name): \(outcome)")
            }
        }
    }

    @Test func theCloneIsGoneOnEveryWayOut() throws {
        try withFolders { music, scratch in
            let flac = try fixture("verify-16-44k.flac")
            let url = music.appendingPathComponent("tagged.flac")
            try (flac + id3v1).write(to: url)
            let info = FLACStreamInfo.read(url)
            // stopped before the first chunk
            #expect(FLACVerifier.verify(url, info: info, scratch: scratch, stop: { true }) == .stopped)
            #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty, "stopped")
            // a clone that can't be made (its folder isn't there): the device's trouble, not the copy's - checked later,
            // never a try, and the copy kept as it is (the third commit)
            let nowhere = scratch.appendingPathComponent("gone", isDirectory: true)
            let later = FLACVerifier.verify(url, info: info, scratch: nowhere)
            guard case .later(let words) = later else {
                Issue.record("a clone that can't be made is checked later: \(later)")
                return
            }
            #expect(words.contains("tagged.flac"), "the copy's own name: \(words)")
            #expect(try Data(contentsOf: url) == flac + id3v1)
            // damaged, through a clone
            try (flac.prefix(flac.count - 200) + id3v1).write(to: url)
            #expect(isDamage(FLACVerifier.verify(url, info: info, scratch: scratch)))
            #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty, "damaged")
        }
    }

    @Test func aFileThatCantBeReadIsTheDevicesTroubleOneThatCantBeOpenedIsDamaged() throws {
        try withFolders { music, scratch in
            let flac = try fixture("verify-16-44k.flac")
            let info = try #require(FLACStreamInfo.parse(flac))
            guard case .unreadable = FLACVerifier.verify(music.appendingPathComponent("missing.flac"), info: info,
                                                         scratch: scratch) else {
                Issue.record("a file that isn't there is unreadable")
                return
            }
            // (the third commit) its head alone - STREAMINFO, no audio: its head and tail read, and iOS can't open it -
            // is the copy's bytes, damaged, held as a mismatch is (as unreadable it was asked again at every launch)
            for (name, tail) in [("head.flac", Data()), ("head-tagged.flac", id3v1)] {
                let url = music.appendingPathComponent(name)
                try (flac.prefix(flac.count - (try FLACParts(flac)).audio.count) + tail).write(to: url)
                let outcome = FLACVerifier.verify(url, info: info, scratch: scratch)
                guard case .damaged(let words) = outcome else {
                    Issue.record("\(name): a FLAC iOS can't open is damaged: \(outcome)")
                    continue
                }
                #expect(words.contains(name), "the copy's own name, not the clone's: \(words)")
                #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty, "\(name)")
            }
        }
    }
}

// (27 Nov, notes/ios.md "A damaged song stops looping", the third commit) A FLAC with tags after its audio plays whole:
// FileSource opens the clone the check reads (FLACCut), so the last read no longer fails - the reviewer's trace was
// FileSource's error, the engine's `fail` and `reset()` dropping the ~2 s scheduled ahead, and the App skipping the song
// with a "Skipped" notice and the gapless join lost. On the album's shape: 4096-frame blocks, the last one 544 frames.

/// The album-shaped FLAC (make-test-album.py's `long_signal`): 164,384 frames, 41 blocks, the last 544 frames.
private let longFrames = 40 * 4_096 + 544

/// Every frame `source` gives, each channel, as it plays from (FileSource's reads of `maxFrames`).
private func everyFrame(_ source: PCMSource, maxFrames: AVAudioFrameCount = 22_050) throws -> [[Float]] {
    var out: [[Float]] = []
    while case .frames(let buffer) = try source.read(maxFrames: maxFrames) {
        if out.isEmpty { out = Array(repeating: [], count: Int(buffer.format.channelCount)) }
        for channel in out.indices { out[channel] += samples(buffer, channel: channel) }
    }
    return out
}

/// The tails a downloaded copy may carry after its audio: each is cut off.
private let tagTails: [(name: String, bytes: Data)] = [("an ID3v1 tag", id3v1), ("an APEv2 tag", apev2()),
                                                        ("APEv2 then ID3v1", apev2() + id3v1)]

@Suite(.serialized) struct ATaggedCopyPlaysWholeTests {
    @Test func fileSourceDeliversEveryFrameOfATaggedCopy() throws {
        try withFolders { music, scratch in
            let flac = try fixture("verify-16-44k-long.flac")
            let clean = music.appendingPathComponent("clean.flac")
            try flac.write(to: clean)
            let plain = try FileSource(url: clean, scratch: scratch)
            #expect(!plain.readsACut && plain.length == Int64(longFrames))
            #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty, "no tags: no clone")
            let expected = try everyFrame(plain)
            plain.close()
            try #require(expected.count == 2 && expected[0].count == longFrames && expected[0].last != 0)
            for tail in tagTails {
                let url = music.appendingPathComponent("tagged.flac")
                try (flac + tail.bytes).write(to: url)
                let source = try FileSource(url: url, scratch: scratch)
                #expect(source.readsACut && source.length == Int64(longFrames), "\(tail.name)")
                #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).count == 1, "\(tail.name): its clone")
                let got = try everyFrame(source)
                #expect(got.count == 2 && got[0].count == longFrames, "\(tail.name): \(got.first?.count ?? 0) of \(longFrames) frames")
                #expect(firstDifference(got[0], expected[0]) == nil && firstDifference(got[1], expected[1]) == nil,
                        "\(tail.name): the samples a copy without the tags gives")
                source.close()
                #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty, "\(tail.name): closed, gone")
                // the file itself never changed, its length the one deadwax gave
                #expect(try Data(contentsOf: url) == flac + tail.bytes)
            }
            // a seek into the cut lands where it does in the file without the tags
            let url = music.appendingPathComponent("tagged.flac")
            try (flac + id3v1).write(to: url)
            let late = try FileSource(url: url, start: .frame(Int64(longFrames - 3_000), rate: 44_100), scratch: scratch)
            let tail = try everyFrame(late)
            #expect(firstDifference(tail[0], Array(expected[0].suffix(3_000))) == nil, "\(tail[0].count) frames from the seek")
            // dropped unclosed (the engine's sources are closed; a test's or a failure's may not be): gone with it
        }
    }

    @Test func theCheckReadsTheAlbumsShapeTaggedAndAStopBetweenChunksLeavesNoClone() throws {
        try withFolders { music, scratch in
            let flac = try fixture("verify-16-44k-long.flac")
            let url = music.appendingPathComponent("tagged.flac")
            for tail in [(name: "no tags", bytes: Data())] + tagTails {
                try (flac + tail.bytes).write(to: url)
                let outcome = FLACVerifier.verify(url, info: FLACStreamInfo.read(url), scratch: scratch)
                #expect(outcome == .matched, "\(tail.name): \(outcome)")
            }
            // stopped part way: after two of its six chunks
            try (flac + id3v1).write(to: url)
            var asked = 0
            let stopped = FLACVerifier.verify(url, info: FLACStreamInfo.read(url), scratch: scratch) {
                asked += 1
                return asked > 2
            }
            #expect(stopped == .stopped && asked == 3, "\(stopped), asked \(asked)")
            #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty, "stopped between chunks")
            // cut short in its last frame, through the clone: damaged
            try (flac.prefix(flac.count - 100) + id3v1).write(to: url)
            let short = FLACVerifier.verify(url, info: FLACStreamInfo.read(url), scratch: scratch)
            #expect(isDamage(short), "\(short)")
        }
    }

    @Test func theEngineOfflinePlaysATaggedCopyToItsEnd() throws {
        try withFolders { music, scratch in
            let flac = try fixture("verify-16-44k-long.flac")
            let clean = music.appendingPathComponent("clean.flac")
            try flac.write(to: clean)
            let expected = try everyFrame(try FileSource(url: clean, scratch: scratch))[0]
            for tail in tagTails {
                let url = music.appendingPathComponent("tagged.flac")
                try (flac + tail.bytes).write(to: url)
                // the app's own buffering (PlaybackEngine.Settings' defaults: 0.5 s buffers, 2 s ahead, 1 s to start)
                var settings = PlaybackEngine.Settings()
                settings.offline = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44_100, channels: 2, interleaved: false)
                settings.changeSettleSeconds = 0
                settings.varispeedAtOne = testVarispeedAtOne
                let engine = try PlaybackEngine(settings: settings)
                engine.scheduleLag = testScheduleLag
                let track = EngineTrack(key: 0, audio: EngineTrack.audio(songID: "tagged", level: nil), song: Song(id: "tagged")) { start in
                    try FileSource(url: url, start: start, scratch: scratch)
                }
                engine.play([track], from: 0)
                engine.settle()
                var out: [Float] = []
                // a second past its end
                while out.count < longFrames + 44_100 {
                    out += samples(try engine.renderOffline(4_096), channel: 0)
                    try completionsHandled(engine)
                    engine.settle()
                    if case .failed = engine.phase { break }
                }
                let heard = (out.lastIndex { $0 != 0 } ?? -1) + 1
                print("tagged playback: \(tail.name): \(heard) of \(longFrames) frames heard, \(engine.phase)")
                #expect(engine.stateNow.failure == nil && engine.stateNow.failures == 0,
                        "\(tail.name): no failure - \(String(describing: engine.stateNow.failure))")
                #expect(engine.phase == .ended, "\(tail.name): \(engine.phase)")
                #expect(heard == longFrames, "\(tail.name): \(heard) of \(longFrames) frames - \(Double(longFrames - heard) / 44_100) s short")
                #expect(firstDifference(Array(out.prefix(longFrames)), expected) == nil, "\(tail.name): every sample")
                engine.stop()
            }
        }
    }

    @Test func aWindowOfATaggedCopysLastSecondIsMade() throws {
        // the turntable's windows open a FileSource each (DeckWindows.fill): one to the song's end reads its last frame
        try withFolders { music, scratch in
            let flac = try fixture("verify-16-44k-long.flac")
            let url = music.appendingPathComponent("tagged.flac")
            try (flac + apev2() + id3v1).write(to: url)
            let seconds = Double(longFrames) / 44_100
            let window = try DeckWindows.window(of: url, from: seconds - 1, seconds: 1, outputRate: 44_100, factor: nil)
            #expect(window.pcm?.frames == 44_100 && abs(window.end - seconds) < 1e-3,
                    "\(window.pcm?.frames ?? 0) frames to \(window.end)")
            // what a window's cut costs: a head and a tail read, a clone, a cut and a remove - timed
            var times: [Double] = []
            for _ in 0..<50 {
                let began = Date()
                let source = try FileSource(url: url, scratch: scratch)
                source.close()
                times.append(Date().timeIntervalSince(began))
            }
            let plain = music.appendingPathComponent("plain.flac")
            try flac.write(to: plain)
            var plainTimes: [Double] = []
            for _ in 0..<50 {
                let began = Date()
                let source = try FileSource(url: plain, scratch: scratch)
                source.close()
                plainTimes.append(Date().timeIntervalSince(began))
            }
            let median = { (xs: [Double]) -> Double in xs.sorted()[xs.count / 2] * 1_000 }
            print(String(format: "tagged open: %.2f ms median (an untagged one %.2f ms), %d bytes", median(times), median(plainTimes),
                         flac.count))
            #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty)
        }
    }
}

@Suite struct FLACCutLeftoversTests {
    @Test func aStartSweepsAnEarlierProcesssClonesAndNothingElse() throws {
        try withFolders { music, scratch in
            let manager = FileManager.default
            let before = FLACCut.processStart
            #expect(before <= Date() && before > Date().addingTimeInterval(-24 * 3_600), "\(before)")
            func file(_ name: String, made: Date) throws {
                let url = scratch.appendingPathComponent(name)
                try Data([1, 2, 3]).write(to: url)
                try manager.setAttributes([.creationDate: made], ofItemAtPath: url.path)
            }
            let earlier = before.addingTimeInterval(-60)
            try file("deadwax-check-A.flac", made: earlier)
            try file("deadwax-play-B.flac", made: earlier)
            try file("deadwax-play-C.flac", made: before.addingTimeInterval(1))
            try file("deadwax-scrub-D.flac", made: earlier)
            try file("song.flac", made: earlier)
            #expect(FLACCut.sweep(scratch, before: before) == 2)
            let left = try manager.contentsOfDirectory(atPath: scratch.path).sorted()
            #expect(left == ["deadwax-play-C.flac", "deadwax-scrub-D.flac", "song.flac"], "\(left)")
            // a clone made now is dated now - a clone keeps its source's date otherwise - so a sweep never takes one this
            // process is reading
            let url = music.appendingPathComponent("tagged.flac")
            try (try fixture("verify-16-44k.flac") + id3v1).write(to: url)
            try manager.setAttributes([.creationDate: earlier], ofItemAtPath: url.path)
            let cut = try FLACCut.of(url, prefix: FLACCut.playPrefix, scratch: scratch)
            #expect(cut.isClone && cut.url.lastPathComponent.hasPrefix(FLACCut.playPrefix))
            let made = try #require(try cut.url.resourceValues(forKeys: [.creationDateKey]).creationDate)
            #expect(made >= before, "\(made)")
            #expect(FLACCut.sweep(scratch, before: before) == 0 && manager.fileExists(atPath: cut.url.path))
            cut.remove()
            #expect(!manager.fileExists(atPath: cut.url.path))
            // nothing to cut, or tags after something not a FLAC (an MP3's ID3v1 is its own parser's): the file itself
            let plain = music.appendingPathComponent("plain.flac")
            try fixture("verify-16-44k.flac").write(to: plain)
            let mp3 = music.appendingPathComponent("song.mp3")
            try (Data(repeating: 0xFF, count: 400) + id3v1).write(to: mp3)
            for path in [plain, mp3] {
                let asIs = try FLACCut.of(path, prefix: FLACCut.playPrefix, scratch: scratch)
                #expect(!asIs.isClone && asIs.url == path, "\(path.lastPathComponent)")
                asIs.remove()
                #expect(manager.fileExists(atPath: path.path), "\(path.lastPathComponent): never removed")
            }
            #expect(try manager.contentsOfDirectory(atPath: scratch.path).sorted() == left)
            // a file that isn't there: unread
            #expect(throws: FLACCut.Failure.self) {
                try FLACCut.of(music.appendingPathComponent("missing.flac"), prefix: FLACCut.playPrefix, scratch: scratch)
            }
        }
    }
}

// (the third commit, reported, not fixed) Streaming a tagged copy as it arrives - StreamSource, AudioFileStream's own
// parser, never cut - ends cleanly but 544 frames short on macOS 27: the last packet, the one the tags run into, is
// never given. No failure, no skip; the song's last 12 ms lost, and the next one joining that much early. Pinned as a
// known issue: the day it plays whole, this says so (notes/ios.md "After the second review"). (2 Dec) A known issue
// only where the decoder probe says the system's decoder reads the tail; where it stops at STREAMINFO's count (the
// runner's macOS 26) the stream gave the song whole, and that is expected strictly - either way round, the stream and
// the probe disagreeing fails here (notes/ios.md "The damaged-copy tests ask the decoder first").
@Suite struct StreamingATaggedCopyTests {
    @Test func streamingATaggedCopyAsItArrivesLosesItsLastPacket() throws {
        let probe = try DecoderProbe.run()
        print(probe.line)
        let flac = try fixture("verify-16-44k-long.flac")
        func streamed(_ data: Data, step: Int) throws -> Int {
            let source = try StreamSource(bytes: GrowingBytes(data, step: step), typeHint: kAudioFileFLACType)
            defer { source.close() }
            return try decodeAll(source, maxFrames: 22_050).count
        }
        for step in [16_384, 1_000_000] {
            #expect(try streamed(flac, step: step) == longFrames, "untagged, \(step)-byte steps: whole")
            for tail in tagTails {
                let frames = try streamed(flac + tail.bytes, step: step)
                withKnownIssue("StreamSource drops a tagged FLAC's last packet - expected here by the \(probe.line)") {
                    #expect(frames == longFrames, "\(tail.name), \(step)-byte steps: \(frames) of \(longFrames) - \(probe.line)")
                } when: {
                    probe.decoderReadsTheTail
                }
                #expect(frames >= longFrames - 544, "\(tail.name): never more than its last packet lost")
            }
        }
    }
}
#endif

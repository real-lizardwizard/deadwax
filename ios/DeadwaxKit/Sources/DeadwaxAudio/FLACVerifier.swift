#if canImport(AVFAudio)
import AVFAudio
import DeadwaxCore
import Foundation

/// A downloaded copy's sound, checked (notes/ios-specs/phase2-downloads.md 8.4): the FLAC decoded once **with the
/// decoder playback uses** - AVAudioFile at the file's own rate in Float32, exactly as FileSource opens it - each sample
/// turned back to its integer, packed as FLAC hashes it (Core's FLACMD5) and the MD5 of it all compared with STREAMINFO's.
/// That proves the bytes, and that iOS reads them as the encoder meant. Reading only: nothing here plays, and nothing
/// here touches the engine.
public enum FLACVerifier {
    /// What the decode found.
    public enum Outcome: Equatable, Sendable {
        /// The decoded sound is what the encoder hashed.
        case matched
        /// It isn't: the copy is deleted, and is a try - and one of the check's.
        case mismatch
        /// There's nothing to compare: not a FLAC, an all-zero MD5, or more than 24 bits (Float32 can't hold it exactly).
        case bySize
        /// iOS couldn't read the file's bytes, or had no memory for a buffer - which may be this device's own trouble:
        /// a try, and one more at each launch. The system's words, for Debug.
        case unreadable(String)
        /// (27 Nov, notes/ios.md "A damaged song stops looping") Its head and its tail were read, but iOS couldn't open
        /// it, or it didn't decode to its end - a frame cut short, a byte changed, stale bytes after the stream: the
        /// copy is damaged, as a mismatch is. The system's words, for Debug.
        case damaged(String)
        /// (the third commit) A clone to cut its tags off couldn't be made - the device's trouble, its temporary folder
        /// full or gone, not the copy's: kept, unchecked, and checked again at the next settle, as a stopped check is.
        /// Never a try. The system's words, for Debug.
        case later(String)
        /// `stop` said to stop (the app going away): checked again later. Never a try.
        case stopped
    }

    /// Frames decoded at a time.
    static let chunk: AVAudioFrameCount = 32_768

    /// Checks the FLAC at `url` against `info` (its STREAMINFO, read by Core's FLACStreamInfo; nil when it isn't one).
    /// `stop` is asked between chunks. Runs where it is called - the App calls it at utility priority, one song at a time.
    ///
    /// (27 Nov) A file that ends in an ID3v1 or an APEv2 tag (FLACTail) is checked through FLACCut's clone of it in
    /// `scratch` cut off before the tags - the bytes playback reads (FileSource opens the same cut): CoreAudio counts the
    /// tags as audio, and its last read of the file itself fails. The downloaded file is never changed - its length
    /// stays the one deadwax gave - and the clone is removed on every way out of here.
    public static func verify(_ url: URL, info: FLACStreamInfo?, scratch: URL = FileManager.default.temporaryDirectory,
                              stop: () -> Bool = { false }) -> Outcome {
        guard let info, DownloadRules.checkAfterLength(info) == .unchecked else { return .bySize }
        let name = url.lastPathComponent
        let cut: FLACCut
        do {
            cut = try FLACCut.of(url, prefix: FLACCut.checkPrefix, scratch: scratch)
        } catch FLACCut.Failure.uncut(let words) {
            return .later("iOS couldn't cut a copy of \(name) to check: \(words)")
        } catch {
            return .unreadable("iOS couldn't read \(name): \((error as? FLACCut.Failure)?.words ?? error.localizedDescription)")
        }
        defer { cut.remove() }
        return decode(cut.url, name: name, info: info, stop: stop)
    }

    /// The decode itself, of the file at `url` (the copy, or its clone cut before its tags); `name` is the copy's.
    static func decode(_ url: URL, name: String, info: FLACStreamInfo, stop: () -> Bool) -> Outcome {
        let file: AVAudioFile
        do {
            file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        } catch {
            // (the third commit) its head (STREAMINFO) and its tail were just read: a FLAC iOS can't open is the copy's
            // bytes - a damaged one, held as a mismatch is, never asked for again at every launch
            return .damaged("iOS couldn't open \(name): \(error.localizedDescription)")
        }
        let format = file.processingFormat
        guard Int(format.channelCount) == info.channels else { return .mismatch }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunk) else {
            return .unreadable("No memory for a buffer of \(chunk) frames.")
        }
        var hash = MD5()
        var packed: [UInt8] = []
        var frames: Int64 = 0
        while file.framePosition < file.length {
            if stop() { return .stopped }
            do {
                try file.read(into: buffer, frameCount: chunk)
            } catch {
                // the file opened: a read that fails after that is the copy's bytes (cut short, changed, stale)
                return .damaged("iOS couldn't decode \(name) to its end, at frame \(frames): \(error.localizedDescription)")
            }
            let count = Int(buffer.frameLength)
            guard count > 0, let data = buffer.floatChannelData else { break }
            let channels = (0..<Int(format.channelCount)).map { UnsafePointer(data[$0]) }
            packed.removeAll(keepingCapacity: true)
            FLACMD5.pack(channels, frames: count, bits: info.bitsPerSample, into: &packed)
            hash.update(packed)
            frames += Int64(count)
        }
        if info.totalSamples > 0 && frames != info.totalSamples { return .mismatch }
        return FLACMD5.verdict(hash.finish(), info) == .matched ? .matched : .mismatch
    }

    /// `verify`, with how long it took in seconds (Debug shows the time each check took: the plan's R9).
    public static func timed(_ url: URL, info: FLACStreamInfo?, scratch: URL = FileManager.default.temporaryDirectory,
                             stop: () -> Bool = { false }) -> (Outcome, Double) {
        let began = Date()
        let outcome = verify(url, info: info, scratch: scratch, stop: stop)
        return (outcome, Date().timeIntervalSince(began))
    }
}
#endif

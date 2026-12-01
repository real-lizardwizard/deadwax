#if canImport(AVFAudio)
import DeadwaxCore
import Darwin
import Foundation

/// (27 Nov, notes/ios.md "A damaged song stops looping", the third commit) A FLAC whose audio is followed by an ID3v1 or
/// an APEv2 tag (Core's FLACTail), opened through a clone of it cut off before the tags. CoreAudio counts such a tag as
/// audio, and its last read of the file fails (-39) on the frame that holds the song's last real samples: the sound check
/// called the copy damaged, and playback lost that frame - the engine's failure dropped the ~2 s it had scheduled ahead,
/// and the song was skipped. One helper for both, so the check (FLACVerifier) and playback (FileSource) read the very
/// same bytes.
///
/// The clone is made in `scratch` - the app's temporary folder, on the same APFS volume as the downloads and the stream
/// cache, so no bytes are copied - named with the caller's prefix and given a creation date of its own (an APFS clone
/// keeps its source's). It is removed by `remove()`, or when this goes; one a force-quit left is removed at the next
/// start (`sweep`). The file itself is never changed. A file that isn't a FLAC, or has nothing after its audio, is
/// opened as it is: no clone.
public final class FLACCut: @unchecked Sendable {
    /// The start of the name of a clone the sound check made.
    public static let checkPrefix = "deadwax-check-"
    /// ... and of one playback made.
    public static let playPrefix = "deadwax-play-"

    /// Why there is no cut: the file's last bytes couldn't be read, or a clone of it couldn't be made (the device's
    /// trouble: its temporary folder full or gone). The system's words.
    public enum Failure: Error, Sendable, Equatable {
        case unread(String)
        case uncut(String)

        public var words: String {
            switch self {
            case .unread(let words), .uncut(let words): return words
            }
        }
    }

    /// What to open: the clone, or the file itself when there is nothing to cut.
    public let url: URL
    /// Whether `url` is a clone (removed by `remove()`).
    public let isClone: Bool
    private let lock = NSLock()
    private var made: URL?

    private init(_ url: URL, clone: Bool) {
        self.url = url
        isClone = clone
        made = clone ? url : nil
    }

    deinit { remove() }

    /// `file` as it is to be opened: itself when nothing follows its audio or it isn't a FLAC, else a clone in `scratch`
    /// cut before its tags, named `prefix`... Throws `unread` when its last bytes can't be read, `uncut` when a clone
    /// can't be made (none is left behind).
    public static func of(_ file: URL, prefix: String, scratch: URL = FileManager.default.temporaryDirectory) throws -> FLACCut {
        let end: (length: Int64, tags: Int64)
        do {
            end = try tail(file)
        } catch {
            throw Failure.unread(error.localizedDescription)
        }
        // nothing after the audio - or tags after something not a FLAC (an MP3's ID3v1 is its parser's): as it is
        guard end.tags > 0, FLACStreamInfo.read(file) != nil else { return FLACCut(file, clone: false) }
        let manager = FileManager.default
        let clone = scratch.appendingPathComponent("\(prefix)\(UUID().uuidString).flac", isDirectory: false)
        do {
            try manager.copyItem(at: file, to: clone)
            let handle = try FileHandle(forWritingTo: clone)
            defer { try? handle.close() }
            try handle.truncate(atOffset: UInt64(end.length - end.tags))
        } catch {
            try? manager.removeItem(at: clone)
            throw Failure.uncut(error.localizedDescription)
        }
        // its own creation date: a sweep at a later start knows it for a leftover by it, and never takes one of this
        // process's (the sweep runs before any is made)
        try? manager.setAttributes([.creationDate: Date()], ofItemAtPath: clone.path)
        return FLACCut(clone, clone: true)
    }

    /// The clone removed (nothing for the file itself); again is nothing.
    public func remove() {
        let gone: URL? = lock.withLock {
            defer { made = nil }
            return made
        }
        if let gone { try? FileManager.default.removeItem(at: gone) }
    }

    /// The file's length, and the bytes of tags after its audio (FLACTail) - from its last bytes only.
    static func tail(_ url: URL) throws -> (length: Int64, tags: Int64) {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let length = try handle.seekToEnd()
        try handle.seek(toOffset: length > UInt64(FLACTail.needed) ? length - UInt64(FLACTail.needed) : 0)
        let last = try handle.read(upToCount: FLACTail.needed) ?? Data()
        return (Int64(length), FLACTail.tagBytes(last, length: Int64(length)))
    }

    // MARK: leftovers

    /// When this process began (the kernel's record of it), else the first ask of it.
    public static let processStart: Date = {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0, size > 0 else { return Date() }
        // (C's p_starttime is a macro for this field of the union)
        let began = info.kp_proc.p_un.__p_starttime
        guard began.tv_sec > 0 else { return Date() }
        return Date(timeIntervalSince1970: Double(began.tv_sec) + Double(began.tv_usec) / 1_000_000)
    }()

    /// The clones an earlier process left in `scratch` - force-quit, or ended by iOS, mid-check or mid-song: every file
    /// named with either prefix and created before `before` (this process's start) removed. The App calls it first
    /// thing at launch, before a check or the player opens anything. How many went.
    @discardableResult
    public static func sweep(_ scratch: URL = FileManager.default.temporaryDirectory, before: Date = processStart) -> Int {
        let manager = FileManager.default
        guard let listed = try? manager.contentsOfDirectory(at: scratch, includingPropertiesForKeys: [.creationDateKey])
        else { return 0 }
        var removed = 0
        for url in listed {
            let name = url.lastPathComponent
            guard name.hasPrefix(checkPrefix) || name.hasPrefix(playPrefix),
                  let created = try? url.resourceValues(forKeys: [.creationDateKey]).creationDate, created < before
            else { continue }
            if (try? manager.removeItem(at: url)) != nil { removed += 1 }
        }
        return removed
    }
}
#endif

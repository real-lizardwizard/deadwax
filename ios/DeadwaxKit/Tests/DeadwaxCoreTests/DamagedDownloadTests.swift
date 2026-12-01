import Foundation
import Testing
@testable import DeadwaxCore

// (27 Nov, notes/ios.md "A damaged song stops looping") A downloaded song whose sound fails the check three times - a
// sound that doesn't match its fingerprint, or a decode that stops short - is the server's copy damaged: fetching it
// again brings the same bytes. It stays given up on across launches, and is asked for again only when deadwax gives its
// file another size (the server copy's identity) or a person asks for it. Every other failure keeps its own rule.

private func song(id: String = "s1", album: String = "al-1", size: Int64? = 1_000, format: String = "raw") -> DownloadRecord {
    DownloadRecord(id: id, albumID: album, disc: 1, track: 1, format: format, suffix: format == "raw" ? "flac" : "mp3",
                   sizeExpected: format == "raw" ? size : nil, duration: 200, wantedAt: 1)
}

/// A copy of `record` arrived at its length, then its check's failure - as DownloadModel's `checked` applies a mismatch
/// and a decode that stopped short alike.
private func soundFailed(_ record: DownloadRecord) -> DownloadRecord {
    var r = DownloadRules.apply(.taskMade("t"), to: record)
    r = DownloadRules.apply(.arrived(bytes: r.sizeExpected ?? 1_000, check: .unchecked, flac: nil, at: 1), to: r)
    return DownloadRules.apply(.soundMismatch, to: r)
}

/// The record after `maxTries` copies arrived at their length and failed the sound check.
private func damaged(id: String = "s1", album: String = "al-1", size: Int64 = 1_000) -> DownloadRecord {
    var r = song(id: id, album: album, size: size)
    for _ in 1...DownloadRules.maxTries { r = soundFailed(r) }
    return r
}

/// A record given up on with `failure`, as `tried` leaves one (an older build's, whose rows have no sound tries).
private func failed(_ failure: DownloadFailure, id: String = "s1", album: String = "al-1") -> DownloadRecord {
    var r = song(id: id, album: album)
    r.state = .failed
    r.tries = DownloadRules.maxTries
    r.failure = failure
    return r
}

@Suite struct DamagedDownloadTests {
    @Test func aDamagedSongStaysGivenUpOnAcrossLaunches() {
        let r = damaged()
        #expect(r.state == .failed && r.failure == .soundMismatch && r.tries == DownloadRules.maxTries)
        #expect(r.soundTries == DownloadRules.maxTries)
        #expect(DownloadRules.isDamaged(r))
        var launched = r
        for _ in 0..<5 { launched = DownloadRules.atLaunch(launched, recheck: false) }
        #expect(launched == r, "five launches: still given up on, and no try spent")
        #expect(DownloadRules.state(launched) == .failed(.soundMismatch))
        // short of the last try, a sound that didn't match is a try like any other
        let once = soundFailed(song())
        #expect(once.state == .wanted && once.tries == 1 && once.soundTries == 1 && !DownloadRules.isDamaged(once))
    }

    @Test func damagedIsThreeOfTheChecksFailuresNotOne() {
        // two copies that arrived the wrong length, then one that failed its check: given up on, but not damaged - the
        // check failed once, and a launch gives it its one more try
        var r = song()
        for _ in 0..<2 {
            r = DownloadRules.apply(.taskMade("t"), to: r)
            r = DownloadRules.apply(.wrongLength, to: r)
        }
        r = soundFailed(r)
        #expect(r.state == .failed && r.failure == .soundMismatch && r.soundTries == 1)
        #expect(!DownloadRules.isDamaged(r))
        // each launch's one more try failing its check counts; the third makes it damaged, and it is held
        r = DownloadRules.atLaunch(r, recheck: false)
        #expect(r.state == .wanted)
        r = soundFailed(r)
        #expect(r.state == .failed && r.soundTries == 2 && !DownloadRules.isDamaged(r))
        r = soundFailed(DownloadRules.atLaunch(r, recheck: false))
        #expect(r.soundTries == 3 && DownloadRules.isDamaged(r))
        #expect(DownloadRules.atLaunch(r, recheck: false) == r)
        // a copy that matched starts the count again: two failures and a match are no damage
        var again = soundFailed(soundFailed(song()))
        again = DownloadRules.apply(.taskMade("t"), to: again)
        again = DownloadRules.apply(.arrived(bytes: 1_000, check: .unchecked, flac: nil, at: 2), to: again)
        #expect(again.soundTries == 2, "arriving clears the failure, not the check's count")
        again = DownloadRules.apply(.checked(.matched), to: again)
        #expect(again.soundTries == 0 && again.state == .done)
        // checked by size is no match: the count stays
        var sized = soundFailed(song())
        sized = DownloadRules.apply(.arrived(bytes: 1_000, check: .unchecked, flac: nil, at: 2), to: sized)
        #expect(DownloadRules.apply(.checked(.bySize), to: sized).soundTries == 1)
    }

    @Test func itIsAskedForAgainWhenTheServersCopyChanges() {
        let r = damaged(size: 1_000)
        #expect(DownloadRules.apply(.sizeAnswered(1_000), to: r) == r, "the same size: the same copy, still given up on")
        let changed = DownloadRules.apply(.sizeAnswered(994), to: r)
        #expect(changed.state == .wanted && changed.tries == 0 && changed.soundTries == 0 && changed.failure == nil)
        #expect(changed.wait == nil && changed.sizeExpected == 994, "fetched at the size deadwax gives now")
        #expect(!DownloadRules.isDamaged(changed))
        #expect(DownloadRules.apply(.sizeAnswered(0), to: r) == r, "no size is no answer")
        // (after the review) the same size answered again after that retry - the next launch's read - changes nothing
        #expect(DownloadRules.apply(.sizeAnswered(994), to: changed) == changed)
        // and once it is damaged again at that size, the same answer leaves it held
        var held = changed
        for _ in 1...DownloadRules.maxTries { held = soundFailed(held) }
        #expect(DownloadRules.isDamaged(held) && DownloadRules.apply(.sizeAnswered(994), to: held) == held)
        // (the third commit) any change of a size it had is another file: the old one's failed checks no longer count -
        // not only once they made it damaged
        let twice = soundFailed(soundFailed(song(size: 1_000)))
        #expect(twice.soundTries == 2 && twice.state == .wanted && !DownloadRules.isDamaged(twice))
        let other = DownloadRules.apply(.sizeAnswered(994), to: twice)
        #expect(other.soundTries == 0 && other.sizeExpected == 994 && other.tries == twice.tries, "only the check's count")
        #expect(DownloadRules.apply(.sizeAnswered(1_000), to: twice).soundTries == 2, "the same size: the same file")
        // a size learned where none was known is no change of file
        var unsized = soundFailed(song(size: nil))
        unsized.soundTries = 2
        #expect(DownloadRules.apply(.sizeAnswered(1_000), to: unsized).soundTries == 2)
    }

    @Test func aPersonsAskAsksItAfresh() {
        let r = damaged()
        let retried = DownloadRules.apply(.retry, to: r)
        #expect(retried.state == .wanted && retried.tries == 0 && retried.soundTries == 0 && retried.failure == nil)
        // a person's Download or Download Again (and a playlist's ask) asks it afresh; your library's leaves it
        #expect(DownloadRules.asked(r, byHand: true) == retried)
        #expect(DownloadRules.asked(r, byHand: false) == r)
        // asking a song that isn't given up on changes nothing
        let wanted = song()
        #expect(DownloadRules.asked(wanted, byHand: true) == wanted && DownloadRules.asked(wanted, byHand: false) == wanted)
    }

    @Test func everyOtherFailureKeepsItsRule() {
        let others: [DownloadFailure] = [.wrongSize, .unreadable, .unsaved, .offline(reason: "lost"),
                                         .timeout(reason: "slow"), .answered(status: 500, detail: nil)]
        for failure in others {
            let r = failed(failure)
            #expect(!DownloadRules.isDamaged(r), "\(failure.code)")
            let launched = DownloadRules.atLaunch(r, recheck: false)
            #expect(launched.state == .wanted && launched.tries == r.tries, "\(failure.code): a launch's one more try")
            #expect(DownloadRules.asked(r, byHand: false).state == .wanted, "\(failure.code): any ask retries it")
            let sized = DownloadRules.apply(.sizeAnswered(990), to: r)
            #expect(sized.state == .failed && sized.tries == r.tries && sized.sizeExpected == 990,
                    "\(failure.code): a new size is kept, nothing else")
        }
        // a copy iOS couldn't open or read is no check's failure: its count stays
        var unreadable = DownloadRules.apply(.arrived(bytes: 1_000, check: .unchecked, flac: nil, at: 1), to: song())
        unreadable = DownloadRules.apply(.unreadable, to: unreadable)
        #expect(unreadable.soundTries == 0 && unreadable.tries == 1)
        // a cancel and a wait are no try at all
        let out = DownloadRules.apply(.taskMade("t"), to: song())
        let cancelled = DownloadRules.apply(.cancelled(resume: nil), to: out)
        #expect(cancelled.state == .wanted && cancelled.tries == 0 && !DownloadRules.isDamaged(cancelled))
        let away = DownloadRules.apply(.noAnswer(.offline(reason: "lost"), resume: nil, counts: false), to: out)
        #expect(away.state == .wanted && away.tries == 0)
    }

    @Test func aSizeAnswerDoesWhatItDidForEverySongElse() {
        // a copy here of another length isn't the file deadwax has now: asked for again
        let here = DownloadRules.apply(.arrived(bytes: 1_000, check: .matched, flac: nil, at: 5), to: song())
        let replaced = DownloadRules.apply(.sizeAnswered(1_200), to: here)
        #expect(replaced.state == .wanted && replaced.bytes == nil && replaced.sizeExpected == 1_200 && replaced.tries == 0)
        // a copy whose length it is stays, the size learned
        let unsized = DownloadRules.apply(.arrived(bytes: 1_000, check: .matched, flac: nil, at: 5), to: song(size: nil))
        let learned = DownloadRules.apply(.sizeAnswered(1_000), to: unsized)
        #expect(learned.state == .done && learned.bytes == 1_000 && learned.sizeExpected == 1_000)
        // waiting: the size learned
        #expect(DownloadRules.apply(.sizeAnswered(1_200), to: song(size: nil)).sizeExpected == 1_200)
        // a transcode has no size
        let transcode = song(format: "mp3")
        #expect(DownloadRules.apply(.sizeAnswered(1_200), to: transcode) == transcode)
    }

    @Test func aLaunchReadsAgainOnlyTheAlbumsOfDamagedSongs() {
        var tried = song(id: "s2", album: "al-2")
        tried.tries = 1
        let here = DownloadRules.apply(.arrived(bytes: 1_000, check: .matched, flac: nil, at: 5), to: song(id: "s3", album: "al-3"))
        let records = [damaged(id: "s1", album: "al-1"), tried, here, failed(.wrongSize, id: "s4", album: "al-4"),
                       failed(.soundMismatch, id: "s5", album: "al-5"), damaged(id: "s6", album: "al-1"),
                       damaged(id: "s7", album: "")]
        #expect(DownloadRules.albumsReadAgain(records, online: true) == ["al-1"],
                "damaged songs' albums only, each once - not a song that spent a try, nor one given up on otherwise")
        // the carry-over's songs too, at its launch
        #expect(DownloadRules.albumsReadAgain(records, carried: ["s5", "s3"], online: true) == ["al-1", "al-3", "al-5"])
        // offline, nothing is read
        #expect(DownloadRules.albumsReadAgain(records, carried: ["s5"], online: false).isEmpty)
        #expect(DownloadRules.albumsReadAgain([song(), tried, here], online: true).isEmpty)
    }

    @Test func theCarryOverAsksAnOlderBuildsCheckedFailuresAfreshOnce() {
        // an older build gave these up on after their check (no sound tries kept): asked afresh, all three tries back
        for failure in [DownloadFailure.soundMismatch, .unreadable] {
            let r = failed(failure)
            #expect(DownloadRules.carriedOver(r), "\(failure.code)")
            let carried = DownloadRules.atLaunch(r, recheck: true)
            #expect(carried.state == .wanted && carried.tries == 0 && carried.soundTries == 0 && carried.failure == nil,
                    "\(failure.code)")
            // at any other launch, only the launch's one more try
            let launched = DownloadRules.atLaunch(r, recheck: false)
            #expect(launched.state == .wanted && launched.tries == DownloadRules.maxTries, "\(failure.code)")
        }
        // every other failure, and a song not given up on, as a launch leaves it
        for record in [failed(.wrongSize), failed(.offline(reason: "lost")), song(), damaged().with(state: .done)] {
            #expect(!DownloadRules.carriedOver(record))
            #expect(DownloadRules.atLaunch(record, recheck: true) == DownloadRules.apply(.launched, to: record))
        }
        // its key, once
        #expect(DownloadRules.recheckKey == "damage_recheck")
    }

    @Test func itSaysSoInAListenersWords() {
        let server = try? ServerAddress.parse("10.0.0.2:8090").get()
        // (the third commit) the words key on being held: given up on after the check failed once - two wrong lengths
        // before it - it is tried again, and nothing says the server's copy is damaged
        var once = song()
        for _ in 0..<2 { once = DownloadRules.apply(.wrongLength, to: DownloadRules.apply(.taskMade("t"), to: once)) }
        once = soundFailed(once)
        #expect(once.state == .failed && once.failure == .soundMismatch && !DownloadRules.isDamaged(once))
        for admin in [false, true] {
            for device in [Device.iPhone, .mac] {
                let held = damaged()
                let line = DownloadWords.failure(held.failure!, songID: "s1", server: server, admin: admin,
                                                 held: DownloadRules.isDamaged(held), device: device)
                #expect(line.text == "Can't keep this song: the copy on the server is damaged.")
                // the check's own words are for whoever runs deadwax alone - and so is the file to replace
                #expect((line.detail != nil) == admin)
                #expect(line.advice == (admin ? "Replace the file on the server, then Try again."
                                              : "Try again - if it keeps happening, tell whoever runs deadwax."))
                let again = DownloadWords.failure(once.failure!, songID: "s1", server: server, admin: admin,
                                                  held: DownloadRules.isDamaged(once), device: device)
                #expect(again.text == "The copy didn't pass its sound check.")
                #expect(!again.text.contains("damaged") && (again.detail != nil) == admin)
                #expect(again.advice == (admin ? "Try again." : "Try again - if it keeps happening, tell whoever runs deadwax."))
                // and held is what says so: the failure alone, not
                #expect(DownloadWords.failure(.soundMismatch, songID: "s1", server: server, admin: admin, device: device) == again)
            }
        }
    }

    @Test func aFLACCheckedOnlyBySizeIsNeverCountedAsChecked() {
        func copy(_ suffix: String, _ check: CopyCheck, flac: FLACFacts? = nil) -> DownloadRecord {
            var r = song(format: suffix == "flac" ? "raw" : "mp3")
            r.suffix = suffix
            r = DownloadRules.apply(.arrived(bytes: 1_000, check: check, flac: flac, at: 1), to: r)
            return r
        }
        let facts = FLACFacts(rate: 44_100, bits: 16, md5: "4f1c00000000000000000000000000e2")
        // a FLAC whose STREAMINFO couldn't be read (an ID3v2 tag too big for an older build) is kept by size
        #expect(DownloadRules.verdict([copy("flac", .bySize)]) == .bySize)
        #expect(DownloadRules.verdict([copy("flac", .matched, flac: facts), copy("FLAC", .bySize)]) == .bySize)
        #expect(DownloadRules.verdict([copy("flac", .matched, flac: facts), copy("mp3", .bySize)]) == .checked)
        #expect(DownloadRules.verdict([copy("flac", .unchecked, flac: facts)]) == .checking)
    }
}

private extension DownloadRecord {
    func with(state: StoredState) -> DownloadRecord {
        var r = self
        r.state = state
        return r
    }
}

// (27 Nov, after the review) A downloaded copy's STREAMINFO read from as much of its head as it needs, and the tags after
// its audio that the sound check cuts off a clone.

private func streamInfo(rate: Int = 44_100, channels: Int = 2, bits: Int = 16, total: Int64 = 1_000) -> Data {
    FLACStreamInfoTests.header(rate: rate, channels: channels, bits: bits, total: total, md5: (0..<16).map { UInt8($0 + 1) })
}

/// An ID3v2.4 tag of `payload` bytes (zeros), its 10-byte header with the syncsafe size.
private func id3v2(_ payload: Int, footer: Bool = false) -> Data {
    var data = Data([0x49, 0x44, 0x33, 0x04, 0x00, footer ? 0x10 : 0x00,
                     UInt8((payload >> 21) & 0x7F), UInt8((payload >> 14) & 0x7F),
                     UInt8((payload >> 7) & 0x7F), UInt8(payload & 0x7F)])
    data.append(Data(repeating: 0, count: payload))
    if footer { data.append(Data("3DI".utf8) + Data(repeating: 0, count: 7)) }
    return data
}

/// An ID3v1 tag: "TAG" and 125 bytes.
private let id3v1 = Data("TAG".utf8) + Data(repeating: 0x20, count: 125)

/// An APEv2 tag of `items` bytes of items: a header when `header`, the items, the 32-byte footer.
private func ape(items: Int, header: Bool) -> Data {
    func block(isHeader: Bool) -> Data {
        var b = Data("APETAGEX".utf8)
        func le(_ value: UInt32) { b.append(contentsOf: [0, 8, 16, 24].map { UInt8((value >> UInt32($0)) & 0xFF) }) }
        le(2000)
        le(UInt32(items + 32))
        le(1)
        le((header ? 1 << 31 : 0) | (isHeader ? 1 << 29 : 0))
        b.append(Data(repeating: 0, count: 8))
        return b
    }
    var data = header ? block(isHeader: true) : Data()
    data.append(Data(repeating: 0x41, count: items))
    data.append(block(isHeader: false))
    return data
}

@Suite struct FLACHeadAndTailTests {
    @Test func anID3v2TagOfAnySizeIsSkipped() throws {
        for payload in [0, 128, 58_000, 76_000, 300_000] {
            let data = id3v2(payload) + streamInfo()
            #expect(FLACStreamInfo.parse(data)?.sampleRate == 44_100, "\(payload)")
            #expect(FLACStreamInfo.id3v2Length(data.prefix(10)) == 10 + payload, "\(payload)")
            // one byte short of the STREAMINFO is not enough
            #expect(FLACStreamInfo.parse(data.prefix(10 + payload + 41)) == nil, "\(payload)")
        }
        #expect(FLACStreamInfo.parse(id3v2(100, footer: true) + streamInfo())?.channels == 2, "a footer is 10 more")
        #expect(FLACStreamInfo.id3v2Length(streamInfo()) == 0 && FLACStreamInfo.id3v2Length(Data([0x49, 0x44])) == 0)
    }

    @Test func aFilesStreamInfoIsReadFromAsMuchOfItsHeadAsItNeeds() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("deadwax-head-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for payload in [0, 58_000, 76_000, 200_000] {
            let url = folder.appendingPathComponent("\(payload).flac")
            try (id3v2(payload) + streamInfo(rate: 96_000, bits: 24) + Data(repeating: 0xAB, count: 4_096)).write(to: url)
            let info = try #require(FLACStreamInfo.read(url), "\(payload)")
            #expect(info.sampleRate == 96_000 && info.bitsPerSample == 24 && info.md5Known, "\(payload)")
        }
        // (the third commit) the tag is seeked past, never read into memory (it ran on the main actor at each arrival):
        // one of 20 MB - a hole in the file - and the 42 bytes after it
        let big = folder.appendingPathComponent("big.flac")
        let payload = 20_000_000
        try id3v2(payload).prefix(10).write(to: big)
        let handle = try FileHandle(forWritingTo: big)
        try handle.seek(toOffset: UInt64(10 + payload))
        try handle.write(contentsOf: streamInfo(rate: 48_000))
        try handle.close()
        #expect(FLACStreamInfo.read(big)?.sampleRate == 48_000)
        // a tag that says it is longer than the file: nothing after it to read
        let past = folder.appendingPathComponent("past.flac")
        try id3v2(64).prefix(10).write(to: past)
        #expect(FLACStreamInfo.read(past) == nil)
        let short = folder.appendingPathComponent("short.flac")
        try streamInfo().prefix(20).write(to: short)
        #expect(FLACStreamInfo.read(short) == nil)
        #expect(FLACStreamInfo.read(folder.appendingPathComponent("none.flac")) == nil)
        let empty = folder.appendingPathComponent("empty.flac")
        try Data().write(to: empty)
        #expect(FLACStreamInfo.read(empty) == nil)
    }

    @Test func theTagsAfterTheAudio() {
        let audio = Data(repeating: 0x55, count: 5_000)
        func tags(_ data: Data) -> Int64 { FLACTail.tagBytes(data.suffix(FLACTail.needed), length: Int64(data.count)) }
        #expect(tags(audio) == 0)
        #expect(tags(audio + id3v1) == 128)
        #expect(tags(audio + ape(items: 300, header: false)) == 332)
        #expect(tags(audio + ape(items: 300, header: true)) == 364)
        #expect(tags(audio + ape(items: 300, header: true) + id3v1) == 364 + 128)
        #expect(tags(audio + ape(items: 0, header: false) + id3v1) == 32 + 128)
        // a footer whose size is past the file's start, or under its own 32 bytes, isn't one: the ID3v1 alone
        var bogus = ape(items: 300, header: false)
        bogus[bogus.count - 32 + 12] = 0xFF
        bogus[bogus.count - 32 + 13] = 0xFF
        bogus[bogus.count - 32 + 14] = 0xFF
        #expect(tags(Data(repeating: 0, count: 100) + bogus + id3v1) == 128)
        var small = ape(items: 0, header: false)
        small[small.count - 32 + 12] = 8
        #expect(tags(audio + small) == 0)
        // fewer bytes than a tag, and "TAG" anywhere but 128 from the end
        #expect(FLACTail.tagBytes(Data("TAG".utf8), length: 3) == 0)
        #expect(tags(audio + id3v1 + Data([0])) == 0)
    }
}

import Foundation

/// (C1 - notes/ios.md "More columns to tick (C1)") The words of the columns the Mac's lists gain hidden until ticked:
/// Albums' Length and Added, and an album's or a playlist's songs' Year, Format, Quality and Size. Each is blank for
/// what Navidrome didn't give - never "0", "0 MB" or a dash - as the lists' other cells are.
public enum MacColumnFacts {
    /// Albums' Length: "48 min", "1h 4m" - the Playlists list's words; blank for none or 0.
    public static func length(_ album: IndexAlbum) -> String {
        guard let seconds = album.duration, seconds > 0 else { return "" }
        return MacAlbumFacts.length(seconds)
    }

    /// Albums' Added: when Navidrome got the album (`created`), in both scopes - never Recently Added's star - read as
    /// the Library reads its dates; nil for none.
    public static func addedAt(_ album: IndexAlbum, zone: TimeZone = .current) -> Int64? {
        guard let ms = AlbumTime.ms(album.created, zone: zone), ms > 0 else { return nil }
        return ms
    }

    /// A song's Year: its own, blank for none or 0.
    public static func year(_ song: Song) -> String {
        guard let year = song.year, year > 0 else { return "" }
        return String(year)
    }

    /// Whether `songs` in an MP4 are ALAC by their bitrate when their type names neither - Album info's rule, decided
    /// once for an album as its Properties are; a playlist's song by its own.
    public static func alac(_ songs: [Song]) -> Bool {
        AlbumInfo.mp4Lossless(songs)
    }

    /// A song's Format: Album info's word - the suffix in capitals ("FLAC", "MP3"), an MP4 "ALAC" or "AAC" by its type,
    /// else by `alac`; blank when nothing names one.
    public static func format(_ song: Song, alac: Bool) -> String {
        AlbumInfo.kind(song, mp4Lossless: alac).format
    }

    /// A song's Quality: a lossless file's depth and rate as the play bar says them ("24/96", "16/44.1"; "24-bit" or
    /// "96 kHz" with one), else its bitrate as Album info says it ("320 kbps"); blank with nothing known. `spoken`:
    /// VoiceOver's, "24-bit, 96 kHz" - never "24 slash 96".
    public static func quality(_ song: Song, alac: Bool, spoken: Bool = false) -> String {
        quality(format: format(song, alac: alac), bits: song.bitDepth, hertz: song.samplingRate, kbps: song.bitRate,
                spoken: spoken)
    }

    /// (Albums' Format, Quality and Size) Quality's one rule, a song's and an album's kind's (AlbumFilesWords), by its
    /// format's word, so the two can't drift apart.
    static func quality(format: String, bits: Int?, hertz: Int?, kbps: Int?, spoken: Bool) -> String {
        let lossless = AlbumInfo.lossless.contains(format.lowercased())
        let bits = lossless ? max(bits ?? 0, 0) : 0
        let hertz = lossless ? max(hertz ?? 0, 0) : 0
        let rate = hertz > 0 ? Sources.trimRate(Double(hertz) / 1000) : ""
        if bits > 0 { return rate.isEmpty ? "\(bits)-bit" : spoken ? "\(bits)-bit, \(rate) kHz" : "\(bits)/\(rate)" }
        if !rate.isEmpty { return "\(rate) kHz" }
        guard let kbps, kbps > 0 else { return "" }
        return "\(AlbumInfo.grouped(kbps)) kbps"
    }

    /// A song's Size: "41 MB"; blank for none.
    public static func size(_ song: Song) -> String {
        guard let bytes = song.size, bytes > 0 else { return "" }
        return Bytes.words(bytes)
    }
}

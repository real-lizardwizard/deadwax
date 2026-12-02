import Foundation
import Testing
@testable import DeadwaxCore

/// One typeface, the rest of the fact lists (2 Dec - notes/ios.md "One typeface, the rest (2 Dec)"; mac-redesign.md "a
/// fact row has one typeface" and its "Ruled 2 Dec, from the build of the rest"): a track's every tag, on the Mac's Tags
/// inspector and the phone's track page, is drawn in the words' face - a number, a code or an id as much as a word -
/// but the file's name, a path's last part: TrackInspector.Field's `path`. The views' faces, and Settings' and Delete's,
/// are tests/test_ios_onetype_rest.py's.
@Suite struct OneTypeRestTests {
    /// The registry's labels by their face: the readout face's alone.
    static var kept: [String] { TrackInspector.registry.filter(\.path).map(\.label) }

    @Test func aTracksNumbersAreInTheWordsFace() {
        //? James, 1 Dec: "why is the body text two different fonts?" - the numbers the web draws in its readout face
        let numbers = ["#", "Disc", "Date", "Original date", "BPM", "Length", "Bitrate", "Sample rate", "Bit depth", "Size"]
        for label in numbers {
            //? nil - a label gone from the registry - fails it too
            #expect(TrackInspector.registry.first { $0.label == label }?.path == false, "\(label)")
        }
    }

    @Test func aTracksCodesAndIdsAreInTheWordsFace() {
        //? App Design, 2 Dec: "codes and ids are words" - as Album info has drawn its barcode and ids since Info sorted
        let codes = ["Catalog #", "Barcode", "ISRC", "Recording ID", "Track ID", "Release ID", "Release group ID",
                     "Artist ID"]
        for label in codes {
            #expect(TrackInspector.registry.first { $0.label == label }?.path == false, "\(label)")
        }
    }

    @Test func aFilesNameAloneKeepsTheReadoutFace() {
        //? App Design, 2 Dec: "a file's name is a path's last part" - the one value of a track's tags that keeps it
        #expect(Self.kept == ["File name"])
        // every word the web draws in its own face stays in the words' face
        for label in ["Artist", "Album artist", "Album", "Genre", "Composer", "Label", "Format", "Codec", "Channels",
                      "Picture"] {
            #expect(TrackInspector.registry.first { $0.label == label }?.path == false, "\(label)")
        }
    }

    @Test func theFieldsCarryTheirEntrysFace() {
        //? what a view reads is the registry's, field by field
        let tags = ["musicbrainz_trackid": "e6b5d6a3-1c1f-4e8b-9b8e-6b3f2a1c0d4e", "date": "1980-07-25",
                    "barcode": "5099751257429"]
        let file = AlbumFile(disc: 1, tags: tags,
                             filename: "03 Shoot to Thrill.flac", format: "flac", size: 31_000_000, length: 317,
                             bitrate: 921_000, position: 3)
        let fields = TrackInspector.groups(file).flatMap(\.fields).filter { !$0.value.isEmpty }
        #expect(fields.filter(\.path).map(\.label) == ["File name"])
        #expect(fields.filter { !$0.path }.map(\.label) == ["#", "Disc", "Date", "Barcode", "Length", "Format", "Bitrate",
                                                            "Recording ID", "Size"])
    }
}

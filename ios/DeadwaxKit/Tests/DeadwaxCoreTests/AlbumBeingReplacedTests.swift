import Foundation
import Testing
@testable import DeadwaxCore

/// The 409 the tag editor, Delete and Move albums get while another copy's songs are taking the album's places (F4c, item
/// 6 - src/store_index.py BEING_REPLACED, server 3.0.12): a refusal, in deadwax's own sentence, with nothing written and
/// the same thing offered again. The pages that draw it are tests/test_ios_being_replaced.py's.
@Suite struct AlbumBeingReplacedTests {
    /// The server's sentence (test_ios_being_replaced.py holds it to src/store_index.py's).
    static let sentence = "This album's songs are being replaced just now. Try again in a minute."
    static let refusal = #"{"detail": "This album's songs are being replaced just now. Try again in a minute."}"#

    /// What each write's failure says: the sentence as deadwax wrote it, whoever asks - never "couldn't be changed", never
    /// "it may have finished".
    static func said(_ error: any Error, failed: String) -> [String?] {
        [false, true].map { (admin: Bool) -> String? in EditWords.writeFailure(error, failed: failed, admin: admin) }
    }

    @Test func theTagEditorsApplyIsRefusedInItsSentence() async throws {
        let (deadwax, transport) = client()
        transport.answer("/deadwax/library/tags/apply", 409, Self.refusal)
        let body = TagEditBody(albumPath: "Air/Moon Safari (1998)", edits: [.init(filename: "01.flac", tags: ["title": "x"])])
        do {
            _ = try await deadwax.tagsApply(body, bytes: 0)
            Issue.record("a 409 is thrown")
        } catch {
            #expect(RetagFlow.outcome(of: error) == .refused, "nothing was written, and nothing is read again")
            #expect(Self.said(error, failed: TagEditWords.applyFailed) == [Self.sentence, Self.sentence])
        }
    }

    @Test func aDeleteIsRefusedInItsSentenceAndCanBeTriedAgain() async throws {
        let (deadwax, transport) = client()
        transport.answer("/deadwax/library/delete", 409, Self.refusal)
        var flow = DeleteFlow()
        let ticket = flow.beginRead("Air/Moon Safari (1998)")
        flow.read(ticket, DeletionSummary(audioFiles: 10))
        let started = flow.beginDelete("Air/Moon Safari (1998)")
        #expect(started)
        do {
            _ = try await deadwax.deleteAlbum(path: "Air/Moon Safari (1998)")
            Issue.record("a 409 is thrown")
        } catch {
            #expect(Self.said(error, failed: DeleteWords.failed) == [Self.sentence, Self.sentence])
            flow.deleteEnded(RetagFlow.outcome(of: error),
                             said: EditWords.writeFailure(error, failed: DeleteWords.failed, admin: false))
        }
        #expect(flow.failure == Self.sentence && !flow.deleting && !flow.mayHaveFinished)
        #expect(flow.canDelete("Air/Moon Safari (1998)"))
    }

    @Test func aMoveIsRefusedWholeInItsSentence() async throws {
        let (deadwax, transport) = client()
        transport.answer("/deadwax/library/artist/refile/apply", 409, Self.refusal)
        let ask = ArtistRefileFlow.Ask(names: ["Kanye West"], mbid: ArtistManageFlowTests.ye, current: "Ye")
        let plans = [ArtistManageFlowTests.plan("Kanye West", moves: [ArtistManageFlowTests.graduation])]
        var flow = ArtistRefileFlow(ask, online: true)
        let asked = flow.preview()
        let look = try #require(asked)
        flow.previewed(look.ticket, plans)
        let began = flow.beginMove()
        #expect(began != nil)
        do {
            _ = try await deadwax.refileApply(ArtistRefileBody(artist: "Kanye West", artistMbid: ArtistManageFlowTests.ye),
                                              bytes: 0)
            Issue.record("a 409 is thrown")
        } catch {
            #expect(Self.said(error, failed: ArtistManageWords.moveFailed) == [Self.sentence, Self.sentence])
            let words = EditWords.writeFailure(error, failed: ArtistManageWords.moveFailed, admin: false)
            let again = flow.moveEnded(applied: [], stopped: (outcome: RetagFlow.outcome(of: error), words: words))
            #expect(!again, "refused whole: nothing to look for")
        }
        #expect(flow.outcome?.text == "Nothing was moved." && flow.outcome?.failures == [Self.sentence])
        #expect(flow.wrote == 0 && !flow.mayHaveFinished)
    }
}

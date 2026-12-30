import Foundation
import Testing
@testable import DeadwaxCore

/// The artist tools (Phase 8, slice 5 - phase8-managing.md 2 and 4): what is asked and sent - the web's very asks - what
/// deadwax's answers read as, and each sheet's state: only the newest answer lands, Save and Move are on only with a
/// current look in hand and nothing under way, a refusal wrote nothing and says why, and no answer (or a 5xx) may have
/// written - said as maybe, and looked at again before anything is offered.
@Suite struct ArtistManageFlowTests {
    static let ye = "5b11f4ce-a62d-471e-81fc-a69a8278c7da"

    static let previewJSON = #"""
    {"artist": "Ye", "path": "Ye", "folder_problem": null, "album_count": 2, "track_count": 24,
     "total_size": 1300000000, "first_year": "2021", "last_year": "2025", "albums": [],
     "art": {"thumb": "artist.jpg"}, "mbid": "5b11f4ce-a62d-471e-81fc-a69a8278c7da", "mbid_source": "tags",
     "matches": [], "facts": {"mbid": "5b11f4ce-a62d-471e-81fc-a69a8278c7da", "name": "Ye", "disambiguation": "rapper",
     "type": "Person", "aliases": [], "links": [], "members": [], "genres": []},
     "candidates": [
       {"kind": "thumb", "url": "https://assets.fanart.tv/a.jpg", "preview": "https://assets.fanart.tv/a.jpg", "source": "fanart.tv", "label": "Square image"},
       {"kind": "thumb", "url": "https://commons.wikimedia.org/wiki/Special:FilePath/Ye.jpg?width=1000", "preview": "https://commons.wikimedia.org/wiki/Special:FilePath/Ye.jpg?width=600", "source": "Wikimedia Commons", "label": "Photograph"},
       {"kind": "banner", "url": "https://r2.theaudiodb.com/b.jpg", "preview": "https://r2.theaudiodb.com/b.jpg", "source": "TheAudioDB", "label": "Banner"},
       {"kind": "logo", "url": 7}],
     "best": {"thumb": {"kind": "thumb", "url": "https://assets.fanart.tv/a.jpg", "preview": "https://assets.fanart.tv/a.jpg", "source": "fanart.tv", "label": "Square image"},
              "banner": {"kind": "banner", "url": "https://r2.theaudiodb.com/b.jpg", "preview": "https://r2.theaudiodb.com/b.jpg", "source": "TheAudioDB", "label": "Banner"}},
     "kinds": [{"kind": "thumb", "label": "Square image"}, {"kind": "banner", "label": "Banner"}, {"kind": "fanart", "label": "Background"},
               {"kind": "logo", "label": "Logo"}, {"kind": "landscape", "label": "Wide image"}, {"kind": "clearart", "label": "Clear art"}],
     "plan": {"files": []}, "sources": {"fanarttv": true, "theaudiodb": false}, "has_key": true, "problems": []}
    """#

    static var preview: ArtistImagesPreview {
        try! JSONDecoder().decode(ArtistImagesPreview.self, from: Data(previewJSON.utf8))
    }

    // MARK: what is asked and sent

    @Test func theRoutesAreAskedAsTheWebAsksThem() async throws {
        let (deadwax, transport) = client()
        transport.answer("/deadwax/library/artist", 200,
                         #"{"artist": "Kanye West", "path": "Kanye West", "folder_problem": null, "album_count": 3, "track_count": 40, "total_size": 2000000000, "first_year": "2004", "last_year": "2016", "albums": [], "art": {"thumb": "artist.png", "logo": 3}}"#)
        let summary = try #require(try await deadwax.libraryArtist(name: "Kanye West"))
        #expect(summary == ArtistSummary(artist: "Kanye West", path: "Kanye West", albumCount: 3, trackCount: 40,
                                         totalSize: 2_000_000_000, firstYear: "2004", lastYear: "2016",
                                         art: ["thumb": "artist.png"]))
        let asked = URLComponents(url: try #require(transport.last?.url), resolvingAgainstBaseURL: false)?.queryItems
        #expect(asked?.map(\.name) == ["name"] && asked?.map(\.value) == ["Kanye West"])
        #expect(transport.last?.timeout == 120)
        transport.answer("/deadwax/library/artist", 404, #"{"detail": "no such artist"}"#)
        #expect(try await deadwax.libraryArtist(name: "Nobody") == nil, "a name with no album: none, not a failure")

        transport.answer("/deadwax/library/artist/images/preview", 200, Self.previewJSON)
        let preview = try await deadwax.artistImagesPreview(ArtistImagesBody(artist: "Ye", artistMbid: nil))
        #expect(preview.mbid == Self.ye && preview.facts?.name == "Ye" && preview.facts?.disambiguation == "rapper")
        #expect(preview.candidates.count == 3, "a candidate with no address is left out")
        #expect(preview.best.keys.sorted() == ["banner", "thumb"])
        #expect(preview.kinds.map(\.label) == ["Square image", "Banner", "Background", "Logo", "Wide image", "Clear art"])
        #expect(preview.fanarttv == true && preview.theaudiodb == false && preview.hasKey)
        #expect(preview.art == ["thumb": "artist.jpg"])
        #expect(try sentJSON(transport.last) == ["artist": .string("Ye"), "choices": .object([:]), "replace": .bool(false)],
                "previewArtistImages' body - no id: the files or a search say who")
        #expect(transport.last?.timeout == 660)
        _ = try await deadwax.artistImagesPreview(ArtistImagesBody(artist: "Ye", artistMbid: nil), commons: 9)
        #expect(transport.last?.timeout == ArtistWaits.imagesPreview(commons: 9) && transport.last?.timeout == 720)

        transport.answer("/deadwax/library/artist/images/apply", 200,
                         #"{"artist": "Ye", "path": "Ye", "results": {"mode": "apply", "dry_run": false, "written": ["artist.jpg"], "skipped": [], "problems": []}, "art": {"thumb": "artist.jpg", "banner": "banner.jpg"}}"#)
        let body = ArtistImagesBody(artist: "Ye", artistMbid: Self.ye, choices: ArtistManage.bestUrls(preview.best),
                                    replace: true)
        let applied = try await deadwax.artistImagesApply(body, commons: ArtistWaits.commons(preview.candidates))
        #expect(applied.results.line == "Saved artist.jpg." && applied.art["banner"] == "banner.jpg")
        let sent = try sentJSON(transport.last)
        #expect(Set(sent.keys) == ["artist", "artist_mbid", "choices", "replace"])
        #expect(sent["artist_mbid"] == .string(Self.ye) && sent["replace"] == .bool(true))
        #expect(sent["choices"] == .object(["thumb": .string("https://assets.fanart.tv/a.jpg"),
                                            "banner": .string("https://r2.theaudiodb.com/b.jpg")]))
        #expect(transport.last?.headers["Origin"] == nil && transport.last?.headers["Referer"] == nil)
        #expect(transport.last?.timeout == ArtistWaits.imagesApply(pictures: 2, commons: 1))

        transport.answer("/deadwax/library/artist/picture", 200, "JPEG")
        #expect(try await deadwax.artistPicture(url: "https://assets.fanart.tv/a.jpg") == Data("JPEG".utf8))
        let picture = URLComponents(url: try #require(transport.last?.url), resolvingAgainstBaseURL: false)?.queryItems
        #expect(picture?.map(\.name) == ["url"] && picture?.map(\.value) == ["https://assets.fanart.tv/a.jpg"])
        #expect(transport.last?.timeout == nil, "the transport's own 8 s, over the relay's 7 s deadline")
        #expect(transport.last?.mostBytes == 8 * 1024 * 1024)
        #expect(transport.last?.headers["Accept"] == "image/*")

        transport.answer("/deadwax/library/artist/art", 200, "PNG")
        #expect(try await deadwax.artistArt(folder: "Ye", kind: "thumb") == Data("PNG".utf8))
        let art = URLComponents(url: try #require(transport.last?.url), resolvingAgainstBaseURL: false)?.queryItems
        #expect(art?.map(\.name) == ["artist", "kind"] && art?.map(\.value) == ["Ye", "thumb"])
        transport.answer("/deadwax/library/artist/art", 404, #"{"detail": "no such image"}"#)
        #expect(try await deadwax.artistArt(folder: "Ye", kind: "logo") == nil)

        transport.answer("/deadwax/library/artist/search", 200,
                         #"{"query": "Nirvana", "matches": [{"mbid": "5b11f4ce-a62d-471e-81fc-a69a8278c7db", "name": "Nirvana", "disambiguation": "90s US grunge band", "country": "US", "type": "Group", "score": 100, "matched_as": "Nirvana"}, {"name": "no id"}]}"#)
        let found = try await deadwax.artistSearch("Nirvana")
        #expect(found.matches.map(\.name) == ["Nirvana"], "a match with no id is left out")
        #expect(found.matches.first?.line == "90s US grunge band \u{b7} Group \u{b7} US")
        #expect(try sentJSON(transport.last) == ["query": .string("Nirvana")])
        #expect(transport.last?.timeout == 120)

        transport.answer("/deadwax/library/artist/refile/preview", 200,
                         #"{"current_name": "Ye", "to_folder": "Ye", "artist_mbid": "5b11f4ce-a62d-471e-81fc-a69a8278c7da", "moves": [{"album": "Graduation", "path": "Kanye West/Graduation", "target_path": "Ye/Graduation", "files": 13, "retag": [{"filename": "01.flac", "changes": {"albumartist": {"from": "Kanye West", "to": "Ye"}}}]}], "refused": [], "problems": [], "empty": false}"#)
        let plan = try await deadwax.refilePreview(ArtistRefileBody(artist: "Kanye West", artistMbid: Self.ye))
        #expect(plan.moves.map(ArtistManage.moveLine) == ["13 tracks, 1 retagged"] && !plan.empty)
        #expect(try sentJSON(transport.last) == ["artist": .string("Kanye West"), "artist_mbid": .string(Self.ye)])
        #expect(transport.last?.timeout == 480)

        transport.answer("/deadwax/library/artist/refile/apply", 200,
                         #"{"plan": {"current_name": "Ye", "to_folder": "Ye", "moves": [], "refused": [], "problems": [], "empty": true}, "results": {"moved": [{"from": "Kanye West/Graduation", "to": "Ye/Graduation"}], "failed": [], "pictures_moved": ["artist.jpg"], "removed_folders": ["Kanye West"]}}"#)
        let moved = try await deadwax.refileApply(ArtistRefileBody(artist: "Kanye West", artistMbid: Self.ye),
                                                  bytes: 6_000_000_000)
        #expect(moved.results.moved == [.init(from: "Kanye West/Graduation", to: "Ye/Graduation")])
        #expect(try sentJSON(transport.last) == ["artist": .string("Kanye West"), "artist_mbid": .string(Self.ye)],
                "the apply sends the body its preview did")
        #expect(transport.last?.timeout == ArtistWaits.refileApply(bytes: 6_000_000_000))
    }

    @Test func aRefusalIsSaidInDeadwaxsWords() async throws {
        let (deadwax, transport) = client()
        transport.answer("/deadwax/library/artist/images/apply", 400,
                         #"{"detail": "the thumb chosen is not one of this artist's own pictures"}"#)
        do {
            _ = try await deadwax.artistImagesApply(ArtistImagesBody(artist: "Ye", artistMbid: Self.ye,
                                                                     choices: ["thumb": "x"]), commons: 0)
            Issue.record("a 400 is thrown")
        } catch {
            #expect(RetagFlow.outcome(of: error) == .refused)
            #expect(EditWords.writeFailure(error, failed: ArtistManageWords.saveFailed, admin: false)
                    == "The thumb chosen is not one of this artist's own pictures.")
        }
        transport.answer("/deadwax/library/artist/refile/apply", 500, #"{"detail": "Internal Server Error"}"#)
        do {
            _ = try await deadwax.refileApply(ArtistRefileBody(artist: "Kanye West", artistMbid: Self.ye), bytes: 0)
            Issue.record("a 500 is thrown")
        } catch {
            #expect(RetagFlow.outcome(of: error) == .unanswered, "a 5xx may have moved albums")
        }
        transport.answer("/deadwax/library/artist/picture", 502, #"{"detail": "That picture's site won't let deadwax pass it on."}"#)
        do {
            _ = try await deadwax.artistPicture(url: "https://assets.fanart.tv/a.jpg")
            Issue.record("a 502 is thrown")
        } catch {
            #expect(EditWords.said(error, failed: "", admin: false) == "That picture's site won't let deadwax pass it on.")
        }
    }

    @Test func theWaitsAreTheServersWorstCaseAndMore() {
        // a picture fetched for writing is three requests of 40 s through Commons' redirects; the sources 25 s each
        let one = ArtistWaits.scan + ArtistWaits.musicBrainz + 25 * 3 + 120 + ArtistWaits.margin
        #expect(ArtistWaits.imagesApply(pictures: 1, commons: 0) == max(600, (one / 60).rounded(.up) * 60))
        let six = ArtistWaits.scan + ArtistWaits.musicBrainz + 25 * 5 + 6 * 120 + ArtistWaits.margin
        #expect(ArtistWaits.imagesApply(pictures: 6, commons: 2) == (six / 60).rounded(.up) * 60)
        #expect(ArtistWaits.imagesApply(pictures: 6, commons: 2) > ArtistWaits.imagesApply(pictures: 1, commons: 0))
        #expect(ArtistWaits.imagesApply(pictures: 0, commons: -3) >= 600)
        #expect(ArtistWaits.refileApply(bytes: 0) == 600)
        #expect(ArtistWaits.refileApply(bytes: .nan) == 600 && ArtistWaits.refileApply(bytes: -1) == 600)
        // a minute more for each 1.2 GB of the name's albums
        #expect(ArtistWaits.refileApply(bytes: 1_200_000_000) == 660)
        #expect(ArtistWaits.refileApply(bytes: 12_000_000_000) == 1200)
        // one MusicBrainz request at its worst: ten attempts, each the rate limiter's 5 s window and then its longest
        // pause - a 429's 6 s, or a failed connection's 2 s and half a second an attempt (6.5 and 7 at the last two)
        let pauses = (1...10).map { max(6, 3, 2 + 0.5 * Double($0)) }.reduce(0, +)
        #expect(pauses == 61.5 && ArtistWaits.musicBrainzPauses == pauses)
        #expect(ArtistWaits.musicBrainz == 10 * 5 + 61.5)
        // a look: the scan, a search and a lookup, three sources and a width for each Commons picture (five at least)
        let look = ArtistWaits.scan + 2 * ArtistWaits.musicBrainz + 25 * (3 + 5) + ArtistWaits.margin
        #expect(ArtistWaits.imagesPreview(commons: nil) == (look / 60).rounded(.up) * 60)
        #expect(ArtistWaits.imagesPreview(commons: nil) == 660 && ArtistWaits.imagesPreview(commons: 0) == 660)
        #expect(ArtistWaits.imagesPreview(commons: 9) == 720)
        #expect(Routes.timeouts[Routes.artistImagesPreview]! >= look)
        #expect(Routes.timeouts[Routes.artistSearch]! >= ArtistWaits.musicBrainz)
        #expect(Routes.timeouts[Routes.artistFacts]! >= ArtistWaits.musicBrainz)
        #expect(ArtistWaits.commons([
            ArtistImageCandidate(kind: "thumb", url: "https://commons.wikimedia.org/wiki/Special:FilePath/A.jpg?width=1000"),
            ArtistImageCandidate(kind: "fanart", url: "https://commons.wikimedia.org/wiki/Special:FilePath/A.jpg?width=1000"),
            ArtistImageCandidate(kind: "logo", url: "https://commons.wikimedia.org/wiki/Special:FilePath/L.svg?width=2000"),
            ArtistImageCandidate(kind: "thumb", url: "https://assets.fanart.tv/a.jpg"),
        ]) == 2)
    }

    // MARK: Artist images

    @Test func aLookChoosesTheBestAndOnlyTheNewestLands() throws {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        #expect(!flow.canSave && !flow.holdsWork)
        let first = try given(flow.look(mbid: Self.ye, name: "Ye"))
        #expect(flow.loading == "Ye")
        let second = try given(flow.look(mbid: "other", name: "Another Ye"))
        flow.looked(first, Self.preview)
        #expect(flow.preview == nil && flow.loading == "Another Ye", "an older look lands nowhere")
        flow.looked(second, Self.preview)
        #expect(flow.loading == nil && flow.preview == Self.preview)
        #expect(flow.chosen == ["thumb": "https://assets.fanart.tv/a.jpg", "banner": "https://r2.theaudiodb.com/b.jpg"])
        #expect(flow.canSave && !flow.holdsWork && !flow.searchOpen)
        #expect(flow.lastAsked == .init(mbid: "other", name: "Another Ye"), "Look again asks for the artist last asked about")

        // a pick of another of the slot's pictures, and taking one back: unsaved
        flow.toggle(kind: "thumb", url: "https://commons.wikimedia.org/wiki/Special:FilePath/Ye.jpg?width=1000")
        flow.toggle(kind: "banner", url: "https://r2.theaudiodb.com/b.jpg")
        #expect(flow.chosen == ["thumb": "https://commons.wikimedia.org/wiki/Special:FilePath/Ye.jpg?width=1000"])
        #expect(flow.holdsWork && flow.canSave)
        #expect(flow.isChosen(kind: "thumb", url: "https://commons.wikimedia.org/wiki/Special:FilePath/Ye.jpg?width=1000"))
        flow.toggle(kind: "thumb", url: "https://commons.wikimedia.org/wiki/Special:FilePath/Ye.jpg?width=1000")
        #expect(!flow.canSave, "nothing chosen: nothing to save")

        // a look that fails takes the pictures off the screen: Save off until one lands
        let third = try given(flow.look(mbid: Self.ye, name: "Ye"))
        #expect(!flow.canSave, "never while another look is coming")
        flow.lookFailed(third, words: ArtistManageWords.lookFailed)
        #expect(flow.problem == ArtistManageWords.lookFailed && flow.loading == nil && !flow.canSave)
        let fourth = try given(flow.look(mbid: Self.ye, name: "Ye"))
        #expect(flow.problem == nil)
        flow.looked(fourth, Self.preview)
        #expect(flow.chosen.isEmpty && !flow.canSave, "the same artist again: what the person chose (nothing) kept")
        flow.toggle(kind: "thumb", url: "https://assets.fanart.tv/a.jpg")
        #expect(flow.canSave)
    }

    // MARK: after review (16 Nov) - each guard held by a test of its own

    /// Save is off while another look is coming - with everything else that would let it on.
    @Test func saveWaitsForALookUnderWay() throws {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview)
        #expect(flow.canSave && !flow.chosen.isEmpty)
        _ = try given(flow.look(mbid: "5b11f4ce-a62d-471e-81fc-a69a8278c7db", name: "Another Ye"))
        #expect(flow.loading == "Another Ye" && flow.problem == nil && flow.preview?.mbid != nil && !flow.chosen.isEmpty)
        #expect(!flow.canSave, "what Save would write is the last artist's while another's are coming")
    }

    /// Save is off once a look failed - the pictures it would write are off the screen.
    @Test func saveWaitsAfterALookFailed() throws {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview)
        flow.lookFailed(try given(flow.look(mbid: Self.ye, name: "Ye")), words: ArtistManageWords.lookFailed)
        #expect(flow.loading == nil && flow.preview?.mbid != nil && !flow.chosen.isEmpty && flow.problem != nil)
        #expect(!flow.canSave, "nothing is saved that isn't on the screen")
    }

    /// Save sends the id the look answered with - never the one it was asked for.
    @Test func saveSendsTheIdTheLookAnswered() throws {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: nil, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: nil, name: "Ye")), Self.preview)
        #expect(flow.lastAsked.mbid == nil && flow.preview?.mbid == Self.ye, "the files said who")
        let body = try given(flow.beginSave()).body
        #expect(body.artistMbid == Self.ye)
    }

    /// Move is off once a Move is over - with the same names, previews and page as it began.
    @Test func moveIsOffOnceItIsOver() throws {
        let ask = ArtistRefileFlow.Ask(names: ["Kanye West"], mbid: Self.ye, current: "Ye")
        let plans = [Self.plan("Kanye West", moves: [Self.graduation])]
        var flow = ArtistRefileFlow(ask, online: true)
        flow.previewed(try given(flow.preview()).ticket, plans)
        _ = try given(flow.beginMove())
        let over = flow.moveEnded(applied: [], stopped: (.refused, "MusicBrainz could not be reached just now."))
        #expect(!over && flow.outcome != nil)
        #expect(flow.madeFor == flow.ask && ArtistManage.canMove(flow.view) && flow.online && !flow.loading)
        #expect(!flow.canMove, "Done is all that is left - never a second Move on the same look")
    }

    /// A look of the same artist again (a gap, Look again, after a save that may have written) keeps the person's
    /// choices still offered, what they started from and what the last save said; a choice no longer offered is
    /// dropped and said. Another artist starts from the best of each kind.
    @Test func aLookOfTheSameArtistKeepsTheChoicesStillOffered() throws {
        let photo = "https://commons.wikimedia.org/wiki/Special:FilePath/Ye.jpg?width=1000"
        let square = "https://assets.fanart.tv/a.jpg"
        let banner = "https://r2.theaudiodb.com/b.jpg"
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview)
        flow.toggle(kind: "thumb", url: photo)
        flow.toggle(kind: "fanart", url: banner)
        let saving = try given(flow.beginSave())
        flow.saveAnswered(saving.ticket, ArtistImagesApplied(artist: "Ye", path: "Ye",
                                                             results: ArtistImagesResults(written: ["artist.jpg"]),
                                                             art: ["thumb": "artist.jpg"]))
        flow.toggle(kind: "thumb", url: square)
        #expect(flow.holdsWork && flow.saved == "Saved artist.jpg.")

        // a gap: back, the folder looked at again - nothing undone
        flow.wentAway()
        let asked = try given(flow.cameBack().look)
        flow.looked(try given(flow.look(mbid: asked.mbid, name: asked.name)), Self.preview)
        #expect(flow.chosen == ["thumb": square, "banner": banner, "fanart": banner])
        #expect(flow.holdsWork, "an edit not saved is still one: Close still asks")
        #expect(flow.saved == "Saved artist.jpg." && flow.notOffered == nil && flow.canSave)

        // TheAudioDB gone from the sources: its banner, chosen for two slots, is offered no more
        let fewer = ArtistImagesPreview(artist: "Ye", path: "Ye", art: ["thumb": "artist.jpg"], mbid: Self.ye,
                                        facts: Self.preview.facts,
                                        candidates: Self.preview.candidates.filter { $0.url != banner },
                                        best: ["thumb": Self.preview.candidates[0]], kinds: Self.preview.kinds)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), fewer)
        #expect(flow.chosen == ["thumb": square], "only what is still offered is kept")
        #expect(flow.notOffered == "The pictures you chose for the banner and the background aren't offered any more, "
                + "so they won't be saved - choose others.")
        #expect(flow.saved == "Saved artist.jpg." && flow.canSave)
        let saved = try given(flow.beginSave())
        #expect(saved.body.choices == ["thumb": square], "what is drawn is what is sent")
        flow.saveAnswered(saved.ticket, ArtistImagesApplied(artist: "Ye", path: "Ye",
                                                            results: ArtistImagesResults(written: ["artist.jpg"]),
                                                            art: ["thumb": "artist.jpg"]))
        #expect(flow.notOffered == nil && !flow.holdsWork)

        // another artist: the best of each kind, as the web
        let other = ArtistImagesPreview(artist: "Ye", path: "Ye", mbid: "5b11f4ce-a62d-471e-81fc-a69a8278c7db",
                                        candidates: Self.preview.candidates, best: Self.preview.best,
                                        kinds: Self.preview.kinds)
        flow.toggle(kind: "banner", url: banner)
        flow.looked(try given(flow.look(mbid: other.mbid, name: "Another Ye")), other)
        #expect(flow.chosen == ["thumb": square, "banner": banner] && flow.saved == nil && !flow.holdsWork)
    }

    /// A gap while Save runs: no look is sent until it answers - one could land after it with the folder as it was -
    /// and the look it owes is asked then, keeping what Save said.
    @Test func aGapWhileSavingLooksOnceTheSaveIsOver() throws {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview)
        let saving = try given(flow.beginSave())
        flow.wentAway()
        let back = flow.cameBack()
        #expect(back.look == nil && flow.needsRead, "owed, not sent")
        let during = flow.look(mbid: Self.ye, name: "Ye")
        #expect(during == nil && flow.loading == nil)
        let owed = flow.saveAnswered(saving.ticket, ArtistImagesApplied(
            artist: "Ye", path: "Ye", results: ArtistImagesResults(written: ["artist.jpg", "banner.jpg"]),
            art: ["thumb": "artist.jpg", "banner": "banner.jpg"]))
        #expect(owed && flow.saved == "Saved artist.jpg, banner.jpg." && !flow.canSave)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview.with(art: ["thumb": "artist.jpg",
                                                                                           "banner": "banner.jpg"]))
        #expect(flow.saved == "Saved artist.jpg, banner.jpg." && flow.canSave && !flow.needsRead)

        // with no gap, nothing is owed
        let again = try given(flow.beginSave())
        let none = flow.saveAnswered(again.ticket, ArtistImagesApplied(artist: "Ye", path: "Ye",
                                                                       results: ArtistImagesResults(), art: [:]))
        #expect(!none)

        // a refusal during a gap owes the look too; a look that fails after a save that may have written keeps it said
        let refused = try given(flow.beginSave())
        flow.wentAway()
        _ = flow.cameBack()
        let lookAfter = flow.saveFailed(refused.ticket, outcome: .refused, words: "No.")
        #expect(lookAfter)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview)
        let lost = try given(flow.beginSave())
        let maybe = flow.saveFailed(lost.ticket, outcome: .unanswered, words: nil)
        #expect(maybe && flow.mayHaveFinished)
        flow.lookFailed(try given(flow.look(mbid: Self.ye, name: "Ye")), words: ArtistManageWords.lookFailed)
        #expect(flow.mayHaveFinished && flow.needsRead && !flow.canSave, "still said, and still not offered")
    }

    @Test func noIdOpensTheSearchWithItsMatchesAndSaveWaits() throws {
        var flow = ArtistImagesFlow(folder: "Nirvana", mbid: nil, name: "Nirvana", online: true)
        let ticket = try given(flow.look(mbid: nil, name: "Nirvana"))
        let unsettled = ArtistImagesPreview(artist: "Nirvana", path: "Nirvana",
                                            matches: [MBArtistMatch(mbid: Self.ye, name: "Nirvana", disambiguation: "US")],
                                            problems: ["more than one artist in MusicBrainz goes by this name"])
        flow.looked(ticket, unsettled)
        #expect(flow.searchOpen && flow.matches.count == 1 && !flow.canSave)

        // a search typed over another: only the newest lands, and none found is said
        let one = try given(flow.beginSearch("Nirvana"))
        let two = try given(flow.beginSearch("  Nirvana UK "))
        let blank = flow.beginSearch("   ")
        #expect(blank == nil, "nothing typed: nothing asked")
        flow.searched(one, query: "Nirvana", [MBArtistMatch(mbid: "x", name: "x")])
        #expect(flow.searching && flow.matches.count == 1)
        flow.searched(two, query: "  Nirvana UK ", [])
        #expect(!flow.searching && flow.matches.isEmpty && flow.searchNote == "Nothing in MusicBrainz goes by \"Nirvana UK\".")
        let three = try given(flow.beginSearch("Nirvana"))
        flow.searchFailed(three, query: "Nirvana", words: ArtistManageWords.searchFailed)
        #expect(flow.searchNote == ArtistManageWords.searchFailed && flow.searchFailedFor == "Nirvana")
    }

    @Test func noOneFolderSaysWhyAndAsksNothing() {
        var flow = ArtistImagesFlow(folder: nil, mbid: Self.ye, name: "Ye", online: true)
        let none = flow.look(mbid: Self.ye, name: "Ye")
        #expect(none == nil)
        #expect(flow.problem == ArtistManageWords.noFolder && !flow.canSave)
        let back = flow.cameBack()
        #expect(back.look == nil)
    }

    @Test func aSaveSaysWhatItWroteAndTheFolderAsItIsNow() throws {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview)
        flow.replace = true
        #expect(flow.holdsWork, "Replace turned on is an unsaved change")
        let (ticket, body) = try given(flow.beginSave())
        #expect(body == ArtistImagesBody(artist: "Ye", artistMbid: Self.ye, choices: flow.chosen, replace: true))
        let twice = flow.beginSave()
        #expect(flow.saving && !flow.canSave && !flow.holdsWork && twice == nil, "one write at a time")
        flow.toggle(kind: "thumb", url: "elsewhere")
        #expect(flow.chosen == body.choices, "the choices don't move while it saves")
        flow.saveAnswered(ticket, ArtistImagesApplied(artist: "Ye", path: "Ye",
                                                      results: ArtistImagesResults(written: ["artist.jpg", "banner.jpg"]),
                                                      art: ["thumb": "artist.jpg", "banner": "banner.jpg"]))
        #expect(!flow.saving && flow.saved == "Saved artist.jpg, banner.jpg." && flow.wrote == 1)
        #expect(flow.preview?.art == ["thumb": "artist.jpg", "banner": "banner.jpg"])
        #expect(!flow.holdsWork && flow.canSave, "saved: nothing left unsaved")
    }

    @Test func aRefusalWroteNothingAndNoAnswerMayHave() throws {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview)
        let refused = try given(flow.beginSave()).ticket
        let refusedAgain = flow.saveFailed(refused, outcome: .refused,
                                           words: "Which artist this is in MusicBrainz isn't settled.")
        #expect(!refusedAgain)
        #expect(flow.saved == "Which artist this is in MusicBrainz isn't settled." && flow.canSave && flow.wrote == 0)

        let lost = try given(flow.beginSave()).ticket
        let lostAgain = flow.saveFailed(lost, outcome: .unanswered, words: nil)
        #expect(lostAgain, "looked at again")
        #expect(flow.mayHaveFinished && flow.needsRead && !flow.canSave && flow.wrote == 1)
        let again = try given(flow.look(mbid: flow.lastAsked.mbid, name: flow.lastAsked.name))
        #expect(!flow.canSave, "never offered on the old look")
        flow.looked(again, Self.preview.with(art: ["thumb": "artist.jpg", "banner": "banner.jpg"]))
        #expect(!flow.mayHaveFinished && !flow.needsRead && flow.canSave)
        #expect(flow.preview?.art["banner"] == "banner.jpg")
    }

    // MARK: a save nobody answered (Q21)

    /// A flow over a folder holding `art`, its choices (a square image and a banner) sent and never answered.
    func lost(_ art: [String: String] = [:], replace: Bool = false) throws -> ArtistImagesFlow {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview.with(art: art))
        flow.replace = replace
        let saving = try given(flow.beginSave())
        let again = flow.saveFailed(saving.ticket, outcome: .unanswered, words: nil)
        #expect(again && flow.mayHaveFinished && flow.saved == nil && Set(saving.body.choices.keys) == ["thumb", "banner"])
        return flow
    }

    /// The folder looked at again.
    func look(_ flow: inout ArtistImagesFlow, _ art: [String: String]) throws {
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview.with(art: art))
    }

    /// MusicBrainz away: deadwax's 200 with no picture offered and why - and the folder's own, read all the same.
    func away(_ art: [String: String] = [:], mbid: String? = ye) -> ArtistImagesPreview {
        ArtistImagesPreview(artist: "Ye", path: "Ye", art: art, mbid: mbid, kinds: Self.preview.kinds,
                            problems: ["MusicBrainz could not be reached just now"])
    }

    static let both = ["thumb": "artist.jpg", "banner": "banner.png"]

    @Test func aSaveNobodyAnsweredIsTakenAsAnsweredOnceTheFolderHasIt() throws {
        // each slot was empty, and is filled: Replace or not
        for replace in [false, true] {
            var flow = try lost(replace: replace)
            try look(&flow, Self.both)
            #expect(flow.saved == "Saved artist.jpg, banner.png." && !flow.mayHaveFinished && flow.canSave)
            #expect(!flow.holdsWork && flow.wrote == 2, "Close doesn't ask, and the pictures are drawn again")
            // it is over: a look without them says nothing more
            try look(&flow, [:])
            #expect(flow.saved == "Saved artist.jpg, banner.png.")
        }
        // one was there already, and Replace off leaves it: only the other was to be written
        var some = try lost(["thumb": "artist.jpg"])
        try look(&some, Self.both)
        #expect(some.saved == "Saved banner.png." && !some.holdsWork)
        // both were
        var none = try lost(Self.both)
        try look(&none, Self.both)
        #expect(none.saved == "Nothing needed writing." && !none.holdsWork)
        // chosen since: still unsaved, whatever was saved
        var since = try lost()
        since.toggle(kind: "logo", url: "https://assets.fanart.tv/a.jpg")
        try look(&since, Self.both)
        #expect(since.saved == "Saved artist.jpg, banner.png." && since.holdsWork)
    }

    @Test func aSaveNotInTheFolderYetSaysSoAndIsLookedForAgain() throws {
        var flow = try lost()
        flow.toggle(kind: "logo", url: "https://assets.fanart.tv/a.jpg")
        try look(&flow, [:])
        #expect(flow.saved == "deadwax hadn't saved the square image and the banner when asked. It may still be saving them, or "
                + "couldn't fetch them - saving again is safe.")
        #expect(!flow.mayHaveFinished && flow.canSave && flow.holdsWork && flow.wrote == 1)
        try look(&flow, ["thumb": "artist.jpg"])
        #expect(flow.saved == "deadwax hadn't saved the banner when asked. It may still be saving it, or couldn't fetch it - "
                + "saving again is safe.")
        try look(&flow, Self.both)
        #expect(flow.saved == "Saved artist.jpg, banner.png.")
        // saved again instead: the new save's answer is what is said, and the lost one is let go
        for answered in [true, false] {
            var again = try lost()
            try look(&again, [:])
            let saving = try given(again.beginSave())
            if answered {
                again.saveAnswered(saving.ticket, ArtistImagesApplied(artist: "Ye", path: "Ye",
                                                                      results: ArtistImagesResults(written: ["artist.jpg"]),
                                                                      art: ["thumb": "artist.jpg"]))
            } else {
                _ = again.saveFailed(saving.ticket, outcome: .refused, words: "No.")
            }
            let said = again.saved
            try look(&again, ["thumb": "artist.jpg"])
            #expect(again.saved == said && said == (answered ? "Saved artist.jpg." : "No."))
        }
    }

    /// A look has the pictures' names alone: one put over another of the same name can't be told.
    @Test func aPictureReplacedUnderItsOwnNameIsNotKnown() throws {
        var flow = try lost(Self.both, replace: true)
        try look(&flow, Self.both)
        #expect(flow.saved == "No answer came back, so whether the square image and the banner were replaced isn't known - saving "
                + "again is safe.")
        #expect(flow.holdsWork, "Close still asks")
        try look(&flow, ["thumb": "artist.jpg", "banner": "banner.jpg"])
        #expect(flow.saved == "No answer came back, so whether the square image was replaced isn't known - saving again is safe.")
        // the other kind of file, so another picture
        try look(&flow, ["thumb": "artist.png", "banner": "banner.jpg"])
        #expect(flow.saved == "Saved artist.png, banner.jpg." && !flow.holdsWork)
        // a slot still empty is the surer thing to say
        var half = try lost(["thumb": "artist.jpg"], replace: true)
        try look(&half, ["thumb": "artist.jpg"])
        #expect(half.saved?.hasPrefix("deadwax hadn't saved the banner when asked.") == true)
    }

    /// Another folder's pictures say nothing of the save, and another artist picked starts again.
    @Test func onlyTheSameFolderSettlesASave() throws {
        var moved = try lost()
        moved.looked(try given(moved.look(mbid: Self.ye, name: "Ye")),
                     ArtistImagesPreview(artist: "Ye", path: "Elsewhere", art: Self.both, mbid: Self.ye,
                                         candidates: Self.preview.candidates, kinds: Self.preview.kinds))
        #expect(moved.saved == nil)
        // nor does the next look there: it is let go of
        moved.looked(try given(moved.look(mbid: Self.ye, name: "Ye")),
                     ArtistImagesPreview(artist: "Ye", path: "Elsewhere", mbid: Self.ye,
                                         candidates: Self.preview.candidates, kinds: Self.preview.kinds))
        #expect(moved.saved == nil && moved.canSave)
        var flow = try lost()
        let other = "5b11f4ce-a62d-471e-81fc-a69a8278c7db"
        flow.looked(try given(flow.look(mbid: other, name: "Another Ye")),
                    ArtistImagesPreview(artist: "Ye", path: "Ye", mbid: other, candidates: Self.preview.candidates,
                                        best: Self.preview.best, kinds: Self.preview.kinds))
        #expect(flow.saved == nil && !flow.holdsWork)
        flow.looked(try given(flow.look(mbid: other, name: "Another Ye")),
                    ArtistImagesPreview(artist: "Ye", path: "Ye", mbid: other, candidates: Self.preview.candidates,
                                        best: Self.preview.best, kinds: Self.preview.kinds))
        #expect(flow.saved == nil, "the first artist's save isn't asked after under the second")
    }

    /// deadwax couldn't look: no choice is dropped, nothing is said to be offered no more, and Save waits - with a save
    /// to settle or none, and whether or not deadwax still knew who they are.
    @Test func aLookWithMusicBrainzAwayDropsNoChoice() throws {
        for mbid in [Self.ye, nil] {
            for save in [true, false] {
                var flow = try lost()
                if !save { try look(&flow, Self.both) }
                flow.toggle(kind: "logo", url: "https://assets.fanart.tv/a.jpg")
                let chosen = flow.chosen
                flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), away(Self.both, mbid: mbid))
                #expect(flow.chosen == chosen && flow.notOffered == nil && flow.holdsWork)
                #expect(flow.problem == "MusicBrainz could not be reached just now" && !flow.canSave && flow.loading == nil)
                #expect(flow.saved == "Saved artist.jpg, banner.png." && flow.preview?.art == Self.both, "the folder was read")
                #expect(!flow.mayHaveFinished && !flow.searchOpen && flow.needsRead == save, "asked again by itself when it was owed")
                try look(&flow, Self.both)
                #expect(flow.chosen == chosen && flow.canSave && flow.problem == nil && flow.preview?.candidates.isEmpty == false)
            }
        }
        // the first look too, as often as it is asked - and once it can look, the best of each are chosen
        var first = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        for _ in 0..<2 {
            first.looked(try given(first.look(mbid: Self.ye, name: "Ye")), away())
            #expect(first.problem == "MusicBrainz could not be reached just now" && first.preview == nil)
            #expect(!first.canSave && !first.holdsWork && !first.searchOpen && first.loading == nil)
        }
        try look(&first, [:])
        #expect(first.problem == nil && first.chosen.count == 2 && first.canSave && !first.holdsWork)
        // and another artist picked: whose pictures were drawn, and what was chosen of them, wait for theirs
        let other = "5b11f4ce-a62d-471e-81fc-a69a8278c7db"
        var flow = try lost()
        let chosen = flow.chosen
        flow.looked(try given(flow.look(mbid: other, name: "Another Ye")), away(mbid: other))
        #expect(flow.problem != nil && !flow.canSave && flow.chosen == chosen && flow.lastAsked.mbid == other)
        // MusicBrainz answered and nobody has a picture of them: a look like any other, first, again or another's
        let none = ArtistImagesPreview(artist: "Ye", path: "Ye", mbid: other, facts: Self.preview.facts,
                                       kinds: Self.preview.kinds, problems: ["no pictures of this artist in any of the sources"])
        var bare = ArtistImagesFlow(folder: "Ye", mbid: other, name: "Ye", online: true)
        for _ in 0..<2 {
            bare.looked(try given(bare.look(mbid: other, name: "Ye")), none)
            #expect(bare.problem == nil && bare.preview == none && !bare.canSave)
        }
        flow.looked(try given(flow.look(mbid: other, name: "Another Ye")), none)
        #expect(flow.problem == nil && flow.chosen.isEmpty && flow.preview == none)
        // pictures found for them after all: the best of each chosen
        bare.looked(try given(bare.look(mbid: other, name: "Ye")),
                    ArtistImagesPreview(artist: "Ye", path: "Ye", mbid: other, facts: Self.preview.facts,
                                        candidates: Self.preview.candidates, best: Self.preview.best, kinds: Self.preview.kinds))
        #expect(bare.chosen.count == 2 && bare.canSave && !bare.holdsWork)
        // a look that found pictures lands whatever it says beside them, and so does one with none and no reason given
        flow = try lost()
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")),
                    ArtistImagesPreview(artist: "Ye", path: "Ye", mbid: Self.ye, candidates: Self.preview.candidates,
                                        best: Self.preview.best, kinds: Self.preview.kinds, problems: ["a note"]))
        #expect(flow.problem == nil && flow.canSave && flow.chosen.count == 2)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")),
                    ArtistImagesPreview(artist: "Ye", path: "Ye", mbid: Self.ye, kinds: Self.preview.kinds))
        #expect(flow.problem == nil && flow.chosen.isEmpty && flow.notOffered != nil)
        // found by their name, so with the search's matches beside the id: a look that failed all the same
        flow = try lost()
        let named = ArtistImagesPreview(artist: "Ye", path: "Ye", mbid: Self.ye, mbidSource: "search",
                                        matches: [MBArtistMatch(mbid: Self.ye, name: "Ye")], kinds: Self.preview.kinds,
                                        problems: ["MusicBrainz could not be reached just now"])
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), named)
        #expect(flow.problem != nil && flow.chosen.count == 2 && flow.notOffered == nil)
        // nor who they are, settled no more: the search and its matches, as ever
        flow = try lost()
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")),
                    ArtistImagesPreview(artist: "Ye", path: "Ye", matches: [MBArtistMatch(mbid: Self.ye, name: "Ye")],
                                        kinds: Self.preview.kinds,
                                        problems: ["more than one artist in MusicBrainz goes by this name"]))
        #expect(flow.problem == nil && flow.searchOpen && flow.matches.count == 1)
    }

    /// (Q24) Files that don't say who they are, looked up by name with MusicBrainz away: a look that failed, not nobody
    /// by that name - once deadwax says which it was (3.0.24).
    @Test func aNameMusicBrainzDidntAnswerForIsALookThatFailed() throws {
        let said = "MusicBrainz could not be reached just now"
        func found(_ away: Bool?, mbid: String? = nil, facts: MBArtistFacts? = nil,
                   problem: String = said) -> ArtistImagesPreview {
            ArtistImagesPreview(artist: "Ye", path: "Ye", art: Self.both, mbid: mbid, facts: facts, kinds: Self.preview.kinds,
                                problems: [problem], musicbrainzAway: away)
        }
        var flow = ArtistImagesFlow(folder: "Ye", mbid: nil, name: "Ye", online: true)
        for _ in 0..<2 {
            flow.looked(try given(flow.look(mbid: nil, name: "Ye")), found(true))
            #expect(flow.problem == said && flow.preview == nil && flow.loading == nil)
            #expect(!flow.searchOpen && !flow.canSave && !flow.holdsWork, "nobody to pick from, and nothing to save")
        }
        // back: who they are found by the name, and the best of each chosen
        try look(&flow, [:])
        #expect(flow.problem == nil && flow.chosen.count == 2 && flow.canSave)
        // looked at again with it away: every choice kept
        flow.toggle(kind: "logo", url: "https://assets.fanart.tv/a.jpg")
        let chosen = flow.chosen
        flow.looked(try given(flow.look(mbid: nil, name: "Ye")), found(true))
        #expect(flow.problem == said && flow.chosen == chosen && flow.notOffered == nil && !flow.searchOpen && !flow.canSave)
        #expect(flow.preview?.art == Self.both && flow.preview?.candidates.isEmpty == false, "the folder was read")
        // it answered, and nobody goes by that name - or a deadwax that can't tell: the search, as before
        for away in [false, nil] {
            var nobody = ArtistImagesFlow(folder: "Ye", mbid: nil, name: "Ye", online: true)
            nobody.looked(try given(nobody.look(mbid: nil, name: "Ye")), found(away, problem: "nobody by that name"))
            #expect(nobody.problem == nil && nobody.searchOpen && nobody.preview != nil, "\(String(describing: away))")
        }
        // what deadwax says goes before what is read from an id with no facts, either way
        for away in [true, false] {
            var known = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
            known.looked(try given(known.look(mbid: Self.ye, name: "Ye")), found(away, mbid: Self.ye))
            #expect((known.problem != nil) == away, "\(away)")
        }
        // the folder's pictures as a save left them keep it; read loosely
        #expect(found(true).with(art: [:]).musicbrainzAway == true && Self.preview.musicbrainzAway == nil)
        for (json, read) in [("true", true), ("false", false), ("null", nil), ("\"yes\"", nil)] as [(String, Bool?)] {
            let answer = Data("{\"artist\": \"Ye\", \"musicbrainz_away\": \(json)}".utf8)
            #expect(try JSONDecoder().decode(ArtistImagesPreview.self, from: answer).musicbrainzAway == read, "\(json)")
        }
    }

    static let fanartAway = "fanart.tv could not be reached just now, so its pictures aren't offered"
    static let square = "https://assets.fanart.tv/a.jpg", banner = "https://r2.theaudiodb.com/b.jpg"
    static let photo = "https://commons.wikimedia.org/wiki/Special:FilePath/Ye.jpg?width=1000"

    /// A look at Ye's pictures: those at `urls` offered (nil: every one), and the sources deadwax said were away.
    func sources(_ away: [String]?, _ urls: [String]? = nil, art: [String: String] = [:], mbid: String = ye,
                 musicbrainzAway: Bool = false) -> ArtistImagesPreview {
        let all = Self.preview.candidates.filter { (one: ArtistImageCandidate) -> Bool in urls?.contains(one.url) ?? true }
        let problems = away == [] ? [] : [Self.fanartAway]
        return ArtistImagesPreview(artist: "Ye", path: "Ye", art: art, mbid: mbid, facts: Self.preview.facts, candidates: all,
                                   best: Dictionary(all.map { ($0.kind, $0) }) { first, _ in first }, kinds: Self.preview.kinds,
                                   problems: problems, musicbrainzAway: musicbrainzAway, sourcesAway: away)
    }

    /// (Q27) A first look a picture source didn't answer (deadwax 3.0.25) lands as any other, with pictures from another
    /// or none: MusicBrainz answered, so who they are, and what is in their folder, is known.
    @Test func aPictureSourceThatDidntAnswerDoesntStopTheFirstLook() throws {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        let none = sources(["fanart.tv"], [], art: Self.both)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), none)
        #expect(flow.problem == nil && flow.preview == none && flow.loading == nil && !flow.searchOpen)
        #expect(!flow.canSave && !flow.holdsWork && flow.notOffered == nil, "nothing to choose yet")
        // looked at again with some: the best of each, as a first look's
        let some = sources(["fanart.tv"], [Self.photo])
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), some)
        #expect(flow.preview == some && flow.chosen == ["thumb": Self.photo] && flow.canSave && !flow.holdsWork)
        // another artist picked: theirs land too, nothing of the first's kept under them
        let other = "5b11f4ce-a62d-471e-81fc-a69a8278c7db"
        let theirs = sources(["fanart.tv"], [], mbid: other)
        flow.looked(try given(flow.look(mbid: other, name: "Another Ye")), theirs)
        #expect(flow.problem == nil && flow.preview == theirs && flow.chosen.isEmpty && !flow.canSave && !flow.holdsWork)
        // MusicBrainz away as well, with nothing found: a look that failed, as without it
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources(["fanart.tv"], [], musicbrainzAway: true))
        #expect(flow.problem == Self.fanartAway && flow.preview == theirs)
        #expect(some.with(art: [:]).sourcesAway == ["fanart.tv"] && Self.preview.sourcesAway == nil)
        for (json, read) in [("[\"fanart.tv\", \"Wikidata\"]", ["fanart.tv", "Wikidata"]), ("[]", []), ("null", nil),
                             ("\"fanart.tv\"", nil), ("[1]", nil)] as [(String, [String]?)] {
            let answer = Data("{\"artist\": \"Ye\", \"sources_away\": \(json)}".utf8)
            #expect(try JSONDecoder().decode(ArtistImagesPreview.self, from: answer).sourcesAway == read, "\(json)")
        }
    }

    /// (Q27) Looked at again with a source away: what the last look offered stays, chosen or not, with the folder as it
    /// is now - nothing dropped, nothing said to be offered no more, and Save on.
    @Test func aLaterLookWithAPictureSourceAwayKeepsThePage() throws {
        for left in [[], [Self.banner], [Self.photo, Self.banner]] as [[String]] {
            var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
            flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources([]))
            flow.toggle(kind: "logo", url: Self.square)
            let chosen = flow.chosen
            #expect(chosen == ["thumb": Self.square, "banner": Self.banner, "logo": Self.square])
            for _ in 0..<2 {
                flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources(["fanart.tv"], left, art: Self.both))
                #expect(flow.problem == nil && flow.chosen == chosen && flow.notOffered == nil, "\(left)")
                #expect(flow.canSave && flow.holdsWork && !flow.needsRead)
                #expect(flow.preview?.candidates == Self.preview.candidates && flow.earlier, "each once, as they were")
                #expect(flow.preview?.art == Self.both && flow.preview?.problems == [Self.fanartAway]
                        && flow.preview?.sourcesAway == ["fanart.tv"])
            }
            // every source back: a look like any other, and a picture gone by then is dropped and said
            flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources([], [Self.photo, Self.banner]))
            #expect(flow.chosen == ["banner": Self.banner] && flow.preview?.sourcesAway == [] && !flow.earlier)
            #expect(flow.notOffered == "The pictures you chose for the square image and the logo aren't offered any more, "
                    + "so they won't be saved - choose others.")
        }
        // a like more on fanart.tv is the same picture; one from a source that is back is offered at once
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources(["TheAudioDB"], [Self.square]))
        let liked = ArtistImageCandidate(kind: "thumb", url: Self.square, source: "fanart.tv", label: "Square image (4)")
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")),
                    sources(["Wikidata"], [Self.banner]).with(art: [:], candidates: [liked, Self.preview.candidates[2]]))
        #expect(flow.preview?.candidates.map(\.url) == [Self.square, Self.banner])
        #expect(flow.chosen == ["thumb": Self.square, "banner": Self.banner] && !flow.holdsWork && !flow.earlier)
        // MusicBrainz away next: what is drawn is still from before
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources(["Wikidata"], [Self.banner]))
        #expect(flow.earlier && EditWords.earlierLook == "Some pictures shown are from an earlier look.")
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), away(mbid: Self.ye))
        #expect(flow.problem != nil && flow.earlier)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources(["Wikidata"], [Self.square, Self.banner]))
        #expect(flow.preview?.sourcesAway == ["Wikidata"] && !flow.earlier, "all of it is offered now")
    }

    /// (Q27) Some of a save written and some not, or (Q30) none of it - a kept choice whose source is away can't be checked,
    /// a picture can't be fetched: said, and what wasn't saved is still an edit. What was already there and left there isn't.
    @Test func aSaveSaysWhatItDidntWriteBesideWhatItDid() throws {
        let refused = ["the banner chosen couldn't be checked", Self.fanartAway]
        let thumb = ["thumb": "artist.jpg"], banner = ["banner": "banner.png"]
        let unfetched = "the thumb could not be fetched", full = "could not save artist.jpg: [Errno 28] No space left on device"
        let bannerThere = "banner: banner.png is already there"
        // Replace, the folder's pictures before and after, what deadwax answers, what is said, and whether an edit is left
        for (replace, had, art, written, problems, skipped, said, work) in [
            // the banner's source away
            (false, [:], thumb, ["artist.jpg"], refused, [],
             "Saved artist.jpg. The banner chosen couldn't be checked. \(Self.fanartAway).", true),
            (true, Self.both, Self.both, ["artist.jpg"], refused, [],
             "Saved artist.jpg. The banner chosen couldn't be checked. \(Self.fanartAway).", true),
            // ...and with Replace off, over the picture it has: deadwax says only that it couldn't be checked
            (false, banner, Self.both, ["artist.jpg"], refused, [],
             "Saved artist.jpg. The banner chosen couldn't be checked. \(Self.fanartAway).", false),
            (false, Self.both, Self.both, [], refused, ["thumb: artist.jpg is already there"], refused[0], false),
            // (Q29) one that couldn't be fetched is in `skipped` too, as nothing to write
            (false, [:], thumb, ["artist.jpg"], ["the banner could not be fetched"], ["banner: nothing to write"],
             "Saved artist.jpg. The banner could not be fetched.", true),
            (false, [:], [:], [], [unfetched, "the banner could not be fetched"],
             ["thumb: nothing to write", "banner: nothing to write"], unfetched, true),
            (false, banner, banner, [], [unfetched], [bannerThere, "thumb: nothing to write"], unfetched, true),
            // a full disk leaves a file it couldn't finish
            (false, banner, Self.both, [], [full], [bannerThere], full, true),
            // all of it written, or in place: no edit left
            (false, [:], Self.both, ["artist.jpg", "banner.png"], [], [], "Saved artist.jpg, banner.png.", false),
            (false, Self.both, Self.both, [], [], ["thumb: artist.jpg is already there", bannerThere],
             "Nothing needed writing.", false),
        ] as [(Bool, [String: String], [String: String], [String], [String], [String], String, Bool)] {
            var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
            flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources([], [Self.square, Self.banner], art: had))
            #expect(flow.chosen == ["thumb": Self.square, "banner": Self.banner] && !flow.holdsWork)
            flow.replace = replace
            let ticket = try given(flow.beginSave()).ticket
            flow.saveAnswered(ticket, ArtistImagesApplied(
                artist: "Ye", path: "Ye", results: ArtistImagesResults(written: written, skipped: skipped, problems: problems),
                art: art))
            #expect(flow.saved == said && flow.holdsWork == work && flow.canSave, "\(had) \(said)")
            #expect(flow.chosen == ["thumb": Self.square, "banner": Self.banner])
        }
    }

    /// (Q27) A slot nothing was offered for with a source away takes the best once there is one, which is no edit; one the
    /// person left empty stays empty through an outage, a save between or not.
    @Test func aSlotASourceLeftEmptyIsFilledAndOneLeftEmptyIsNot() throws {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources(["TheAudioDB"], [Self.square, Self.photo]))
        flow.toggle(kind: "thumb", url: Self.photo)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources([]))
        #expect(flow.chosen == ["thumb": Self.photo, "banner": Self.banner] && flow.holdsWork, "their own square is kept")
        flow.toggle(kind: "thumb", url: Self.square)
        #expect(!flow.holdsWork, "the banner put in is what the page starts from")
        // nor over another slot's picture, put there meanwhile
        flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources(["TheAudioDB"], [Self.square]))
        flow.toggle(kind: "banner", url: Self.square)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources([]))
        #expect(flow.chosen == ["thumb": Self.square, "banner": Self.square] && flow.holdsWork)
        // never into a slot a look with every source there had nothing for
        flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources([], [Self.square]))
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources([]))
        #expect(flow.chosen == ["thumb": Self.square])
        // nor while a save nobody answered is still looked for: seen to have written, there is nothing left to ask about
        flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources(["TheAudioDB"], [Self.square]))
        _ = flow.saveFailed(try given(flow.beginSave()).ticket, outcome: .unanswered, words: nil)
        for art in [[:], ["thumb": "artist.jpg"]] {
            flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources([], art: art))
            #expect(flow.chosen == ["thumb": Self.square] && !flow.holdsWork, "\(art)")
        }
        for save in [false, true] {
            flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
            flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), sources([]))
            flow.toggle(kind: "banner", url: Self.banner)
            if save {
                let saving = try given(flow.beginSave())
                flow.saveAnswered(saving.ticket, ArtistImagesApplied(artist: "Ye", path: "Ye",
                                                                     results: ArtistImagesResults(written: ["artist.jpg"]),
                                                                     art: ["thumb": "artist.jpg"]))
            }
            for away in [["TheAudioDB"], []] {
                flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")),
                            sources(away, away == [] ? nil : [Self.square, Self.photo]))
                #expect(flow.chosen == ["thumb": Self.square] && flow.holdsWork != save, "saved \(save), away \(away)")
            }
        }
    }

    /// (Q27) Nothing offered any more: an answer once deadwax says every source was there (3.0.25) - and before that, a
    /// look that may have failed, so nothing is dropped.
    @Test func nothingOfferedIsAnAnswerOnceDeadwaxSaysEverySourceWasThere() throws {
        for away in [[], nil] as [[String]?] {
            var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
            flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview)
            let none = ArtistImagesPreview(artist: "Ye", path: "Ye", mbid: Self.ye, facts: Self.preview.facts,
                                           kinds: Self.preview.kinds, problems: ["no pictures of this artist in any of the sources"],
                                           musicbrainzAway: false, sourcesAway: away)
            flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), none)
            #expect((flow.problem == nil) == (away != nil) && flow.chosen.isEmpty == (away != nil), "\(String(describing: away))")
            #expect((flow.notOffered != nil) == (away != nil) && !flow.canSave)
            var first = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
            first.looked(try given(first.look(mbid: Self.ye, name: "Ye")), none)
            #expect(first.problem == nil && first.preview == none, "nobody has a picture of them")
        }
    }

    /// deadwax's own 503 comes before it writes: an answer. A proxy's has no words of deadwax's, and any other 5xx may
    /// come after a picture is written.
    @Test func aSaveMusicBrainzStoppedIsAnAnswer() throws {
        func answered(_ status: Int, _ detail: String?) -> RetagFlow.Outcome {
            ArtistImagesFlow.outcome(of: APIFailure.answered(.init(status: status, method: "POST",
                                                                   path: "/library/artist/images/apply", detail: detail)))
        }
        #expect(answered(503, "MusicBrainz could not be reached") == .refused && answered(400, "no") == .refused)
        #expect(answered(503, nil) == .unanswered && answered(500, "no") == .unanswered && answered(502, "no") == .unanswered)
        #expect(ArtistImagesFlow.outcome(of: URLError(.timedOut)) == .unanswered)
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        try look(&flow, [:])
        let saving = try given(flow.beginSave())
        let again = flow.saveFailed(saving.ticket, outcome: .refused, words: "MusicBrainz could not be reached")
        #expect(!again && !flow.mayHaveFinished && flow.saved == "MusicBrainz could not be reached" && flow.canSave)
    }

    @Test func outOfReachNothingWritesAndBackItLooksAgain() throws {
        var flow = ArtistImagesFlow(folder: "Ye", mbid: Self.ye, name: "Ye", online: true)
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview)
        let failed = try given(flow.beginSearch("Ye"))
        flow.searchFailed(failed, query: "Ye", words: ArtistManageWords.searchFailed)
        flow.wentAway()
        #expect(!flow.canSave && flow.preview != nil, "what is drawn stays, nothing writes")
        let away = flow.beginSearch("Ye")
        #expect(away == nil)
        let unseen = flow.look(mbid: Self.ye, name: "Ye")
        #expect(unseen == nil && flow.needsRead)
        let back = flow.cameBack()
        #expect(back.look == .init(mbid: Self.ye, name: "Ye") && back.search == "Ye")
        #expect(!flow.canSave, "nothing is written against an answer from before the gap")
        flow.looked(try given(flow.look(mbid: Self.ye, name: "Ye")), Self.preview)
        #expect(flow.canSave)
    }

    // MARK: Move albums

    /// A mutating call's answer required outside the macro (#require can't call a mutating member).
    func given<T>(_ value: T?, sourceLocation: SourceLocation = #_sourceLocation) throws -> T {
        try #require(value, sourceLocation: sourceLocation)
    }

    static func plan(_ name: String, moves: [RefileMove], refused: [RefileRefused] = [], problems: [String] = [])
        -> ArtistManage.NamedPlan {
        .init(name: name, plan: ArtistRefilePlan(currentName: "Ye", toFolder: "Ye", artistMbid: ye, moves: moves,
                                                 refused: refused, problems: problems))
    }

    static let graduation = RefileMove(album: "Graduation", path: "Kanye West/Graduation", targetPath: "Ye/Graduation",
                                       files: 13, retag: ["01.flac"])
    static let yeezus = RefileMove(album: "Yeezus", path: "Kanye/Yeezus", targetPath: "Ye/Yeezus", files: 10)

    @Test func theMovesArePreviewedTogetherAndMoveSendsWhatWasShown() throws {
        let ask = ArtistRefileFlow.Ask(names: ["Kanye", "Kanye West"], mbid: Self.ye, current: "Ye")
        var flow = ArtistRefileFlow(ask, online: true)
        #expect(!flow.canMove)
        let first = try given(flow.preview())
        #expect(first.ask == ask && flow.loading)
        let second = try given(flow.preview())
        flow.previewed(first.ticket, [Self.plan("Kanye", moves: [])])
        #expect(flow.plans == nil, "an older preview lands nowhere")
        let plans = [Self.plan("Kanye", moves: [Self.yeezus]),
                     Self.plan("Kanye West", moves: [Self.graduation],
                               refused: [RefileRefused(album: "808s", path: "Kanye West/808s", reason: "already there")])]
        flow.previewed(second.ticket, plans)
        #expect(flow.canMove && flow.view?.moves.count == 2 && flow.view?.refused.count == 1)

        // the page's names changed since: previewed again, never applied blind
        let more = ArtistRefileFlow.Ask(names: ["Kanye", "Kanye West", "kanye west"], mbid: Self.ye, current: "Ye")
        let moved = flow.changed(more)
        #expect(moved && !flow.canMove)
        let same = flow.changed(more)
        #expect(!same, "the same again: nothing to do")
        let third = try given(flow.preview())
        #expect(third.ask == more)
        flow.previewed(third.ticket, plans + [Self.plan("kanye west", moves: [], refused: [
            RefileRefused(album: "Late", path: "kanye west/Late", reason: "a file in it could not be read")])])
        #expect(flow.canMove)

        let applying = try given(flow.beginMove())
        #expect(applying.map(\.name) == ["Kanye", "Kanye West"], "a name with nothing moving isn't asked")
        let twice = flow.beginMove()
        #expect(!flow.canMove && twice == nil, "one write at a time")
        let meanwhile = flow.changed(ask)
        #expect(!meanwhile, "nothing previews again while a Move is under way")
        let done = [
            ArtistManage.AppliedName(name: "Kanye", plan: plans[0].plan,
                                     results: ArtistRefileResults(moved: [.init(from: "Kanye/Yeezus", to: "Ye/Yeezus")],
                                                                  removedFolders: ["Kanye"])),
            ArtistManage.AppliedName(name: "Kanye West", plan: plans[1].plan,
                                     results: ArtistRefileResults(moved: [.init(from: "Kanye West/Graduation",
                                                                                to: "Ye/Graduation")])),
        ]
        let again = flow.moveEnded(applied: done, stopped: nil)
        #expect(!again)
        #expect(flow.outcome?.text == "Moved 2 albums into Ye/. Kanye/ was left empty and removed.")
        #expect(flow.outcome?.emptied == ["Kanye"] && flow.outcome?.failures == [] && flow.wrote == 1)
        let back = flow.cameBack()
        #expect(!flow.canMove && !back, "done: Done is all that is left")
    }

    @Test func aRefusalStopsTheRestAndNoAnswerLooksAgain() throws {
        let ask = ArtistRefileFlow.Ask(names: ["Kanye", "Kanye West"], mbid: Self.ye, current: "Ye")
        let plans = [Self.plan("Kanye", moves: [Self.yeezus]), Self.plan("Kanye West", moves: [Self.graduation])]
        var flow = ArtistRefileFlow(ask, online: true)
        flow.previewed(try given(flow.preview()).ticket, plans)
        _ = try given(flow.beginMove())
        let first = ArtistManage.AppliedName(name: "Kanye", plan: plans[0].plan,
                                             results: ArtistRefileResults(moved: [.init(from: "Kanye/Yeezus", to: "Ye/Yeezus")]))
        let refused = flow.moveEnded(applied: [first], stopped: (.refused, "MusicBrainz could not be reached just now."))
        #expect(!refused)
        #expect(flow.outcome?.text == "Moved 1 album into Ye/.")
        #expect(flow.outcome?.failures == ["MusicBrainz could not be reached just now."])
        #expect(flow.outcome?.said == "Moved 1 album into Ye/.\nMusicBrainz could not be reached just now.",
                "VoiceOver hears why it stopped, not only what moved")
        #expect(flow.wrote == 1)

        // (Q28) one never sent stops it the same way: what had moved, and why it stopped - no maybe, nothing looked for
        let never = APIFailure.offline(.init(server: ServerAddress(base: URL(string: "http://deadwax.test:8080")!), method: "POST",
                                             path: "/library/artist/refile/apply", reason: "could not connect", device: .iPhone))
        var unsent = ArtistRefileFlow(ask, online: true)
        unsent.previewed(try given(unsent.preview()).ticket, plans)
        _ = try given(unsent.beginMove())
        let looks = unsent.moveEnded(applied: [first], stopped: (RetagFlow.outcome(of: never), EditWords.writeFailure(
            never, failed: ArtistManageWords.moveFailed, admin: false)))
        #expect(!looks && !unsent.mayHaveFinished && unsent.wrote == 1)
        #expect(unsent.outcome?.said == "Moved 1 album into Ye/.\nCan't connect to deadwax. Check your connection, then try again.")

        var lost = ArtistRefileFlow(ask, online: true)
        lost.previewed(try given(lost.preview()).ticket, plans)
        _ = try given(lost.beginMove())
        let unanswered = lost.moveEnded(applied: [first], stopped: (.unanswered, nil))
        #expect(unanswered, "previewed again")
        #expect(lost.mayHaveFinished && lost.needsRead && lost.outcome == nil && !lost.canMove)
        #expect(lost.partly == "Moved 1 album into Ye/." && lost.wrote == 1)
        let again = try given(lost.preview())
        lost.previewed(again.ticket, [Self.plan("Kanye", moves: []), Self.plan("Kanye West", moves: [Self.graduation])])
        #expect(!lost.mayHaveFinished && lost.canMove, "what is left to move, offered on a look made since")

        var nothing = ArtistRefileFlow(ask, online: true)
        nothing.previewed(try given(nothing.preview()).ticket, plans)
        _ = try given(nothing.beginMove())
        let unknown = nothing.moveEnded(applied: [], stopped: (.unanswered, nil))
        #expect(unknown)
        #expect(nothing.partly == nil && nothing.wrote == 1, "nothing known to have moved - the page asks again anyway")
    }

    /// A Move whose answer never came, checked: the name deadwax no longer files anything under (its preview a 404)
    /// had finished - said with the outcome, and Done; never a Look again that asks for nothing.
    @Test func aMoveThatNeverAnsweredHadFinished() throws {
        let ask = ArtistRefileFlow.Ask(names: ["Kanye", "Kanye West"], mbid: Self.ye, current: "Ye")
        let plans = [Self.plan("Kanye", moves: [Self.yeezus]), Self.plan("Kanye West", moves: [Self.graduation])]
        let first = ArtistManage.AppliedName(name: "Kanye", plan: plans[0].plan,
                                             results: ArtistRefileResults(moved: [.init(from: "Kanye/Yeezus",
                                                                                        to: "Ye/Yeezus")]))

        // the previews asked again find nothing under Kanye West: a 404
        var gone = ArtistRefileFlow(ask, online: true)
        gone.previewed(try given(gone.preview()).ticket, plans)
        _ = try given(gone.beginMove())
        let lost = gone.moveEnded(applied: [first], stopped: (.unanswered, nil))
        #expect(lost && gone.settling?.name == "Kanye West" && gone.settling?.paths == ["Kanye West/Graduation"])
        // meanwhile the page's names catch up - the subtitle keeps naming what the Move was for
        let page = gone.changed(.init(names: ["Kanye West"], mbid: Self.ye, current: "Ye"))
        #expect(page && gone.shownFor == ask)
        let check = try given(gone.preview())
        #expect(check.ask.names == ["Kanye West"])
        gone.previewed(check.ticket, [], gone: ["Kanye West"])
        #expect(gone.outcome == .init(text: "Moved 1 album into Ye/. deadwax had finished: 1 album from Kanye West "
                                          + "moved into Ye/.", failures: [], moved: 2, emptied: ["Kanye West"]))
        #expect(!gone.mayHaveFinished && gone.settling == nil && !gone.canMove && gone.shownFor == ask)

        // the page's names no longer hold it - no name left to ask about: settled without a request
        var emptied = ArtistRefileFlow(ask, online: true)
        emptied.previewed(try given(emptied.preview()).ticket, plans)
        _ = try given(emptied.beginMove())
        _ = emptied.moveEnded(applied: [first], stopped: (.unanswered, nil))
        let none = emptied.changed(.init(names: [], mbid: Self.ye, current: "Ye"))
        #expect(none)
        let asked = emptied.preview()
        #expect(asked == nil && emptied.outcome?.moved == 2 && !emptied.mayHaveFinished, "Look again did something")
        #expect(emptied.outcome?.text.hasSuffix("deadwax had finished: 1 album from Kanye West moved into Ye/.") == true)

        // every album it was moving is gone from under the name, though the name still holds others that stay
        var moved = ArtistRefileFlow(ask, online: true)
        moved.previewed(try given(moved.preview()).ticket, plans)
        _ = try given(moved.beginMove())
        _ = moved.moveEnded(applied: [first], stopped: (.unanswered, nil))
        moved.previewed(try given(moved.preview()).ticket, [
            Self.plan("Kanye", moves: []),
            Self.plan("Kanye West", moves: [], refused: [RefileRefused(album: "808s", path: "Kanye West/808s",
                                                                       reason: "already there")]),
        ])
        #expect(moved.outcome?.moved == 2 && moved.outcome?.emptied == [] && !moved.canMove)
    }

    /// ...or it hadn't: what had moved said, and the plan for the rest with Move offered again.
    @Test func aMoveThatNeverAnsweredHadNotFinished() throws {
        let ask = ArtistRefileFlow.Ask(names: ["Kanye West"], mbid: Self.ye, current: "Ye")
        let late = RefileMove(album: "Late", path: "Kanye West/Late", targetPath: "Ye/Late", files: 12)
        let plans = [Self.plan("Kanye West", moves: [Self.graduation, late])]

        var none = ArtistRefileFlow(ask, online: true)
        none.previewed(try given(none.preview()).ticket, plans)
        _ = try given(none.beginMove())
        _ = none.moveEnded(applied: [], stopped: (.unanswered, nil))
        none.previewed(try given(none.preview()).ticket, plans)
        #expect(none.settled == "deadwax hadn't moved the albums under Kanye West when asked, and may still be moving "
                + "them. They're below, to move again - any it has moved by then are left alone.")
        #expect(none.outcome == nil && !none.mayHaveFinished && none.canMove)

        var half = ArtistRefileFlow(ask, online: true)
        half.previewed(try given(half.preview()).ticket, plans)
        _ = try given(half.beginMove())
        _ = half.moveEnded(applied: [], stopped: (.unanswered, nil))
        // a check that fails first: still said as maybe finished, and Look again asks
        half.previewFailed(try given(half.preview()).ticket, words: ArtistManageWords.previewFailed)
        #expect(half.mayHaveFinished && half.settling != nil && half.error != nil)
        half.previewed(try given(half.preview()).ticket, [Self.plan("Kanye West", moves: [late])])
        #expect(half.settled == "deadwax had moved 1 of the 2 albums under Kanye West when asked, and may still be "
                + "moving the rest. They're below, to move again - any it has moved by then are left alone.")
        #expect(half.canMove && half.view?.moves == [late])
        // the page's names read again: said while an album is still below, gone with the last of them
        half.previewed(try given(half.preview()).ticket, [Self.plan("Kanye West", moves: [late])])
        #expect(half.settled != nil)
        for gone in [true, false] {
            var since = half
            if gone {
                since.previewed(try given(since.preview()).ticket, [], gone: ["Kanye West"])
            } else {
                let changed = since.changed(.init(names: [], mbid: Self.ye, current: "Ye"))
                #expect(changed && since.preview() == nil)
            }
            #expect(since.settled == nil && since.view?.moves.isEmpty != false && !since.canMove)
        }
        let again = try given(half.beginMove())
        #expect(again.map(\.name) == ["Kanye West"] && half.settled == nil)

        // it had finished one name, and the names after it - never sent - still have albums to move
        let three = ArtistRefileFlow.Ask(names: ["Kanye", "Kanye West"], mbid: Self.ye, current: "Ye")
        var rest = ArtistRefileFlow(three, online: true)
        rest.previewed(try given(rest.preview()).ticket, [Self.plan("Kanye", moves: [Self.yeezus]),
                                                          Self.plan("Kanye West", moves: [Self.graduation])])
        _ = try given(rest.beginMove())
        _ = rest.moveEnded(applied: [], stopped: (.unanswered, nil))
        #expect(rest.settling?.name == "Kanye")
        rest.previewed(try given(rest.preview()).ticket, [Self.plan("Kanye West", moves: [Self.graduation])],
                       gone: ["Kanye"])
        #expect(rest.settled == "deadwax had finished: 1 album from Kanye moved into Ye/." && rest.outcome == nil)
        #expect(rest.canMove && rest.view?.moves == [Self.graduation])
    }

    /// A look back that couldn't say - MusicBrainz away, so its plan names no album at all - is no verdict: still maybe,
    /// with why and Look again, and Move off, until a look that can.
    @Test func aCheckWithAProblemSaysNothingOfWhatBecameOfTheMove() throws {
        let ask = ArtistRefileFlow.Ask(names: ["Kanye", "Kanye West"], mbid: Self.ye, current: "Ye")
        let plans = [Self.plan("Kanye", moves: [Self.yeezus]), Self.plan("Kanye West", moves: [Self.graduation])]
        let first = ArtistManage.AppliedName(name: "Kanye", plan: plans[0].plan,
                                             results: ArtistRefileResults(moved: [.init(from: "Kanye/Yeezus",
                                                                                        to: "Ye/Yeezus")]))
        let away = "MusicBrainz could not be reached just now"
        let lost = { () throws -> ArtistRefileFlow in
            var flow = ArtistRefileFlow(ask, online: true)
            flow.previewed(try given(flow.preview()).ticket, plans)
            _ = try given(flow.beginMove())
            _ = flow.moveEnded(applied: [first], stopped: (.unanswered, nil))
            return flow
        }
        // of the name it asks about; of another beside it, the first gone; and one beside albums still there to move
        let looks: [(found: [ArtistManage.NamedPlan], gone: [String])] = [
            ([Self.plan("Kanye West", moves: [], problems: [away])], ["Kanye"]),
            ([Self.plan("Kanye", moves: [], problems: [away])], ["Kanye West"]),
            ([Self.plan("Kanye", moves: [], problems: [away]), Self.plan("Kanye West", moves: [Self.graduation])], []),
        ]
        for look in looks {
            var flow = try lost()
            flow.previewed(try given(flow.preview()).ticket, look.found, gone: look.gone)
            #expect(flow.outcome == nil && flow.settled == nil && flow.settling?.name == "Kanye West")
            #expect(flow.mayHaveFinished && flow.partly == "Moved 1 album into Ye/." && flow.error == away)
            #expect(flow.needsRead && !flow.canMove && !flow.loading, "asked again as the app comes back to the front")
            // Look again, MusicBrainz back
            flow.previewed(try given(flow.preview()).ticket, [], gone: ["Kanye", "Kanye West"])
            #expect(flow.outcome?.moved == 2 && flow.error == nil && !flow.mayHaveFinished)
        }
        // with no Move to look back on, a problem is drawn over its plan as ever
        var plain = ArtistRefileFlow(ask, online: true)
        plain.previewed(try given(plain.preview()).ticket, looks[0].found)
        #expect(plain.view?.problems == [away] && plain.error == nil && !plain.mayHaveFinished && !plain.canMove)
    }

    /// Move's waits are worked out from each name's size: one the page hadn't read is read as Move starts, and
    /// without it Move doesn't start - nothing sent, said, and offered again.
    @Test func moveStartsOnlyWithEveryNamesSize() throws {
        let plans = [Self.plan("Kanye", moves: [Self.yeezus]), Self.plan("Kanye West", moves: [Self.graduation])]
        #expect(ArtistRefileFlow.unsized(plans, in: ["Kanye": 1e9, "Kanye West": 0]) == [])
        #expect(ArtistRefileFlow.unsized(plans, in: ["Kanye": 1e9]) == ["Kanye West"])
        #expect(ArtistRefileFlow.unsized(plans, in: ["Kanye": .nan, "Kanye West": -1]) == ["Kanye", "Kanye West"])
        var flow = ArtistRefileFlow(.init(names: ["Kanye", "Kanye West"], mbid: Self.ye, current: "Ye"), online: true)
        flow.previewed(try given(flow.preview()).ticket, plans)
        _ = try given(flow.beginMove())
        flow.moveNotStarted(words: ArtistManageWords.sizesFailed)
        #expect(!flow.applying && flow.notStarted == ArtistManageWords.sizesFailed && flow.canMove && flow.wrote == 0)
        _ = try given(flow.beginMove())
        #expect(flow.notStarted == nil)
        // (Q28) nor once deadwax is back; and the Move's end, told after it, changes nothing
        flow.moveNotStarted(words: "Can't connect to deadwax.")
        let looks = flow.moveEnded(applied: [], stopped: (.refused, "Can't connect to deadwax."))
        #expect(!looks && flow.outcome == nil && flow.canMove && flow.notStarted == "Can't connect to deadwax.")
        flow.wentAway()
        let back = flow.cameBack()
        #expect(back && flow.notStarted == nil && !flow.canMove)
        flow.previewed(try given(flow.preview()).ticket, plans)
        #expect(flow.canMove)
    }

    @Test func theMenuOffersEachToolByItsOwnPermission() {
        let all = Managing.ArtistManaging(images: true, whichArtist: true, move: true, any: true)
        func offered(_ may: Managing.ArtistManaging, online: Bool = true, gone: Bool = false,
                     names: [String] = ["Kanye West"], answered: Bool = true, indexKnown: Bool = true,
                     mbid: String? = nil, byChoice: Bool = false, current: String? = "Ye",
                     moveNames: [String] = ["Kanye West"]) -> ArtistManage.Offered {
            ArtistManage.offered(may: may, online: online, gone: gone, names: names, answered: answered,
                                 indexKnown: indexKnown, mbid: mbid, byChoice: byChoice, current: current,
                                 moveNames: moveNames)
        }
        let nothing = ArtistManage.Offered(images: false, who: false, move: false)
        #expect(offered(all) == .init(images: true, who: true, move: true))
        #expect(offered(Managing.artistManaging([.edit])) == .init(images: true, who: true, move: false))
        #expect(offered(Managing.artistManaging([.library])) == .init(images: false, who: false, move: true))
        #expect(offered(.init(images: true, whichArtist: false, move: false, any: true)) == .init(images: true, who: false,
                                                                                                  move: false))
        #expect(offered(.init(images: false, whichArtist: true, move: false, any: true)) == .init(images: false, who: true,
                                                                                                  move: false))
        #expect(offered(all, online: false) == nothing && offered(all, gone: true) == nothing)
        #expect(!offered(all, online: false).any && offered(all).any)
        #expect(offered(all, names: []).images == false)
        #expect(offered(all, answered: false).who == false && offered(all, indexKnown: false).who == false)
        #expect(offered(all, mbid: Self.ye).who == false && offered(all, mbid: Self.ye, byChoice: true).who == true)
        #expect(offered(all, current: nil).move == false && offered(all, moveNames: []).move == false)
    }

    @Test func aFailedPreviewIsSaidAndOutOfReachNothingMoves() throws {
        let ask = ArtistRefileFlow.Ask(names: ["Kanye West"], mbid: Self.ye, current: "Ye")
        var flow = ArtistRefileFlow(ask, online: true)
        let ticket = try given(flow.preview())
        flow.previewFailed(ticket.ticket, words: ArtistManageWords.previewFailed)
        #expect(!flow.loading && flow.error == ArtistManageWords.previewFailed && !flow.canMove)
        flow.previewed(try given(flow.preview()).ticket, [Self.plan("Kanye West", moves: [Self.graduation])])
        #expect(flow.canMove && flow.error == nil)
        flow.wentAway()
        let away = flow.preview()
        #expect(!flow.canMove && away == nil && flow.needsRead)
        let back = flow.cameBack()
        #expect(back && !flow.canMove)
        flow.previewed(try given(flow.preview()).ticket, [Self.plan("Kanye West", moves: [Self.graduation])])
        #expect(flow.canMove)
        var empty = ArtistRefileFlow(.init(names: [], mbid: nil, current: "Ye"), online: true)
        let nothingAsked = empty.preview()
        #expect(nothingAsked == nil)
    }

    // MARK: Which artist is this?

    @Test func whoSearchesTheNewestAndAsksAgainWhenBack() throws {
        var flow = ArtistWhoFlow(online: true)
        let one = try given(flow.begin("Nirvana"))
        let two = try given(flow.begin("Nirvana"))
        flow.answered(one, query: "Nirvana", [])
        #expect(flow.searching && flow.matches == nil)
        flow.failed(two, query: "Nirvana", words: ArtistManageWords.searchFailed)
        #expect(!flow.searching && flow.note == ArtistManageWords.searchFailed)
        flow.wentAway()
        let away = flow.begin("Nirvana")
        #expect(away == nil)
        let back = flow.cameBack()
        #expect(back == "Nirvana")
        flow.answered(try given(flow.begin("Nirvana")), query: "Nirvana", [MBArtistMatch(mbid: Self.ye, name: "Nirvana")])
        let nothingLeft = flow.cameBack()
        #expect(flow.matches?.count == 1 && flow.note == nil && nothingLeft == nil)
        // a failed search is asked again as it was typed, trimmed - as the web searches it
        flow.failed(try given(flow.begin("  Nirvana UK ")), query: "  Nirvana UK ", words: ArtistManageWords.searchFailed)
        #expect(flow.failedFor == "Nirvana UK")
    }

    @Test func theArtistPagesToolsAreByPermission() {
        #expect(Managing.artistManaging([.edit]) == .init(images: true, whichArtist: true, move: false, any: true))
        #expect(Managing.artistManaging([.library]) == .init(images: false, whichArtist: false, move: true, any: true))
        #expect(Managing.artistManaging([.request]) == .init(images: false, whichArtist: false, move: false, any: false))
    }
}

import Foundation

/// The app's one way to deadwax: a typed function per route, each built on `Routes`, and a generic `call` (and
/// `fetch`, for a route answered with an ETag) for a model declared elsewhere. It talks only to deadwax, never to
/// Navidrome - Navidrome's answers come through deadwax's own routes.
///
/// Every failure is an `APIFailure`, kept whole - status, route, deadwax's `detail`, `why`, `kind` and `busy`, or
/// that nothing answered (offline) or not in time (timeout) - for `ErrorWords` to say in a listener's words. A task
/// cancelled while it waited is a CancellationError, never a failure.
public struct DeadwaxClient: Sendable {
    public let server: ServerAddress
    /// The `deadwax_session` value, when signed in (logins on). Sent as `Cookie:` on every request.
    public var session: String?
    let transport: any HTTPTransport
    /// The device asking (ios/App/Shared/Platform.swift's `Platform.device`): what an address that didn't answer says
    /// to check on it (`unreachableWords`).
    public let device: Device
    /// Told when deadwax says this phone's session has ended - a 401 from any route but the sign-in's own
    /// (api/http.ts noteSignedOut) - with the session the request went out under: one sent under a session a
    /// sign-in has since replaced says nothing about the new one.
    public var onSignedOut: (@Sendable (_ failure: APIFailure, _ sentUnder: String?) -> Void)?

    public init(server: ServerAddress, session: String? = nil, transport: any HTTPTransport, device: Device,
                onSignedOut: (@Sendable (_ failure: APIFailure, _ sentUnder: String?) -> Void)? = nil) {
        self.server = server
        self.session = session
        self.transport = transport
        self.device = device
        self.onSignedOut = onSignedOut
    }

    /// An answer that may be "what you have is still current": a 304 to a request sent with the ETag of the last
    /// answer kept (If-None-Match).
    public enum Fetched<Value: Sendable>: Sendable {
        /// A new answer, with its ETag to send next time (nil when deadwax sent none).
        case fresh(Value, etag: String?)
        /// The answer kept is still the answer.
        case unchanged
    }

    // MARK: building requests

    /// `endpoint`'s URL on this server, its path parameters filled in (each encoded as one path
    /// segment) and the query in the order given. Only names the endpoint declares are sent.
    public func url(_ endpoint: Endpoint, path parameters: [String: String] = [:],
                    query: [(String, String)] = []) -> URL {
        var path = endpoint.path
        for (name, value) in parameters {
            path = path.replacingOccurrences(of: "{\(name)}", with: Self.segment(value))
        }
        // from the base's own components: URL.host drops an IPv6 literal's brackets, and a host set
        // without them makes no URL at all
        var parts = URLComponents(url: server.base, resolvingAgainstBaseURL: false) ?? URLComponents()
        parts.percentEncodedPath = path
        parts.percentEncodedQuery = nil
        parts.fragment = nil
        let sent = query.filter { endpoint.query.contains($0.0) }
        if !sent.isEmpty {
            parts.queryItems = sent.map { URLQueryItem(name: $0.0, value: $0.1) }
            // URLComponents leaves `+` alone, which a server reads as a space
            parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        // ServerAddress.parse only accepts an address a route's URL can be built on
        return parts.url ?? URL(string: server.base.absoluteString + path) ?? server.base
    }

    /// A request for `endpoint`, with the session's cookie when there is one, and the route's own time to answer
    /// when it has one (`Routes.timeouts`).
    public func request(_ endpoint: Endpoint, path parameters: [String: String] = [:],
                        query: [(String, String)] = [], json body: Data? = nil) -> HTTPRequest {
        var headers = ["Accept": "application/json"]
        if let session { headers["Cookie"] = SessionCookie.header(session) }
        if body != nil { headers["Content-Type"] = "application/json" }
        return HTTPRequest(method: endpoint.method, url: url(endpoint, path: parameters, query: query),
                           headers: headers, body: body, timeout: Routes.timeouts[endpoint])
    }

    static func segment(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    // MARK: calling any route

    /// `request`'s answer when its status is one of `accept`; any other is thrown as the APIFailure it is.
    public func answer(_ request: HTTPRequest, accept: Set<Int> = [200]) async throws -> HTTPResponse {
        let response = try await send(request)
        guard accept.contains(response.status) else { throw failure(response, to: request) }
        return response
    }

    /// Calls `endpoint` and reads its answer as `Value` - the one call every typed one below is, for a model
    /// declared anywhere.
    public func call<Value: Decodable>(_ endpoint: Endpoint, as type: Value.Type = Value.self,
                                       path parameters: [String: String] = [:], query: [(String, String)] = [],
                                       json body: Data? = nil, accept: Set<Int> = [200]) async throws -> Value {
        let response = try await answer(request(endpoint, path: parameters, query: query, json: body), accept: accept)
        return try decode(type, response)
    }

    /// `call`, sending `body` as JSON.
    public func call<Value: Decodable, Body: Encodable>(_ endpoint: Endpoint, as type: Value.Type = Value.self,
                                                        path parameters: [String: String] = [:],
                                                        query: [(String, String)] = [], sending body: Body,
                                                        accept: Set<Int> = [200]) async throws -> Value {
        let json: Data
        do {
            json = try JSONEncoder().encode(body)
        } catch {
            throw APIFailure.other("The app couldn't write what it meant to send (\(Body.self)).")
        }
        return try await call(endpoint, as: type, path: parameters, query: query, json: json, accept: accept)
    }

    /// Calls `endpoint` with the ETag of the answer kept (`ifNoneMatch`, nil for none): `.unchanged` when deadwax
    /// says it is still the answer (a 304), else the new one and its ETag.
    public func fetch<Value: Decodable & Sendable>(_ endpoint: Endpoint, as type: Value.Type = Value.self,
                                                   path parameters: [String: String] = [:],
                                                   query: [(String, String)] = [],
                                                   ifNoneMatch etag: String?) async throws -> Fetched<Value> {
        var built = request(endpoint, path: parameters, query: query)
        if let etag, !etag.isEmpty { built.headers["If-None-Match"] = etag }
        let response = try await answer(built, accept: built.headers["If-None-Match"] == nil ? [200] : [200, 304])
        if response.status == 304 { return .unchanged }
        return .fresh(try decode(type, response), etag: response.header("ETag"))
    }

    // MARK: Phase 0's routes

    /// Whether deadwax is there. A 503 is still deadwax answering (its poller stopped), so it is read.
    public func health() async throws -> Health {
        let sent = request(Routes.health)
        let response = try await send(sent)
        if response.status == 200 || response.status == 503 {
            if let health = try? JSONDecoder().decode(Health.self, from: response.body) { return health }
            if response.status == 503 { throw failure(response, to: sent) }
            if (try? JSONSerialization.jsonObject(with: response.body)) == nil {
                // an HTML page: another service on that port, or a proxy with deadwax down behind it
                throw APIFailure.other("Something answered at \(server), but it isn't deadwax (or deadwax isn't"
                                       + " running behind it). Check the address and its port.")
            }
            return try decode(Health.self, response)
        }
        throw failure(response, to: sent)
    }

    /// Who this phone is to deadwax. With logins on and no session, a 401 (`isSignedOut`).
    public func me() async throws -> Me {
        try await call(Routes.me)
    }

    /// Signs in (logins on): who deadwax says this is, and the session to keep. A refusal - a wrong password is a
    /// 401 here, words to show rather than a session that ended - is the answer as it came (`ErrorWords.signInProblem`).
    public func signIn(username: String, password: String) async throws -> (me: Me, session: String) {
        let body = try JSONEncoder().encode(SignInBody(username: username, password: password))
        var unsigned = self
        unsigned.session = nil
        let response = try await unsigned.answer(unsigned.request(Routes.signIn, json: body))
        let me = try decode(Me.self, response)
        guard let session = SessionCookie.value(fromSetCookie: response.header("Set-Cookie")) else {
            throw APIFailure.other("deadwax said yes, but sent no session to keep.")
        }
        return (me, session)
    }

    /// Ends this phone's session on the server. Signing out of nothing is still signed out, and any answer at all
    /// means the phone can forget its session: only nothing answering is thrown.
    public func signOut() async throws {
        _ = try await send(request(Routes.signOut, json: Data("{}".utf8)))
    }

    /// search3 through deadwax. An empty `query` pages every song.
    public func search(_ query: String, songs: Int, songOffset: Int = 0, albums: Int = 0,
                       artists: Int = 0) async throws -> SearchResult {
        try await call(Routes.search, query: [
            ("q", query), ("artistCount", String(artists)), ("albumCount", String(albums)),
            ("songCount", String(songs)), ("songOffset", String(songOffset)),
        ])
    }

    /// The song's audio, as `format` says (`raw`: the file as it is - see `StreamFormat`). The app's
    /// own URLSession fetches it, so this is a request rather than a call.
    public func streamRequest(songID: String, format: String) -> HTTPRequest {
        var built = request(Routes.stream, path: ["song_id": songID], query: [("format", format)])
        built.headers["Accept"] = "*/*"
        return built
    }

    /// A cover at `size` pixels (`CoverSize`).
    public func coverRequest(coverID: String, size: Int) -> HTTPRequest {
        var built = request(Routes.cover, path: ["cover_id": coverID], query: [("size", String(size))])
        built.headers["Accept"] = "image/*"
        return built
    }

    /// Fetches a cover's bytes.
    public func cover(coverID: String, size: Int) async throws -> Data {
        try await answer(coverRequest(coverID: coverID, size: size)).body
    }

    /// A cover as large as Navidrome has it - the cover viewer's (notes/ios.md "The cover, full screen"): the same
    /// route with no `size`, which deadwax passes on to getCoverArt as none, and Navidrome then sends the picture
    /// unresized. Read no further than `CoverZoom.fullMostBytes`.
    public func fullCoverRequest(coverID: String) -> HTTPRequest {
        var built = request(Routes.cover, path: ["cover_id": coverID])
        built.headers["Accept"] = "image/*"
        built.mostBytes = CoverZoom.fullMostBytes
        return built
    }

    /// Fetches a cover's bytes at the largest size there is - `HTTPTooLarge` past `CoverZoom.fullMostBytes`, from the
    /// transport as it reads, or here from a transport that read it all.
    public func fullCover(coverID: String) async throws -> Data {
        let body = try await answer(fullCoverRequest(coverID: coverID)).body
        guard CoverZoom.reads(bytes: body.count) else { throw HTTPTooLarge(most: CoverZoom.fullMostBytes) }
        return body
    }

    /// (U7a) Any picture the cover viewer shows, as large as deadwax has it (CoverSource): each source's own route, asked
    /// with no size - the Archive's fronts at CoverZoom.archiveStandIn, one request for each in turn (U7a-1b: the 1200
    /// shown at once; the original is `archiveOriginalRequest`) - and every one read no further than
    /// `CoverZoom.fullMostBytes`, the folder's picture, CD art and a track's picture included (App Design's answer 11) -
    /// (U7a-3) and an artist's picture: Navidrome's by the viewer's own request for a cover, their folder's whole.
    public func fullPictureRequests(_ source: CoverSource) -> [HTTPRequest] {
        let asked: [HTTPRequest]
        switch source {
        case .navidrome(let coverID):
            asked = [fullCoverRequest(coverID: coverID)]
        case .folder(let path, _):
            asked = [libraryArtRequest(path: path)]
        case .archive(let covers):
            asked = covers.map { archiveCoverRequest($0, size: CoverZoom.archiveStandIn) }
        case .discArt(let path, let file):
            asked = [libraryDiscArtRequest(path: path, file: file)]
        case .picture(let path, let file, let index):
            asked = [trackPictureRequest(path: path, file: file, index: index)]
        case .artist(let coverID):
            asked = [fullCoverRequest(coverID: coverID)]
        case .artistFolder(let path, let kind, _):
            asked = [artistArtRequest(folder: path, kind: kind)]
        }
        return asked.map { (request: HTTPRequest) -> HTTPRequest in
            var capped = request
            capped.mostBytes = CoverZoom.fullMostBytes
            return capped
        }
    }

    /// (U7a) That picture's bytes: the first of its requests deadwax answers with one (200) - nil when none does (no
    /// picture, the Archive away, a front it has none of); `HTTPTooLarge` past `CoverZoom.fullMostBytes`, from the
    /// transport as it reads, or here from a transport that read it all. Only the transport failing is thrown besides.
    /// (U7a-1b) With the front that answered, for the Archive's: its original is asked of that one.
    public func fullPicture(_ source: CoverSource) async throws -> FullPicture? {
        let fronts: [ArchiveCoverID?]
        if case .archive(let covers) = source { fronts = covers } else { fronts = [nil] }
        for (request, front) in zip(fullPictureRequests(source), fronts) {
            let response = try await send(request)
            guard response.status == 200 else { continue }
            guard CoverZoom.reads(bytes: response.body.count) else { throw HTTPTooLarge(most: CoverZoom.fullMostBytes) }
            return FullPicture(bytes: response.body, front: front)
        }
        return nil
    }

    /// (U7a-1b) The Archive's front as it was uploaded (deadwax 2.1.72's `size=full`, CoverZoom.archiveAsked), for the
    /// full-size viewer: waited for `CoverZoom.archiveOriginalWait` - deadwax sends nothing until it has the whole of it
    /// - and read no further than `CoverZoom.fullMostBytes`, as every full-size picture is. Never kept on disk (a capped
    /// read is not a cover CoverDisk takes) and sent with no validator: the app keeps the last one opened (FullCovers).
    public func archiveOriginalRequest(_ cover: ArchiveCoverID) -> HTTPRequest {
        var built = request(Routes.archiveCover, path: ["kind": cover.kind.rawValue, "mbid": cover.mbid],
                            query: [("size", CoverZoom.archiveAsked)])
        built.headers["Accept"] = "image/*"
        built.timeout = CoverZoom.archiveOriginalWait
        built.mostBytes = CoverZoom.fullMostBytes
        return built
    }

    /// (U7a-1b) That original's bytes - nil for anything but a 200: deadwax answers 404 (no front), 502 (the Archive
    /// away, a front past 30 MB or no picture - a PDF) or 504 (the Archive too slow) and falls back to nothing itself;
    /// the 1200 the viewer shows already stays. `HTTPTooLarge` past `CoverZoom.fullMostBytes`; the transport failing,
    /// or the ask called off (the viewer closed - which is what stops deadwax's fetch), is thrown. Asked once, never
    /// again on its own.
    public func archiveOriginal(_ cover: ArchiveCoverID) async throws -> Data? {
        let response = try await send(archiveOriginalRequest(cover))
        guard response.status == 200 else { return nil }
        guard CoverZoom.reads(bytes: response.body.count) else { throw HTTPTooLarge(most: CoverZoom.fullMostBytes) }
        return response.body
    }

    /// A cover's bytes, or `.unchanged` when the copy kept (its ETag `ifNoneMatch`) is still the cover - deadwax
    /// passes Navidrome's revalidation on as a 304 with no body.
    public func cover(coverID: String, size: Int, ifNoneMatch etag: String?) async throws -> Fetched<Data> {
        var built = coverRequest(coverID: coverID, size: size)
        if let etag, !etag.isEmpty { built.headers["If-None-Match"] = etag }
        let response = try await answer(built, accept: built.headers["If-None-Match"] == nil ? [200] : [200, 304])
        if response.status == 304 { return .unchanged }
        return .fresh(response.body, etag: response.header("ETag"))
    }

    /// The CD art for a disc of an album (turntable.md 2.3: `TurntableGeometry.playingDisc`'s disc).
    public func discArtRequest(albumID: String, disc: Int) -> HTTPRequest {
        var built = request(Routes.discArt, query: [("album", albumID), ("disc", String(max(disc, 1)))])
        built.headers["Accept"] = "image/*"
        return built
    }

    /// A disc's CD art, or nil when the album has none (deadwax's 404) - the plain record with the cover as its label.
    public func discArt(albumID: String, disc: Int) async throws -> Data? {
        let response = try await answer(discArtRequest(albumID: albumID, disc: disc), accept: [200, 404])
        return response.status == 404 ? nil : response.body
    }

    // MARK: Phase 1's routes

    /// One album with its songs; nil when Navidrome has none by that id (deadwax answers `{}`). A 404 is thrown,
    /// for `ErrorWords`' gone sentence.
    public func album(id: String) async throws -> Album? {
        try await albumAnswered(id: id).album
    }

    /// The same, with the body as deadwax sent it - an album page keeps it for an album with songs on this phone, so
    /// the copy kept is the answer, not a re-encoding of it (phase2-downloads.md 8.2).
    public func albumAnswered(id: String) async throws -> (album: Album?, body: Data) {
        let response = try await answer(request(Routes.album, path: ["album_id": id]))
        if Self.isEmptyObject(response.body) { return (nil, response.body) }
        return (try decode(Album.self, response), response.body)
    }

    /// One song as Navidrome has it now - its play count and credits; nil when Navidrome has none by that id.
    public func song(id: String) async throws -> Song? {
        let response = try await answer(request(Routes.song, path: ["song_id": id]))
        if Self.isEmptyObject(response.body) { return nil }
        return try decode(Song.self, response)
    }

    /// Tells Navidrome what is playing (`submission` false) or that it was played (true) - the second counts the
    /// play, and passes it on to Last.fm or ListenBrainz. `time`: when it was played, in milliseconds since 1970.
    public func scrobble(songID: String, submission: Bool, time: Int64? = nil) async throws {
        var query = [("submission", submission ? "true" : "false")]
        if let time { query.append(("time", String(time))) }
        _ = try await answer(request(Routes.scrobble, path: ["song_id": songID], query: query))
    }

    /// "This album is about to be played": deadwax measures its songs not yet measured, in the background. The
    /// state it said (`measuring`, `measured`, `busy`, `not_levelled`...), never waited for.
    public func warmLevels(albumID: String) async throws -> String {
        try await call(Routes.levelAlbum, as: LevelWarmed.self, path: ["album_id": albumID], accept: [200, 202])
            .state ?? ""
    }

    /// The id bridge: the album, by Navidrome's id, across the store's ids - asked only when there is a library
    /// (Access.hasLibrary).
    public func storeAlbum(navidromeID: String) async throws -> StoreAlbum {
        try await call(Routes.storeAlbum, query: [("navidrome_id", navidromeID)])
    }

    /// (Album info) One of the store's folders of an album - `folder` as the id bridge's `present` names it, relative
    /// to the library - every file's tags read from the disk now. A 404 for a folder that isn't there.
    public func albumFiles(folder: String) async throws -> [AlbumFile] {
        try await call(Routes.libraryTracks, as: AlbumFiles.self, query: [("album", folder)]).files
    }

    /// Add to my library: the pressing the store holds (`AddRelease.from`). A 409 in words when there is nothing
    /// to add.
    public func addToLibrary(_ release: AddRelease) async throws -> AddedToLibrary {
        try await call(Routes.libraryAdd, sending: release)
    }

    /// Remove from my library: unstarred as you, out of your library - nothing deleted.
    public func removeFromLibrary(navidromeID: String) async throws -> RemovedFromLibrary {
        try await call(Routes.libraryRemove, sending: LibraryRemoveBody(navidromeId: navidromeID))
    }

    // MARK: app 0.4's routes

    /// A song's lyrics (`Routes.lyrics`, server 2.1.5) with the body as deadwax sent it - kept with a downloaded song -
    /// or `.unchanged` when the answer kept (its ETag `ifNoneMatch`) is still the answer: deadwax sends an ETag with
    /// every answer and a 304 with no body for one unchanged. None for the song is an answer (`lines` empty), never a
    /// failure; a 404 is a song Navidrome won't give the asker, thrown for ErrorWords' gone sentence.
    public func lyrics(songID: String, ifNoneMatch etag: String?) async throws -> Fetched<LyricsAnswer> {
        var built = request(Routes.lyrics, path: ["song_id": songID])
        if let etag, !etag.isEmpty { built.headers["If-None-Match"] = etag }
        let response = try await answer(built, accept: built.headers["If-None-Match"] == nil ? [200] : [200, 304])
        if response.status == 304 { return .unchanged }
        return .fresh(LyricsAnswer(lyrics: try decode(SongLyrics.self, response), body: response.body),
                      etag: response.header("ETag"))
    }

    // MARK: app 0.10's playlists (Phase 4)

    /// The asker's playlists and everyone's shared ones, in Navidrome's order (by name) - as the person signed in.
    public func playlists() async throws -> [Playlist] {
        try await call(Routes.playlists, as: PlaylistList.self).playlists
    }

    /// One playlist with its songs, as Navidrome has it now. A 404 - not the asker's and not shared, or deleted - is
    /// thrown, for the page's gone line.
    public func playlist(id: String) async throws -> PlaylistWithSongs {
        try await playlistAnswered(id: id).playlist
    }

    /// The same, with the body as deadwax sent it - a downloaded playlist keeps it (slice 3), so the copy kept is the
    /// answer, not a re-encoding of it.
    public func playlistAnswered(id: String) async throws -> (playlist: PlaylistWithSongs, body: Data) {
        let response = try await answer(request(Routes.playlist, path: ["playlist_id": id]))
        return (try decode(PlaylistWithSongs.self, response), response.body)
    }

    /// A new playlist of the asker's, private, with `songIDs` in their order (none: an empty one) - answered whole.
    /// A blank name, or one too long, is refused in the server's words (a 422).
    public func createPlaylist(name: String, songIDs: [String]) async throws -> PlaylistWithSongs {
        try await call(Routes.createPlaylist, sending: NewPlaylistBody(name: name, songIds: songIDs))
    }

    /// `songIDs` added at the playlist's end. With `.ask`, some there already writes nothing (`done` false).
    public func addToPlaylist(id: String, songIDs: [String], duplicates: PlaylistDuplicates) async throws
        -> PlaylistAddAnswer {
        try await call(Routes.addToPlaylist, path: ["playlist_id": id],
                       sending: PlaylistAddBody(songIds: songIDs, duplicates: duplicates))
    }

    /// Edit's Done: the playlist as Navidrome has it after the write. A 409 is a change made in another app since Edit
    /// began (nothing written); a 404, gone; a 403, not the asker's to change.
    public func editPlaylist(id: String, body: PlaylistEditBody) async throws -> PlaylistWithSongs {
        try await call(Routes.editPlaylist, path: ["playlist_id": id], sending: body)
    }

    /// The asker's playlist deleted, for good - Navidrome has no undo.
    public func deletePlaylist(id: String) async throws {
        _ = try await call(Routes.deletePlaylist, as: PlaylistDeleted.self, path: ["playlist_id": id])
    }

    // MARK: the Library's Shuffle (Phase 4, slice 3b)

    /// A new order of every song of `scope`, its token, its total and its first page - asked ahead as the Library shows
    /// (`playing`: the order the last tap played, which deadwax claims), or by the feed for a fresh order that plays at
    /// once (`claim`).
    public func shuffleStart(scope: PagedScope, playing: String? = nil, claim: Bool = false) async throws -> ShuffleStart {
        var query = [("scope", scope.rawValue)]
        if let playing, !playing.isEmpty { query.append(("playing", playing)) }
        if claim { query.append(("claim", "true")) }
        return try await call(Routes.shuffle, query: query)
    }

    /// A page of the order `token` from `offset`. A 404 - deadwax no longer holds it - is thrown, for the feed to start
    /// over.
    public func shufflePage(token: String, offset: Int) async throws -> ShufflePage {
        try await call(Routes.shufflePage, path: ["token": token], query: [("offset", String(offset))])
    }

    // MARK: Phase 5, slice 1: Search

    /// Search's search3 for `query`, as the person signed in: `counts` of each kind, from `offsets` (each sent only when
    /// above 0, as the web's searchLibrary sends them) - artists, albums and songs, each in Navidrome's order.
    public func searchLibrary(_ query: String, counts: SearchCounts,
                              offsets: SearchCounts = .none) async throws -> LibraryResults {
        var items: [(String, String)] = [
            ("q", query), ("artistCount", String(counts.artists)), ("albumCount", String(counts.albums)),
            ("songCount", String(counts.songs)),
        ]
        if offsets.artists > 0 { items.append(("artistOffset", String(offsets.artists))) }
        if offsets.albums > 0 { items.append(("albumOffset", String(offsets.albums))) }
        if offsets.songs > 0 { items.append(("songOffset", String(offsets.songs))) }
        return try await call(Routes.search, as: LibraryResults.self, query: items)
    }

    /// Every album on disk, as `/library/owned` reduces it - `.unchanged` when the answer kept (its ETag) still is.
    public func owned(ifNoneMatch etag: String?) async throws -> Fetched<OwnedAnswer> {
        try await fetch(Routes.libraryOwned, as: OwnedAnswer.self, ifNoneMatch: etag)
    }

    // MARK: Phase 5, slice 2: MusicBrainz's albums

    /// MusicBrainz's albums for `query` (`Routes.fullySearch`): `limit` of them, no releases walked, with Search's
    /// patience (`quick` - a 400 said as words, MusicBrainz shedding said as busy). A 503 is MusicBrainz away, a 422
    /// with words a search it refused.
    public func fullySearch(_ query: String, limit: Int = SearchAlbums.limit, offset: Int = 0) async throws -> FullySearchAnswer {
        //? (slice 4) More from MusicBrainz asks the next page by `offset` - sent only past the first, as the web's
        var fields = [("query", query), ("limit", String(limit)), ("releases", "false"), ("quick", "true")]
        if offset > 0 { fields.append(("offset", String(offset))) }
        return try await call(Routes.fullySearch, as: FullySearchAnswer.self, query: fields)
    }

    /// One album's every pressing with its tracklist (`Routes.releaseGroup`) - `problem` when MusicBrainz failed part
    /// way, or before the first page. `mbid` as MusicBrainz gave it (the route takes lowercase only).
    public func releaseGroup(mbid: String) async throws -> ReleaseGroupAnswer {
        try await call(Routes.releaseGroup, as: ReleaseGroupAnswer.self, query: [("release_group_mbid", mbid)])
    }

    /// MusicBrainz's artists going by a name (`Routes.searchArtists`): the words typed, never a query - deadwax asks
    /// for the name and its aliases. A 503 is MusicBrainz away, a 422 with words a search it refused.
    public func searchArtists(_ name: String, limit: Int = MBArtistSearch.limit, offset: Int = 0) async throws -> ArtistSearchAnswer {
        var fields = [("name", name), ("limit", String(limit))]
        if offset > 0 { fields.append(("offset", String(offset))) }
        return try await call(Routes.searchArtists, as: ArtistSearchAnswer.self, query: fields)
    }

    /// MusicBrainz's recordings for a query (`Routes.searchSongs`), each with every release it is on.
    public func searchSongs(_ query: String, limit: Int = SongSearch.limit, offset: Int = 0) async throws -> SongSearchAnswer {
        var fields = [("query", query), ("limit", String(limit))]
        if offset > 0 { fields.append(("offset", String(offset))) }
        return try await call(Routes.searchSongs, as: SongSearchAnswer.self, query: fields)
    }

    /// What MusicBrainz's answers saved on deadwax hold matching the words (`Routes.savedSearch`, server
    /// 2.0.0-player.56): artists, albums, songs and the albums credited to exactly the words, each in its own route's
    /// shape - `available` false when nothing could be searched (never an error: MusicBrainz's answer alone, then).
    public func savedSearch(_ words: String) async throws -> SavedSearchAnswer {
        try await call(Routes.savedSearch, as: SavedSearchAnswer.self, query: [("words", words)])
    }

    /// Who a MusicBrainz artist is (`Routes.artistFacts`) - a 503 when MusicBrainz can't say.
    public func artistFacts(mbid: String) async throws -> MBArtistFacts {
        try await call(Routes.artistFacts, as: MBArtistFacts.self, query: [("mbid", mbid)])
    }

    /// (Last.fm, slice A1) An artist's Last.fm answer (`Routes.lastfmArtist`): asked by their MusicBrainz id and their
    /// name, each sent only as the route takes it (LastfmPage.Ask: an id that is one, a name trimmed and not too long)
    /// - always answered while deadwax is in reach: Last.fm off, refused or away is said in the answer, never as a
    /// failure. With neither to send, nothing is asked: `APIFailure.other`.
    public func lastfmArtist(mbid: String?, name: String?) async throws -> LastfmArtist {
        guard let ask = LastfmPage.Ask(mbid: mbid, name: name) else {
            throw APIFailure.other("an artist with neither a MusicBrainz id nor a name")
        }
        var query: [(String, String)] = []
        if let mbid = ask.mbid { query.append(("mbid", mbid)) }
        if let name = ask.name { query.append(("name", name)) }
        return try await call(Routes.lastfmArtist, as: LastfmArtist.self, query: query)
    }

    /// (Last.fm, slice A3) A radio from a song (`Routes.lastfmRadio`, server 2.1.44): the songs of `scope` - yours, or
    /// the store's - Last.fm calls similar to the song `songId`, by its title and artist. Every song of the list at once
    /// - always answered while deadwax is in reach: Last.fm off, refused or away is said in the answer (`songs` nil).
    /// deadwax refuses a blank id, title or artist (422), so none is asked for: `APIFailure.other` (Station.Ask is what
    /// the app asks with, and leaves such a song out before it gets here).
    public func lastfmRadio(songId: String, title: String, artist: String, scope: PagedScope) async throws -> LastfmRadio {
        guard let ask = Station.Ask(songId: songId, title: title, artist: artist) else {
            throw APIFailure.other("a song with no id, title or artist")
        }
        return try await call(Routes.lastfmRadio, as: LastfmRadio.self,
                              query: [("song_id", ask.songId), ("title", ask.title), ("artist", ask.artist),
                                      ("scope", scope.rawValue)])
    }

    /// (Last.fm, slice A4) About's words (`Routes.describeArtist`, `Routes.describeAlbum`): an artist's or an album's
    /// description, asked with only what there is to ask by (AboutBlock.Ask: an id the route takes, Navidrome's
    /// trimmed) - always answered while deadwax is in reach: none, or a source that couldn't be asked, is said in
    /// the answer, never as a failure.
    public func describe(_ ask: AboutBlock.Ask) async throws -> DescribeAnswer {
        let route = ask.kind == .artist ? Routes.describeArtist : Routes.describeAlbum
        return try await call(route, as: DescribeAnswer.self, query: ask.query)
    }

    /// A MusicBrainz artist's albums (`Routes.discography`), as the web's artist page asks them: their albums
    /// (`types=album`) - or (A2, `kinds`) their singles and EPs (`types=single,ep`, the Singles & EPs switch's) - the
    /// studio ones alone with `studioOnly`; `problem` when MusicBrainz broke the list off. A deadwax before 2.1.79 sends
    /// the singles' two types as MusicBrainz refuses them, and answers that as a `problem` (or a failure): the singles'
    /// own trouble.
    public func discography(mbid: String, studioOnly: Bool,
                            kinds: MBArtistPage.Kinds = .albums) async throws -> DiscographyAnswer {
        var query = [("artist_mbid", mbid), ("types", kinds.rawValue)]
        if studioOnly { query.append(("studio_only", "true")) }
        return try await call(Routes.discography, as: DiscographyAnswer.self, query: query)
    }

    /// A Cover Art Archive front through deadwax (`Routes.archiveCover`, server 2.1.24).
    public func archiveCoverRequest(_ cover: ArchiveCoverID, size: Int) -> HTTPRequest {
        var built = request(Routes.archiveCover, path: ["kind": cover.kind.rawValue, "mbid": cover.mbid],
                            query: [("size", String(size))])
        built.headers["Accept"] = "image/*"
        return built
    }

    /// A front's bytes, `.unchanged` for the copy kept (its ETag `ifNoneMatch`) - nil for anything else deadwax
    /// answers: no front (404), the Archive away (502, 504), or a server before 2.1.24 that has no such route (its
    /// 404). The phone draws the empty cover for those; only the transport failing is thrown.
    public func archiveCover(_ cover: ArchiveCoverID, size: Int, ifNoneMatch etag: String? = nil) async throws -> Fetched<Data>? {
        var built = archiveCoverRequest(cover, size: size)
        if let etag, !etag.isEmpty { built.headers["If-None-Match"] = etag }
        let response = try await send(built)
        switch response.status {
        case 200: return .fresh(response.body, etag: response.header("ETag"))
        case 304 where built.headers["If-None-Match"] != nil: return .unchanged
        default: return nil
        }
    }

    /// The id bridge by a release you hold (`Routes.storeAlbum` with `release_mbid`): Navidrome's album for it - nil
    /// when Navidrome doesn't have it, or can't be asked.
    public func navidromeAlbum(releaseMbid: String) async throws -> String? {
        let answer = try await storeAlbum(releaseMbid: releaseMbid)
        guard let id = answer.navidromeId, !id.isEmpty else { return nil }
        return id
    }

    /// Navidrome's album for the first of `releases` it has (api/store.ts `navidromeAlbumFor`), asked in turn - nil
    /// when none.
    public func navidromeAlbum(releases: [String]) async throws -> String? {
        for release in releases {
            if let id = try await navidromeAlbum(releaseMbid: release) { return id }
        }
        return nil
    }

    // MARK: Phase 4, slice 4: artists

    /// Every artist in the collection, in Navidrome's order (getArtists, its index flattened by deadwax).
    public func artists() async throws -> [Artist] {
        try await call(Routes.artists, as: ArtistList.self).artists
    }

    /// One artist and the albums Navidrome has of theirs, as it has them now; nil when Navidrome answers `{}` (no
    /// artist by that id). A 404 is thrown.
    public func artist(id: String) async throws -> ArtistWithAlbums? {
        let response = try await answer(request(Routes.artist, path: ["artist_id": id]))
        if Self.isEmptyObject(response.body) { return nil }
        return try decode(ArtistWithAlbums.self, response)
    }

    // MARK: app 0.8's play history (server 2.1.14)

    /// A page of the person's plays, newest first: the newest (`before` nil), or the one before a page's last.
    public func historyPage(before: HistoryCursor? = nil, limit: Int = PlayHistory.page) async throws -> HistoryPage {
        var query = [("limit", String(limit))]
        if let before {
            query.append(("before_at", String(before.at)))
            query.append(("before_id", before.id))
        }
        return try await call(Routes.history, query: query)
    }

    /// Starts sent to be kept (at most `PlayHistory.postMax`): how many deadwax took, and how many it skipped - nil when
    /// its answer doesn't say. Any 2xx is taken, whatever its body: the starts are deadwax's then, and an answer the app
    /// can't read must never keep them waiting to be sent again for ever (KeptSender forgets a batch only when this
    /// returns).
    @discardableResult
    public func recordStarts(_ starts: [Played]) async throws -> HistoryTaken? {
        let json: Data
        do {
            json = try JSONEncoder().encode(HistoryPost(starts: starts))
        } catch {
            throw APIFailure.other("The app couldn't write what it meant to send (HistoryPost).")
        }
        let response = try await answer(request(Routes.recordHistory, json: json), accept: Set(200..<300))
        return try? JSONDecoder().decode(HistoryTaken.self, from: response.body)
    }

    // MARK: Phase 6, slice 1: Requests

    /// The asker's downloads, slskd's progress laid on - each row saying who asked, with logins on.
    public func jobs() async throws -> JobsAnswer {
        try await call(Routes.jobs)
    }

    /// The ✕: the download cancelled - or, for one somebody else waits for too, only the asker's request withdrawn
    /// (`left`). A 404 is a download that isn't the asker's to act on any more.
    public func cancelJob(_ id: Int) async throws -> CancelAnswer {
        try await call(Routes.cancelJob, path: ["job_id": String(id)])
    }

    /// Another source: the download moved to the next runner-up - `moved` false with the problem when none would take
    /// it. A 409 is a download no longer failed or cancelled.
    public func retryJob(_ id: Int) async throws -> RetryAnswer {
        try await call(Routes.retryJob, path: ["job_id": String(id)])
    }

    /// Same source again: the files that didn't arrive asked of the same peer - `retried` false with the problem.
    public func retryJobSame(_ id: Int) async throws -> RetrySameAnswer {
        try await call(Routes.retryJobSame, path: ["job_id": String(id)])
    }

    /// (F4c) An answer to a download that replaces a copy: taken down at once and acted on at deadwax's next pass, so the
    /// next look at the downloads shows it. `seen`: what the row it was pressed on showed. A 409 is a download that has
    /// changed since then (`ReplaceCopy.changedSince`) or one the answer isn't open for as it stands now, a 503 a server
    /// that can replace nothing just now, a 403 someone who may not - each in deadwax's words.
    public func answerReplacement(_ id: Int, _ answer: ReplaceAnswer,
                                  seen: ReplaceSeen) async throws -> ReplacementAnswer {
        try await call(Routes.replacement, path: ["job_id": String(id)], sending: ReplacementBody(answer: answer, seen: seen))
    }

    /// Clear done: the asker's finished downloads taken off their list (with logins off, forgotten).
    public func clearJobs() async throws -> ClearAnswer {
        try await call(Routes.clearJobs)
    }

    // MARK: Phase 6, slice 2: Get

    /// What the store and the downloads already have of a pressing - held whole or in part, downloading, other
    /// pressings - searching nothing: the store line under Get the album.
    public func storeState(_ release: GetRelease) async throws -> StoreStateAnswer {
        try await call(Routes.storeState, sending: release)
    }

    /// Soulseek searched for a pressing, its folders ranked against its tracklist - or, for one held whole or
    /// downloading whole, nothing searched and the store's word instead.
    public func findCandidates(_ body: FindCandidatesBody) async throws -> FindCandidatesAnswer {
        try await call(Routes.findCandidates, sending: body)
    }

    /// A folder asked for: the job, or (logins on) the download of the same pressing somebody else asked for, joined.
    /// A 409 is deadwax's "already downloading" or "already in your library", in its words; a 502 slskd's refusal.
    public func enqueue(_ body: EnqueueBody) async throws -> EnqueueAnswer {
        try await call(Routes.enqueue, sending: body)
    }

    /// You > Getting albums as kept on deadwax, read leniently - the defaults for anything it doesn't say - and whether
    /// deadwax can keep them.
    public func getSettings() async throws -> GetSettingsAnswer {
        try await call(Routes.preferences)
    }

    // MARK: Phase 6, slice 3: Join, Add and Getting albums

    /// You > Getting albums changed: only what was chosen sent, the rest left as they are - answered with all three as
    /// they stand after it. A 503 is a database that won't keep them, in its words.
    public func saveSettings(_ choice: GetChoice) async throws -> GetSettingsAnswer {
        try await call(Routes.savePreferences, sending: choice)
    }

    /// A download somebody else asked for, joined - one download, everyone who asked waiting for it. A 409 in words is
    /// one that has landed, stopped or been cleared since the line was drawn.
    public func joinJob(_ id: Int) async throws -> JoinAnswer {
        try await call(Routes.joinJob, path: ["job_id": String(id)])
    }

    /// Add to my library from the store line: the pressing a Get would download (GetRelease, what the web's line sends -
    /// FindCandidatesRequest's fields), whose folders the store holds, put in your library. A 409 in words when there is
    /// nothing to add.
    public func addToLibrary(_ release: GetRelease) async throws -> AddedToLibrary {
        try await call(Routes.libraryAdd, sending: release)
    }

    /// The id bridge by a pressing, whole (`Routes.storeAlbum` with `release_mbid`): Navidrome's album for it and the
    /// store's folders of it - a Done row's album, and why it can't be opened (RequestWords.note).
    public func storeAlbum(releaseMbid: String) async throws -> StoreAlbum {
        try await call(Routes.storeAlbum, query: [("release_mbid", releaseMbid)])
    }

    /// (Manual search, slice A2) The id bridge by a download (`Routes.storeAlbum` with `job_id`, server 2.1.40): the
    /// album the store filed it as - a manual search's, filed by its own tags with no release id to ask by - and
    /// Navidrome's album for it. Only your own download, or anyone's with Everyone's downloads (404 otherwise).
    public func storeAlbum(jobId: Int) async throws -> StoreAlbum {
        try await call(Routes.storeAlbum, query: [("job_id", String(jobId))])
    }

    /// A Done row's album asked of the id bridge, by its release or by its job.
    public func storeAlbum(_ album: DoneAlbum) async throws -> StoreAlbum {
        switch album {
        case .release(let id): return try await storeAlbum(releaseMbid: id)
        case .job(let id): return try await storeAlbum(jobId: id)
        }
    }

    // MARK: the turntable's window (turntable.md 4.5)

    /// `/scrub`'s request: `at` and `seconds` (`DeckScrub.ask`) and nothing else.
    public func scrubRequest(songID: String, at: Double, seconds: Double) -> HTTPRequest {
        var built = request(Routes.scrub, path: ["song_id": songID], query: DeckScrub.query(at: at, seconds: seconds))
        built.headers["Accept"] = "audio/flac"
        return built
    }

    /// A window's FLAC from deadwax and where it sits in the song (`X-Deadwax-Window`) - or why there is none, as the
    /// deck's rules take it (`DeckScrub.failure`): nil for a 204, deadwax's answer to a request it saw go away. Not
    /// reaching deadwax at all is thrown (APIFailure), as every route's is; a cancel is thrown as CancellationError.
    public func scrub(songID: String, at: Double, seconds: Double) async throws
        -> Result<(flac: Data, header: DeckScrub.Header), DeckWindowError>? {
        let sent = scrubRequest(songID: songID, at: at, seconds: seconds)
        let response = try await send(sent)
        if response.status == 200 {
            guard let header = DeckScrub.Header.parse(response.header("X-Deadwax-Window")) else {
                return .failure(.failed("its answer didn't say where it is in the song"))
            }
            return .success((response.body, header))
        }
        let words = failure(response, to: sent).words
        let detail = response.status == 415 ? detailWords(response.body, status: 415) : nil
        return DeckScrub.failure(status: response.status,
                                 detail: detail?.hasPrefix("deadwax answered") == true ? nil : detail,
                                 words: words).map { .failure($0) }
    }

    // MARK: answers

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        do {
            return try await transport.send(request)
        } catch {
            if APIFailure.isCancellation(error) { throw CancellationError() }
            // deadwax answered, past the request's mostBytes: said as itself, never as no answer
            if error is HTTPTooLarge { throw error }
            throw APIFailure.noAnswer(error, to: request, server: server, device: device)
        }
    }

    /// `response` as the failure it is, the signed-out hook told of a session that ended.
    func failure(_ response: HTTPResponse, to request: HTTPRequest) -> APIFailure {
        let failure = APIFailure.answered(response, to: request)
        if failure.isSignedOut { onSignedOut?(failure, session) }
        return failure
    }

    /// Reads an answer as `type`; one that can't be read is said in words, naming the field it tripped on.
    public func decode<T: Decodable>(_ type: T.Type, _ response: HTTPResponse) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: response.body)
        } catch {
            throw APIFailure.other("deadwax's answer couldn't be read (\(type)\(Self.what(error))). Is the app"
                                   + " older or newer than the server?")
        }
    }

    static func isEmptyObject(_ body: Data) -> Bool {
        (try? JSONSerialization.jsonObject(with: body) as? [String: Any])?.isEmpty == true
    }

    /// What a decode tripped on, in a few words rather than DecodingError's dump.
    static func what(_ error: Error) -> String {
        func at(_ path: [any CodingKey]) -> String { path.map(\.stringValue).joined(separator: ".") }
        switch error as? DecodingError {
        case .keyNotFound(let key, let context)?:
            let field = at(context.codingPath + [key])
            return ": no \(field)"
        case .typeMismatch(_, let context)?, .valueNotFound(_, let context)?:
            return context.codingPath.isEmpty ? "" : ": \(at(context.codingPath)) isn't what it should be"
        case .dataCorrupted?:
            return ": not JSON"
        default:
            return ""
        }
    }
}

extension DeadwaxClient.Fetched: Equatable where Value: Equatable {}

/// The album warm's answer (`{state}`).
private struct LevelWarmed: Decodable {
    let state: String?
}

import DeadwaxCore
import Observation
import SwiftUI

// Find Another Copy's button and what a press does (F4c - notes/ios.md "Find Another Copy, the ask (F4c)"; the web's
// app/FindAnother.tsx and app/useFindAnother.ts). Its rules and words are Core's (ReplaceCopy's `offer`, AnotherCopy,
// AnotherLookup); what it opens is Sources in its other mode (SourcesPage), which asks the one question before anything is
// downloaded. Nothing here downloads.

/// The one look-up of an album's own pressing, whichever page asked (useFindAnother.ts, called once in the web's App): the
/// session's kept pressings first, else MusicBrainz through deadwax. Only the newest press opens anything, and a press for
/// the album being looked up is that one still. A page that stops showing lets it go (FindAnotherHost), so an answer never
/// opens Sources over another page.
@MainActor
@Observable
final class FindAnotherModel {
    private let server: ServerModel
    private var lookup = AnotherLookup()
    @ObservationIgnored private var task: Task<Void, Never>?

    init(server: ServerModel) {
        self.server = server
    }

    /// Whether this album's button says "Finding…".
    func finds(_ path: String) -> Bool { lookup.finds(path) }

    /// Why this album's last press opened nothing.
    func problem(at path: String) -> String? { lookup.problem(at: path) }

    /// A press for `album`: its pressings read, and `opens` handed the search for another copy of it - or why there is none
    /// kept for its button to say.
    func find(_ album: ScanAlbum, opens: @escaping @MainActor (GetRequest) -> Void) {
        let group = AnotherCopy.group(album)
        guard !group.isEmpty, let number = lookup.press(album.path) else { return }
        task?.cancel()
        task = nil
        if let kept = GroupPageModel.keptAnswer(group) {
            found(album, kept, number: number, opens: opens)
            return
        }
        let client = server.client
        task = Task { [weak self] in
            do {
                guard let client else { throw URLError(.notConnectedToInternet) }
                let pressings = try await client.releaseGroup(mbid: group)
                guard let self, self.lookup.isNewest(number) else { return }
                GroupPageModel.keep(group, pressings)
                self.found(album, pressings, number: number, opens: opens)
            } catch {
                guard let self, !APIFailure.isCancellation(error) else { return }
                let line = ErrorWords.of(error, admin: self.server.access.seesDetail, failed: ReplaceCopy.askFailed)
                _ = self.ended(number, problem: line.said)
            }
        }
    }

    /// The look-up over - false for one let go meanwhile. Why it opened nothing is kept for its album's buttons to draw, and
    /// said to VoiceOver from here, once: the same album can have two of them on one page (the Mac's Needs a look, its row
    /// and the editor beside it), and nothing else moves for it.
    private func ended(_ number: Int, problem: String?) -> Bool {
        guard lookup.ended(number, problem: problem) else { return false }
        if let problem { Notice.announce(problem) }
        return true
    }

    private func found(_ album: ScanAlbum, _ pressings: ReleaseGroupAnswer, number: Int,
                       opens: @MainActor (GetRequest) -> Void) {
        let found = AnotherCopy.found(album, pressings)
        guard ended(number, problem: found.problem), case .search(let find, let subtitle) = found else { return }
        opens(GetRequest(id: GetRequest.numbered(), subtitle: subtitle, search: SourcesSearch(find)))
    }

    /// The page that asked stopped showing: the look-up let go, and what the last one said with it.
    func stop() {
        guard lookup.finding != nil || lookup.problem != nil else { return }
        task?.cancel()
        task = nil
        lookup.stop()
    }

    /// Signed out, or another person.
    func reset() { stop() }
}

/// How the page showing opens Sources for another copy (FindAnotherHost): the Mac's a page of its own put over this one
/// (AppNavigation.findAnother), the phone's the Sources sheet over it (`getting`).
@MainActor
@Observable
final class AnotherOpener {
    /// The phone's Sources sheet, while it is up.
    var getting: GetRequest?

    func open(_ request: GetRequest, on navigation: AppNavigation) {
        if Platform.mac {
            navigation.findAnother(request)
        } else {
            getting = request
        }
    }
}

extension EnvironmentValues {
    /// (F4c) The page showing's opener - nil on a page that opens no Sources for another copy, where the button isn't drawn.
    @Entry var anotherOpener: AnotherOpener? = nil
}

/// "Find Another Copy" beside what it is about - a real button of its own, never inside a row's: Needs a look's row, the
/// editor's line for one of the audio check's issues, and Library Care's Fake FLACs list, on both devices. For someone with
/// BOTH Get albums and Look after the library, on an album with one of the check's issues outstanding, while deadwax can
/// check FLACs; "Apply a Release First." in its place for an album with no release id or none for its release group; and
/// nothing at all otherwise. Off, with why under it, on a deadwax too old to replace a copy (`ReplaceCopy.offered`): what it
/// leads to could ask for nothing. Under it, why the last press opened nothing.
struct FindAnotherButton: View {
    let album: ScanAlbum
    /// Whether this deadwax can check FLACs, as the scan the album is from says (LibraryScanModel.checksFLACs).
    let checks: Bool

    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @Environment(FindAnotherModel.self) private var another
    @Environment(AppNavigation.self) private var navigation
    @Environment(\.anotherOpener) private var opener

    var body: some View {
        if let opener, let offer = Self.offer(album, checks: checks, server: server) {
            VStack(alignment: .leading, spacing: FindAnotherLook.gap) {
                switch offer {
                case .button, .tooOld:
                    let finding = another.finds(album.path)
                    Button((finding ? ReplaceCopy.finding : ReplaceCopy.findAnother).titled) {
                        another.find(album) { (request: GetRequest) -> Void in opener.open(request, on: navigation) }
                    }
                    .buttonStyle(DWButtonStyle(size: .small))
                    .disabled(finding || offer == .tooOld || !reachability.online)
                    .accessibilityLabel(finding ? ReplaceCopy.finding : ReplaceCopy.findAnotherLabel(AudioCheck.name(album)))
                case .apply:
                    Text(ReplaceCopy.applyFirst.titled)
                        .font(FindAnotherLook.face)
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(ReplaceCopy.offWhy(offer, version: server.me?.version, seesDetail: server.access.seesDetail),
                        id: \.self) { (line: String) in
                    Text(line)
                        .font(FindAnotherLook.face)
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let problem = another.problem(at: album.path) {
                    Text(problem)
                        .font(FindAnotherLook.face)
                        .foregroundStyle(DWPalette.amberText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// What this person is offered for the album by this deadwax - nil for nothing (`ReplaceCopy.offer`).
    static func offer(_ album: ScanAlbum, checks: Bool, server: ServerModel) -> ReplaceCopy.Offer? {
        ReplaceCopy.offer(releaseMbid: album.releaseMbid, releaseGroupMbid: album.releaseGroupMbid,
                          outstanding: MetadataQueue.outstanding(album), access: server.access, checks: checks,
                          version: server.me?.version)
    }
}

/// The button's parts: 4 between it and the words under it, in the small face of each device.
enum FindAnotherLook {
    static let gap: CGFloat = 4
    @MainActor static var face: Font { Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small) }
}

/// A page with Find Another Copy on it: how it opens Sources, and when it lets a look-up go. The Mac's is a page of its own
/// put over this one (AppNavigation.findAnother); the phone's the Sources sheet over it, as the album you don't have opens
/// its own (GroupView) - over the editor too, which stays open under it with what is typed.
struct FindAnotherHost: ViewModifier {
    /// The album the page is about, where it is about one at a time (the editors): another in its place lets the look-up go.
    var about: String? = nil
    /// The page asks "Discard changes?" (the editors): a look-up out is let go as it goes up, or its answer would open
    /// Sources over the question, or under it.
    var asking = false

    @Environment(FindAnotherModel.self) private var another
    @Environment(AppNavigation.self) private var navigation
    @Environment(RequestsModel.self) private var requests
    @Environment(PlayerModel.self) private var player
    @State private var opener = AnotherOpener()

    /// What is in front, as far as a look-up minds: the tab, its pages, Now Playing, the editor over them, its album, and
    /// its question about what is typed.
    private struct Front: Equatable {
        let tab: AppTab
        let pages: [AppRoute]
        let covered: Bool
        let editing: UUID?
        let about: String?
        let asking: Bool
    }

    func body(content: Content) -> some View {
        content
            .environment(\.anotherOpener, opener)
            .onChange(of: Front(tab: navigation.tab, pages: navigation.shownStack, covered: navigation.nowPlayingShown,
                                editing: navigation.albumEdit?.id, about: about,
                                asking: asking)) { (_: Front, _: Front) -> Void in
                another.stop()
            }
            .onDisappear { another.stop() }
            .appSheet(item: Binding(get: { opener.getting }, set: { (next: GetRequest?) -> Void in
                // the sheet let go: its search goes as the dismissal begins, as GroupView's does
                if next == nil { opener.getting?.search.close() }
                opener.getting = next
            }), onDismiss: {
                // the one line of what the sheet handed over: "on its way", or that it didn't start
                if let line = requests.sheetGone() { player.say(line) }
            }) { (request: GetRequest) in
                // its one line held since the press that asked for the copy (SourcesPage.replaceCopy)
                SourcesSheet(request: request) {
                    guard opener.getting?.id == request.id else { return }
                    opener.getting = nil
                }
                .macSheet()
            }
    }
}

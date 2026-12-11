"""
The queue's covers come sooner (2 Dec - notes/ios.md "The queue's covers come sooner (2 Dec)"; App Design's rule,
iphone-redesign.md "The queue's covers come sooner", both apps). James, of the queue's covers: "queue covers look good
on both they're just a little slow to load".

This holds:

  - Which covers are asked ahead is Core's (QueueCovers.ahead - QueueCoversTests on Linux): the song playing's and the
    first 24 rows to come, each once, none held, none offline; two at a time (CoversAhead). 24 and two are App
    Design's numbers.
  - What is kept draws at once - the queue's rows alone: a queue row's cover draws a LARGER size the cache holds until
    its own 128 lands, never a smaller one (QueueCovers.standIns). Only the queue's three call sites ask it; every other
    CoverImage and LibraryCover draws its own size or the empty square, as before.
  - The covers are asked ahead at every change of the queue or the place in it (PlayerModel.queueChanged) and let go as
    it stops, through the one cover cache's own fetches, behind every other ask of it (CoverCache.askAhead), nothing
    while deadwax can't be reached; the lock screen's coverAhead is as it was.

After review: asked again whole as deadwax comes back (CoversAhead.again, CoverCache.reach) and as the session or
server changes (PlayerModel.serverChanged); a fetch called off before its task ran asks nothing; a queue row also draws
a larger size already on its way if it lands before its own (CoverImage.standingIn, CoverCache.largerOnItsWay).
"""

import hashlib
import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"
TESTS = IOS / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests"
RULE = CORE / "QueueCovers.swift"
RULE_TESTS = TESTS / "QueueCoversTests.swift"
COVER = APP / "Shared" / "CoverImage.swift"
TILES = APP / "Library" / "LibraryTiles.swift"
QUEUE = APP / "UpNext" / "UpNextScreen.swift"
PANELS = APP / "Player" / "MacPanels.swift"
PLAYER = APP / "Models" / "PlayerModel.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_covers_sooner_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


covers = _load("test_ios_queue_covers")
code, bare, flat, block, member = covers.code, covers.bare, covers.flat, covers.block, covers.member


def digest(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()[:16]


# ----------------------------------------------------------------------------- the rule, Core's

def test_which_covers_is_cores_rule_and_the_numbers_are_app_designs():
    rule = code(RULE)
    #? App Design's numbers: 24 rows to come, two at a time - never changed quietly
    assert "public static let rowsAhead = 24" in rule and "public static let atOnce = 2" in rule
    #? the song playing's, then the rows to come as Up Next draws them (Playing Next's, then the list's), the first 24
    #? rows - rows, not covers - each id once, an empty one and a held one left out; nothing offline
    ahead = flat(member(rule, "public static func ahead"))
    assert ahead == (
        "guard online else { return [] } let toCome = (view.added + (view.list?.rows ?? [])).prefix(rowsAhead)"
        ".map(\\.track.coverArt) var seen = Set<String>() var ids: [String] = [] for id in [view.playing?.coverArt] + "
        "toCome { guard let id, !id.isEmpty, seen.insert(id).inserted, !held(id) else { continue } ids.append(id) } "
        "return ids"), ahead
    #? a larger size stands in, never a smaller one
    assert flat(member(rule, "public static func standIns")) == "CoverSize.steps.filter { $0 > step }"
    #? two out at most, nothing while another ask waits or offline, a held one let go unasked, a newer list calling off
    #? what it doesn't want
    start = flat(member(rule, "public mutating func start"))
    assert start.startswith("guard online, !othersAsking else { return [] }")
    assert "while out.count < QueueCovers.atOnce, !waiting.isEmpty {" in start and "if held(id) { continue }" in start
    assert flat(member(rule, "public mutating func want")) == "guard ids != wanted else { return [] } return again(ids)"
    #? (after review) deadwax back: the list asked again whole, even the same one - a fetch still out runs on
    assert flat(member(rule, "public mutating func again")) == (
        "wanted = ids let keep = Set(ids) let off = out.filter { !keep.contains($0) } out.removeAll { !keep.contains($0) "
        "} waiting = ids.filter { !out.contains($0) } return off")
    #? tested on Linux: each part, and the fetches counted before and after
    tests = code(RULE_TESTS)
    for name in ("theSongPlayingFirstThenTheRowsInOrderEachOnce", "cappedAtTwentyFourRowsToCome",
                 "theListsTailCountsAsItsRows", "heldCoversAreLeftOut", "offlineNothing",
                 "noCoverAndNothingPlayingAskNothing", "onlyALargerSizeStandsIn", "atMostTwoOutAtOnce",
                 "aViewsAskGoesFirst", "aSupersededPrefetchIsCalledOff", "theSameListAgainChangesNothing",
                 "aCoverHeldByNowIsLetGo", "offlineStartsNothing", "askedAgainOnceBack",
                 "aViewsAskStartsBeforeTheFetchesWaitingAhead", "fetchesCountedBeforeAndAfter"):
        assert f"@Test func {name}()" in tests, name


# ----------------------------------------------------------------------------- what is kept draws at once

#? the queue's three: the phone's one cover (every row's, the song playing's, Edit's), the Mac's song playing and the
#? Mac's rows (DockQueueRow, the queue's alone)
STAND_INS = {
    "UpNext/UpNextScreen.swift": ["LibraryCover(id: id, pixels: CoverSize.row, standIn: true)",
                                  "CoverImage(id: playing.coverArt, size: DockLook.playingCover, standIn: true)"],
    "Player/MacPanels.swift": ["CoverImage(id: cover, size: side, standIn: true)"],
    #? LibraryCover passes its own on
    "Library/LibraryTiles.swift": ["CoverImage(id: id, size: (CGFloat(pixels) - 0.5) / max(scale, 1), standIn: standIn)"],
}


def calls(text: str, name: str) -> list[str]:
    """Each call of `name(` in Swift code (comments blanked), flattened, from its name to its closing parenthesis."""
    found = []
    for match in re.finditer(r"(?<![\w.])" + re.escape(name) + r"\(", text):
        depth = 0
        for index in range(match.end() - 1, len(text)):
            if text[index] == "(":
                depth += 1
            elif text[index] == ")":
                depth -= 1
                if depth == 0:
                    found.append(flat(text[match.start():index + 1]))
                    break
    return found


def test_only_the_queues_rows_draw_a_larger_size_held():
    #? CoverImage's own size first; a larger one held only with `standIn`, which is off unless asked
    cover = code(COVER)
    image = member(cover, "struct CoverImage: View")
    assert "let standIn: Bool" in image
    assert "init(id: String?, size: CGFloat, standIn: Bool = false) {" in image
    assert flat(member(image, "private var cached")) == (
        "guard let id, let client = server.client else { return nil } if let own = CoverCache.shared.cached(client: "
        "client, id: id, size: step) { return own } return standIn ? CoverCache.shared.cachedLarger(client: client, id: "
        "id, size: step) : nil")
    #? and its own size is still what it asks - the larger one stands in only until that lands
    assert ("guard let id, let client = server.client, CoverCache.shared.cached(client: client, id: id, size: step) == nil "
            "else { return } if standIn { await standingIn(id: id, client: client, key: key) return } let got = await "
            "CoverCache.shared.load(client: client, id: id, size: step)") in flat(image)
    #? (after review) a queue row's load: its own size asked as any cover's, and a larger size of the same cover already
    #? on its way waited on beside it - drawn if it lands first, until its own does
    assert flat(member(image, "private func standingIn")) == (
        "let step = self.step await withTaskGroup(of: (own: Bool, image: UIImage?).self) { group in group.addTask { (true, "
        "await CoverCache.shared.load(client: client, id: id, size: step)) } group.addTask { (false, await "
        "CoverCache.shared.largerOnItsWay(client: client, id: id, size: step)) } for await landed in group { guard "
        "!Task.isCancelled else { return } guard let image = landed.image else { continue } loaded = Loaded(key: key, "
        "image: image) if landed.own { group.cancelAll() return } } }")
    #? which asks nothing new: a larger size's fetch already out joined, nil at once when none is
    assert flat(member(cover, "func largerOnItsWay")) == (
        "let onItsWay = QueueCovers.standIns(for: size).first { larger in loading[Self.flightKey(Self.key(client, id, "
        "larger), client)] != nil } guard let larger = onItsWay else { return nil } return await load(client: client, id: "
        "id, size: larger, againAfter: Self.againAfter, archive: nil, joining: true)")
    assert ("if let asking = loading[flight] { task = asking.task loading[flight] = (task, asking.waiting + 1) } else if "
            "joining { return nil } else {") in flat(cover)
    #? the queue's rows' alone: standingIn only behind `standIn`, largerOnItsWay only from it, `joining` only from that
    app_text = [code(path) for path in APP.rglob("*.swift")]
    assert sum(text.count("standingIn(") for text in app_text) == 2, "declared, and the task's under standIn"
    assert sum(text.count("largerOnItsWay(") for text in app_text) == 2, "declared, and standingIn's"
    assert flat(cover).count("joining: true") == 1
    #? the larger sizes, nearest first, never a smaller one (Core's QueueCovers.standIns)
    assert flat(member(cover, "func cachedLarger")) == (
        "for larger in QueueCovers.standIns(for: size) { if let image = cached(client: client, id: id, size: larger) "
        "{ return image } } return nil")
    #? LibraryCover's off unless asked
    assert "var standIn = false" in member(code(TILES), "struct LibraryCover: View")
    #? asked by the queue's three alone - every other CoverImage and LibraryCover in the app as it was, its own size or
    #? the empty square
    asked: dict[str, list[str]] = {}
    plain = 0
    for path in sorted(APP.rglob("*.swift")):
        text = code(path)
        for name in ("CoverImage", "LibraryCover"):
            for call in calls(text, name):
                if call.startswith(f"{name}(id: String?"):
                    continue
                if "standIn" in call:
                    asked.setdefault(path.relative_to(APP).as_posix(), []).append(call)
                else:
                    plain += 1
    assert {path: sorted(found) for path, found in asked.items()} == {
        path: sorted(found) for path, found in STAND_INS.items()}, asked
    assert plain > 20, plain
    assert sum(code(path).count("cachedLarger(") for path in APP.rglob("*.swift")) == 2, "declared, and CoverImage's"
    #? DockQueueRow is the queue's alone
    uses = [path.name for path in APP.rglob("*.swift") for _ in re.finditer(r"\bDockQueueRow\(", code(path))]
    assert uses == ["UpNextScreen.swift"], uses


# ----------------------------------------------------------------------------- the queue's covers asked ahead

#? the lock screen's next cover, and its own, as at 7c0e14c1 - beside the queue's, unchanged
COVER_AHEAD = "7da30c00093eda19"
SHOW_NOW_PLAYING = "f4e2b15695816193"


def test_the_queue_asks_its_covers_ahead_at_every_change_and_lets_go_as_it_stops():
    player = code(PLAYER)
    assert flat(member(player, "private func queueCoversAhead")) == (
        "CoverCache.shared.askAhead(upNext, client: server.client)")
    #? every change of the queue or the place in it - QueueController's onChange, a join caught up with included
    changed = flat(member(player, "private func queueChanged"))
    assert "queue = next entries = QueueController.entries(next) queueCoversAhead()" in changed
    #? and as it stops: nothing wanted, everything out called off
    assert "queue = .empty entries = [] queueCoversAhead()" in flat(member(player, "func stop"))
    #? (after review) and as the session or server changes: what's out under the old one called off, asked again
    assert flat(member(player, "private func serverChanged")).startswith(
        "link?.clientBox.client = server.client queueCoversAhead()")
    assert player.count("queueCoversAhead()") == 4, "declared, the change's, the stop's, the server's"
    #? asked from here alone - no page asks the queue's covers ahead
    asks = [path.name for path in APP.rglob("*.swift") for _ in re.finditer(r"\baskAhead\(", code(path))]
    assert sorted(asks) == ["CoverImage.swift", "PlayerModel.swift"], asks
    #? the lock screen's coverAhead, and its own cover, as they were
    assert digest(flat(member(player, "private func coverAhead"))) == COVER_AHEAD
    assert digest(flat(member(player, "private func showNowPlaying"))) == SHOW_NOW_PLAYING


def test_the_cache_asks_them_two_at_a_time_behind_everything_else():
    cover = code(COVER)
    cache = member(cover, "final class CoverCache")
    #? which: Core's rule, with the cache's own knowledge - held at a list row's 128 here, or kept with a download; deadwax
    #? reached, as the cache knows it
    ask = flat(member(cache, "func askAhead"))
    assert ("for id in schedule.want(QueueCovers.ahead(queue, online: !offline, held: { self.holds(client, $0) })) { "
            "callOff(id) } pump()") in ask
    #? another session (signed in again, another server) or none: everything out called off
    assert ("if let was = aheadClient, client?.server.key != was.server.key || client?.session != was.session { for id in "
            "schedule.want([]) { callOff(id) } }") in ask
    assert flat(member(cache, "private func holds")) == (
        "cached(client: client, id: id, size: CoverSize.row) != nil || KeptCovers.shared.url(for: id) != nil")
    #? when: Core's schedule - two at most, none while any other ask waits, none offline - each through the cache's own
    #? load at a list row's 128 (one fetch per cover, shared with any row showing it; the minute after a failure kept)
    pump = flat(member(cache, "private func pump"))
    assert ("let starting = schedule.start(othersAsking: othersAsking > 0, online: !offline, held: { self.holds(client, $0) "
            "})") in pump
    #? (after review) one called off before its task ran asks nothing - `load` would send its request first
    assert ("let task = Task { [weak self] in guard !Task.isCancelled else { return } _ = await self?.load(client: "
            "client, id: id, size: CoverSize.row, againAfter: Self.againAfter, archive: nil, ahead: true) "
            "self?.aheadEnded(id, number) }") in pump
    assert flat(cache).count("ahead: true") == 1, "the fetches ahead alone"
    #? every other ask - a view's, the lock screen's - counted while it waits on a fetch; the fetches ahead go on once
    #? none does
    assert ("private func load(client: DeadwaxClient, id: String, size: Int, againAfter: TimeInterval, archive: "
            "ArchiveCoverID?, ahead: Bool = false, joining: Bool = false) async -> UIImage? {") in flat(cache)
    load = flat(member(cache, "private func load"))
    counted = load.index("if !ahead { othersAsking += 1 } let image = await withTaskCancellationHandler {")
    assert counted > load.index("loading[flight] = (task, 1)")
    assert load.endswith("if !ahead { othersAsking -= 1 if othersAsking == 0 { pump() } } return image")
    #? an end lets the next go; one called off since says nothing
    assert flat(member(cache, "private func aheadEnded")) == (
        "guard aheadOut[id]?.number == number else { return } aheadOut[id] = nil schedule.ended(id) pump()")
    assert flat(member(cache, "private func callOff")) == "aheadOut.removeValue(forKey: id)?.task.cancel()"
    #? (after review) the queue kept as it was last asked with...
    assert "aheadClient = client aheadView = queue guard let client else {" in ask
    #? ...and asked again whole as deadwax comes back - what failed as it went, and a change made while it was away -
    #? then what waits goes on
    reach = flat(member(cache, "func reach"))
    assert reach.startswith("let back = online && offline if online && offline {")
    assert reach.endswith(
        "offline = !online if back, let view = aheadView, let client = aheadClient { for id in schedule.again("
        "QueueCovers.ahead(view, online: true, held: { self.holds(client, $0) })) { callOff(id) } } if online { pump() }")
    assert flat(cache).count("schedule.again(") == 1
    #? nothing of its own: no fetch, no store, no second cache - the cache's one fetch of a cover (P3b's fix round: sent
    #? through Core's coverAsked, so one whose playlist picture changed here is kept off the disk - and, the second
    #? read's, let go from it again if it changed while the fetch was out)
    assert flat(cover).count("data = try await client.answer(asked).body") == 1
    assert flat(cover).count("let asked = PlaylistPicture.coverAsked(client.coverRequest(coverID: id, size: size), ") == 1
    assert "client.cover(coverID:" not in flat(cover)
    assert flat(cache).count("NSCache<") == 1 and "URLSession(" not in flat(cache)

"""
Live queue pick-up in the iPhone's and the Mac's apps (31 Dec; notes/ios.md "Live queue pick-up") against the server's stream
(src/routes/queue_changes.py, 3.0.30) and the web's rule for it (ui/src/lib/liveQueue.ts, app/useResume.ts), read from source.
What the rule DOES is LiveQueueTests.swift's. By hand, not by a fixture: ios/scripts' exporters don't know lib/liveQueue.ts.

- the same numbers and the same questions as the web's, and as the server's keepalive and its stream's shape;
- one place that listens, asked wherever one of the things it reads can change, and never on the Apple TV (LA-6);
- a phone in front alone, a Mac anywhere (LA-5); nothing ever said of it, nor heard of it as deadwax out of reach (LA-7);
- ResumeController given two ways in, and every rule of what is taken still front()'s (LA-3).
"""

import inspect
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src import queue_changes as changes  # noqa: E402
from src.routes import queue_changes as route  # noqa: E402
from tests.test_ios_contract import CORE, _code, swift_function  # noqa: E402
from tests.test_ios_event_log import STREAM, constant  # noqa: E402
from tests.test_ios_needs_look import app_file, swift_like, timeouts  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
WEB = (REPO / "ui" / "src" / "lib" / "liveQueue.ts").read_text(encoding="utf-8")
HOOK = (REPO / "ui" / "src" / "app" / "useResume.ts").read_text(encoding="utf-8")
LIVE = _code((CORE / "LiveQueue.swift").read_text(encoding="utf-8"))
PLAYER = _code(app_file("Models", "PlayerModel.swift"))


def flat(code: str) -> str:
    return " ".join(code.split())


def web(name: str) -> int:
    return int(re.search(rf"export const {name} = ([\d_]+)\b", WEB).group(1).replace("_", ""))


def test_the_waits_and_the_two_questions_are_the_webs():
    swift = {name: float(value) for name, value in re.findall(r"\b(settle|refusedWait|refusedMost): Double = (\d+)", LIVE)}
    assert swift == {"settle": web("LIVE_SETTLE_MS") / 1000, "refusedWait": web("LIVE_RETRY_MS") / 1000,
                     "refusedMost": web("LIVE_RETRY_MOST_MS") / 1000}
    assert "Math.min(LIVE_RETRY_MOST_MS, LIVE_RETRY_MS * 2 ** Math.max(0, Math.min(refusals, 16) - 1))" in WEB
    assert "{ min(refusedMost, refusedWait * pow(2, Double(max(0, min(refusals, 16) - 1)))) }" in LIVE
    # which saves are asked after: another device's, one that doesn't read, and this device's own only when it isn't this app's
    assert "if (from !== device) return true\n  return flying === 0 && rev !== lastRev" in WEB
    asks = flat(swift_function("LiveQueue.swift", "asks"))
    assert asks.count("return") == 2 and "poke.device == device else { return true } return flying == 0 && poke.rev != lastRev" in asks
    # when it listens. The web's, one by one: a queue in hand (`resuming`, below), paused, in sight, the queue the person's own
    # (`shared` and `off`: Access.hasLibrary), signed in (`signInOver`, below); a browser without EventSource has no like here
    assert ("return state.canStream && state.ready && !state.playing && state.visible && state.shared !== true && !state.off &&\n"
            "    !state.signedOut") in WEB
    assert ("follows(on: device) && (inFront || device == .mac) && !playing && mine"
            == flat(swift_function("LiveQueue.swift", "listens")).strip("{} "))


def test_the_apple_tv_has_no_way_to_it():
    assert flat(swift_function("LiveQueue.swift", "follows")).strip("{} ") == "device != .tv"
    # one place asks the rule, and one place opens the stream, behind it
    kit = [path for path in sorted((REPO / "ios").rglob("*.swift")) if "Tests" not in path.parts and ".build" not in path.parts]
    asked = {name: [path.name for path in kit if re.search(rf"(?<!func ){name}", _code(path.read_text(encoding="utf-8")))]
             for name in (r"LiveQueue\.listens\(", r"LiveQueue\.listen\(", r"\bqueueChanges\(\)", r"Routes\.queueChanges\b")}
    assert asked == {r"LiveQueue\.listens\(": ["PlayerModel.swift"], r"LiveQueue\.listen\(": ["PlayerModel.swift"],
                     r"\bqueueChanges\(\)": ["PlayerModel.swift"], r"Routes\.queueChanges\b": ["EventStream.swift"]}


def test_one_place_listens_and_hears_of_everything_it_reads():
    listen = flat(swift_like(PLAYER, "listenLive"))
    assert ("let wanted = resuming != nil && server.signInOver == nil && reachability?.online != false && !interrupted && LiveQueue.listens("
            "on: Platform.device, inFront: inFront, playing: isPlaying, mine: server.access.hasLibrary)") in listen
    # begun once, called off at once: a change of nothing it reads leaves the stream as it is
    assert "guard wanted != (listening != nil) else { return } listening?.cancel() listening = !wanted ? nil : Task {" in listen
    # the session in hand as each stream is asked for; the two things resume is told, and nothing to the listener
    assert "guard let client = self?.server.client else { throw CancellationError() } return try await client.queueChanges()" in listen
    assert "opened: { self?.resuming?.streamOpened(first: $0) }, changed: { self?.resuming?.poked($0) }" in listen
    assert "say" not in listen and "notice" not in listen
    # the queue and playing; the app in front or not; a person gone; who is signed in; deadwax in reach or not
    assert "listenLive()" in swift_like(PLAYER, "observeResume")
    # every state the engine gives, whatever its phase - a song that ends or fails opens the stream as a pause does - and each
    # change of the queue, a play and a pause
    engine = flat(swift_like(PLAYER, "engineChanged"))
    assert "keepAndPrefetch() observeResume() showNowPlaying()" in engine[engine.index("default: break }"):]
    assert "observeResume()" in swift_like(PLAYER, "queueChanged") and PLAYER.count("observeResume()") == 6
    assert "inFront = now" in swift_like(PLAYER, "listens")
    assert "resuming = nil resumeFor = nil listenLive()" in flat(swift_like(PLAYER, "reset"))
    changed = flat(swift_like(PLAYER, "serverChanged"))
    assert "guard Resume.follows(on: Platform.device) else { return } defer { listenLive() }" in changed
    assert "_ = server.signInOver" in swift_like(PLAYER, "watchServer")
    assert "self?.listenLive()" in flat(PLAYER[PLAYER.index("reachability.whenChanged {"):][:300])
    assert PLAYER.count("listenLive()") == 8, "the seven, a call's end among them, and the function"
    # the phone's in front is the scene active - not a call over it, nor the app switcher - and known from the first
    root = app_file("Root", "RootView.swift")
    assert ".onChange(of: scenePhase, initial: true) { _, phase in player.listens(inFront: phase == .active) }" in root


def test_the_stream_is_the_servers_and_heard_out_by_the_logs_reader():
    # its keepalive is the event log's, so its silence is; its address is the server's (test_ios_contract holds every route's)
    assert route.KEEPALIVE_SECONDS == constant(STREAM, "keepalive")
    assert timeouts()["queueChanges"] == constant(STREAM, "silence")
    events = inspect.getsource(route.events)
    assert "event: changed\\ndata: {json.dumps(poke" in events and 'yield ":\\n\\n"' in events
    assert '{"rev": rev, "device": device}' in inspect.getsource(changes.publish)
    listen = flat(swift_function("LiveQueue.swift", "listen"))
    assert 'if case .message("changed", let data, _) = frame { changed(data) }' in listen
    # lost, the log's 5 s; refused - a status, or an answer that isn't a stream - longer each time, from the start once open
    assert "try await wait(settle) while true { var pause = EventStream.retry do {" in listen
    assert "refusals = 0 opened(first) first = false" in listen
    assert ("catch where (error as? APIFailure)?.status != nil || error is EventStream.NotTheStream { refusals += 1 "
            "pause = retryAfter(refusals) } catch {}") in listen
    # its silence says nothing of deadwax out of reach, and it alone is like that
    assert "try await frames(request(Routes.queueChanges), quiet: true)" in swift_function("EventStream.swift", "queueChanges")
    assert "public var quiet = false" in (CORE / "HTTP.swift").read_text(encoding="utf-8")
    transport = _code(app_file("URLSessionTransport.swift"))
    lines = flat(swift_like(transport, "lines"))
    assert "if !request.quiet { heard(false) }" in lines and "failure.code != .cancelled, !request.quiet { self?.heard(false) }" in lines
    assert lines.count("heard(false)") == 2 and transport.count(".quiet") == 2


def test_nothing_is_put_back_under_a_hand_on_the_record_nor_started_by_a_calls_end():
    """(LA-11) The review: a record held is a paused player, and the let-go plays whatever song is there by then."""
    # the web's (3.0.31): asked before it looks, as it listens, and again as the answer lands; here where a queue is put back
    assert HOOK.count("deckMeansToPlay()") == 3 and "if (queue !== asked || playing || deckMeansToPlay()) return" in HOOK
    back = flat(swift_like(PLAYER, "putBack"))
    assert back.startswith("guard asking == nil, !recordPlaysOn() else { return nil }")
    assert back.endswith("guard made != nil else { return nil } pruneShelf() interrupted = false listenLive() return made")
    deck = flat(_code(app_file("Player", "Turntable", "DeckController.swift")))
    assert deck.count("player.recordPlaysOn = { [weak self] in self?.rules?.meantToPlay() == true }") == 1
    # a call's own mark: let go as music plays, however it was begun - not by a Play iOS refused during the call, whose end still
    # plays, nor by a state on its way as the call paused it - and by the call's end, whether or not that says to resume
    assert ("case .playing: retrying = false musicDown.over() if controller?.intendsToPlay == true { interrupted = false }"
            in flat(PLAYER))
    assert flat(swift_like(PLAYER, "interruption")).endswith(
        "else if interrupted { interrupted = false if shouldResume { resume() } else { listenLive() } }")
    assert len(re.findall(r"(?<!var )\binterrupted = ", PLAYER)) == 5, "the call, its end, the sleep, music playing, one put back"


def test_resume_is_told_two_things_and_takes_by_its_own_rules():
    # useResume.ts: a poke is front() at once, its 15 s aside; the stream opening is front(), its first with them aside (3.0.31)
    assert ("if (stream !== made || !pokeAsks((event as MessageEvent).data, device, lastRev, flying)) return\n"
            "      askedAt = -Infinity\n      front()\n") in HOOK
    opening = re.sub(r"\s*//\?[^\n]*", "", HOOK[HOOK.index("let opened = false\n    made.onopen = () => {"):])
    assert flat(opening).startswith("let opened = false made.onopen = () => { if (stream !== made) return refusals = 0 "
                                    "if (!opened) askedAt = -Infinity opened = true front() }")
    assert flat(swift_function("ResumeController.swift", "poked")).strip("{} ") == (
        "guard LiveQueue.asks(data, device: device, lastRev: lastRev, flying: flying) else { return } askedAt = nil front()")
    # (LA-12) the first opening of a stretch of listening asks whatever was asked just before
    assert flat(swift_function("ResumeController.swift", "streamOpened")).strip() == "if first { askedAt = nil } front()"
    # (LA-13) said once: by the songs deadwax held, before this device's Repeat has them
    assert "const songs = back.queue.tracks.map((track) => track.id).join(',')" in HOOK
    take = flat(swift_function("ResumeController.swift", "take"))
    assert 'let songs = back.queue.tracks.map(\\.id).joined(separator: ",")' in take

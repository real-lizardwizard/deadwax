"""
Live queue pick-up (3.0.30): who is told when a person's play queue is saved.

James wanted a paused deadwax that is open to take a newer queue from another device when that device SAVES
it, not only when the app opens or comes back to the front (notes/app.md "Live queue pick-up"). Everything
about taking a queue already exists - GET /queue and each client's re-check - so all this adds is the telling:
a poke, never a payload. A listener that is poked asks GET /queue as it always has, under the rules it always had.

In memory, per person, per event loop. Nothing is kept: a poke nobody was listening for is gone, and a listener
that was away re-checks once when its stream opens again. A save deadwax never saw (another app writing
Navidrome's queue) pokes nobody - that is picked up as before, on coming to the front.

PURE but for the queues: no I/O, nothing awaited. Every call is made on the event loop (the routes are async),
so nothing here is locked.
"""

import asyncio

#? streams one person may hold at once - a tab or an app each. One more is refused (the client then picks up as it
#? did before 3.0.30) rather than an old one closed, which would only make the two take turns
LISTENERS_EACH = 16
#? pokes waiting on one stream. They all say the same thing ("ask again"), so a slow reader loses only repeats
WAITING_EACH = 4

_listeners: dict[str, list[tuple[asyncio.AbstractEventLoop, asyncio.Queue]]] = {}


def listen(user: str) -> asyncio.Queue | None:
    """A queue of pokes for one stream of `user`'s, or None when they hold LISTENERS_EACH already."""
    loop = asyncio.get_running_loop()
    #? another loop's are a finished test's or a stopped server's: nothing will ever read them
    mine = [held for held in _listeners.get(user, []) if held[0] is loop]
    if len(mine) >= LISTENERS_EACH:
        _listeners[user] = mine
        return None
    pokes: asyncio.Queue = asyncio.Queue(maxsize=WAITING_EACH)
    _listeners[user] = [*mine, (loop, pokes)]
    return pokes


def full(user: str) -> bool:
    """Whether `user` holds every stream they may on this loop - asked before a stream is answered, so the refusal
    can be a status and not a stream that closes."""
    loop = asyncio.get_running_loop()
    return sum(1 for held in _listeners.get(user, []) if held[0] is loop) >= LISTENERS_EACH


def stop(user: str, pokes: asyncio.Queue) -> None:
    """That stream has ended."""
    left = [held for held in _listeners.get(user, []) if held[1] is not pokes]
    if left:
        _listeners[user] = left
    else:
        _listeners.pop(user, None)


def publish(user: str, rev: int, device: str) -> int:
    """`user`'s queue was saved as `rev` from `device`: every stream of theirs on this loop is poked. (How many.)"""
    loop = asyncio.get_running_loop()
    told = 0
    for held_loop, pokes in _listeners.get(user, []):
        if held_loop is not loop:
            continue
        if pokes.full():
            #? the oldest goes: the newest rev is the one worth having, and each says only "ask again"
            pokes.get_nowait()
        pokes.put_nowait({"rev": rev, "device": device})
        told += 1
    return told


def listening(user: str) -> int:
    """How many streams `user` holds (the tests, and the cap)."""
    return len(_listeners.get(user, []))


def forget() -> None:
    """Every listener forgotten (the tests)."""
    _listeners.clear()

"""
Live queue pick-up (3.0.30): `GET /deadwax/me/queue/changes`, a stream that says when YOUR play queue was saved.

One server-sent event, `changed`, each time a save of the asker's queue lands (routes/navidrome.py's POST /queue
and POST /queue/at publish it): `{"rev": n, "device": "<the saver's device id>"}` and nothing else - no ids, no
songs, no second. Whoever listens asks GET /deadwax/navidrome/queue as it always has, so there is one way a queue
is read and one set of rules about taking it (notes/app.md "Resume what was playing" and "Live queue pick-up").
src/queue_changes.py holds who is listening.

No Navidrome route: Navidrome is asked nothing here, so it is not on that fixed list. Through `current_user` like
everything a person's; the session is asked again before every line and keepalive (in a worker thread - it may
read SQLite), and the stream closes once it has ended, as the event log's does (routes/interface_logs.py).

Says nothing, ever, with logins off (one queue for everyone: a paused player never takes somebody else's) and to
the break-glass admin (who keeps no queue): the stream opens, keeps alive and is never poked. A person holding
queue_changes.LISTENERS_EACH streams already is refused another, a 429: that client picks up as it did before 3.0.30.
"""

import asyncio
import json

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import StreamingResponse

from src import queue_changes as changes
from src.api.navidrome_endpoint import asks_as_shared, client_for
from src.config import Config
from src.logger import logger
from src.users import current_user

router = APIRouter()

#? a comment line this often, so a proxy keeps the stream open and a reader that has gone is noticed
KEEPALIVE_SECONDS = 15
TOO_MANY = "Too many of your devices are listening for the queue at once"


def still_signed_in(request: Request, user: str) -> bool:
    """Whether the person the stream was opened for is still signed in, as the same person. SYNCHRONOUS (a session
    is read from SQLite at most every minute): the stream asks it in a worker thread."""
    try:
        return current_user(request) == user
    except HTTPException:
        return False
    except Exception as e:
        #? a database that can't be read is no answer at all: closed, as every request would be refused (503)
        logger.warning(f"the queue's stream couldn't check its listener is still signed in, so it closed ({type(e).__name__})")
        return False


def says_nothing(request: Request) -> bool:
    """Logins off, or the break-glass admin: nothing a paused player may take, so nobody is poked."""
    return not Config.logins_on() or asks_as_shared(client_for(request))


async def events(request: Request, user: str, listens: bool):
    """The stream's lines: something at once (so it is seen OPEN now - gzip and some proxies hold a response back
    until it has a body), then a `changed` event a poke, a comment line every KEEPALIVE_SECONDS otherwise.

    The listener is registered HERE, as the stream's first line is asked for, never by the route: a response whose
    reader had gone before it began is never iterated, and its `finally` would never run to give the place back."""
    pokes = changes.listen(user) if listens else None
    if listens and pokes is None:
        return
    try:
        yield ":\n\n"
        while True:
            chunk = ":\n\n"
            if pokes is None:
                await asyncio.sleep(KEEPALIVE_SECONDS)
            else:
                try:
                    poke = await asyncio.wait_for(pokes.get(), timeout=KEEPALIVE_SECONDS)
                    chunk = f"event: changed\ndata: {json.dumps(poke, separators=(',', ':'))}\n\n"
                except asyncio.TimeoutError:
                    pass
            if not await asyncio.to_thread(still_signed_in, request, user):
                return
            yield chunk
    finally:
        if pokes is not None:
            changes.stop(user, pokes)


@router.get("")
async def queue_changes(request: Request, user: str = Depends(current_user)):
    listens = not says_nothing(request)
    if listens and changes.full(user):
        raise HTTPException(status_code=429, detail=TOO_MANY)
    return StreamingResponse(
        events(request, user, listens),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-store",
            "Connection": "keep-alive",
            #? nginx buffers a proxied response by default: its own way for a response to ask not to be
            "X-Accel-Buffering": "no",
        },
    )

"""
The key deadwax keeps for each signed-in person (3.0.1): what a playlist's picture is set with.

A playlist's picture lives in Navidrome, and only its NATIVE API can set one (Subsonic has no upload). That API takes
a JWT only a password gets, and deadwax keeps no password - so the one native login a sign-in makes (src/auth.py
_native_login) is KEPT, sealed, per person (store.py native_keys, auth.seal_native_key). James chose this (8 Dec
2026, "Navidrome, keep a key") told its cost: for an admin, that key can manage Navidrome's accounts. So:

  USED FOR EXACTLY THIS: the three picture calls below and its own renewal. People and Change password go on asking
  for the password; a kept key is never held as an unlock, and nothing else reads it.

  ONLY EVER SENT TO THE ADDRESS IT WAS GOT FROM: that address is inside the seal, and another NAVIDROME_URL at use
  drops the key unsent (here, and again in navidrome_admin's _send).

  KEPT ALIVE: Navidrome's JWT lasts its SessionTimeout (48 h by default) from its last use, and every answer carries
  a refreshed one, written back here. A key unused for RENEW_AFTER_SECONDS gets one quiet `keepalive` from the
  lifespan's worker (run_renewals) - one person at a time.

  DROPPED - the row deleted, said in the log, never the key: Navidrome's 401 (the password changed, the account
  went, its secret made anew); a seal that won't open; another address; the person's LAST SESSION gone (sign-out
  does it at once, the worker's pass finds one that ran out); their password changed or reset; their removal; a
  start with logins off (forget_all). With no key a call raises NeedsPassword, and the app asks for the password
  once (routes/own_password.py's key route).

  ONLY FOR SOMEONE SIGNED IN, decided by the database and not by a look at it: the keep writes only where a live
  session of theirs exists, and the last-session drop deletes only where none does - one statement each
  (store.keep_native_key, drop_native_key_signed_out), so neither can cross a sign-in or a sign-out. A keep never
  replaces a later login's key. And what a delete or rewrite frees is overwritten in the file (store._secure).

NEVER LOGGED OR ANSWERED: the JWT. Every Navidrome fact here was read from its source (v0.65.0 and v0.61.0), never
watched against a real one - notes/logins.md "A key kept for each signed-in person".
"""

import asyncio
import time

from src import auth
from src.api import navidrome_admin
from src.config import Config
from src.logger import logger

#? what a route catches: a native call that didn't work (its `kind` says how)
NativeError = navidrome_admin.NativeError

#? How long a key may go unused before the worker renews it: well inside Navidrome's 48 h, and inside a day's too
RENEW_AFTER_SECONDS = 8 * 3600
#? how often the worker looks, and the pause between one person's renewal and the next
PASS_EVERY_SECONDS = 300
RENEW_GAP_SECONDS = 1.0


class NeedsPassword(Exception):
    """There is no key to ask with - none kept, or the one kept just dropped: the password is asked for once."""


class NoDatabase(Exception):
    """The kept keys couldn't be read: deadwax's database isn't answering."""


async def _drop(store, user: str, why: str, sealed: str) -> None:
    await asyncio.to_thread(auth.drop_native_key, store, user, why, sealed)


async def _opened(store, row: dict) -> navidrome_admin.Unlock:
    """The kept key in `row`, opened to be used - or dropped, and NeedsPassword: it won't open, isn't this
    person's, or was got from another address than NAVIDROME_URL is now."""
    unlock = auth.unseal_native_key(row["sealed"])
    if unlock is None or unlock.user != row["user"]:
        why = "it was sealed with another DEADWAX_SECRET_KEY"
    elif unlock.base != (Config.NAVIDROME_URL or "").rstrip("/"):
        why = "NAVIDROME_URL is no longer the address it was got from"
    else:
        return unlock
    await _drop(store, row["user"], why, row["sealed"])
    raise NeedsPassword()


async def _use(store, row: dict, call, now: float | None = None):
    """`call(unlock)` with the kept key in `row`: its answer. Once Navidrome has answered, the refreshed JWT is
    written back and the key counts as used now - only over the row as it was read, so a key a newer login gave
    stands. Navidrome's 401 drops the key (NeedsPassword)."""
    unlock = await _opened(store, row)
    before, answered, refused = unlock.jwt, False, False
    try:
        result = await call(unlock)
        answered = True
        return result
    except NativeError as e:
        if e.kind != "locked":
            raise
        refused = True
    finally:
        if not refused and (answered or unlock.jwt != before):
            try:
                await asyncio.to_thread(store.native_key_used, row["user"], row["sealed"], auth.seal_native_key(unlock),
                                        time.time() if now is None else now)
            except Exception as e:
                logger.warning(f"could not keep {row['user']}'s renewed key to Navidrome ({type(e).__name__})")
    await _drop(store, row["user"], "Navidrome no longer takes it", row["sealed"])
    raise NeedsPassword()


async def _as(store, user: str, call):
    try:
        row = await asyncio.to_thread(store.native_key, user)
    except Exception as e:
        logger.error(f"could not read {user}'s key to Navidrome ({type(e).__name__}: {e})")
        raise NoDatabase() from None
    if row is None:
        raise NeedsPassword()
    return await _use(store, row, call)


async def set_picture(store, user: str, playlist_id: str, data: bytes, mime: str) -> None:
    """A playlist's picture set in Navidrome as `user` - NeedsPassword, or NativeError."""
    await _as(store, user, lambda unlock: navidrome_admin.set_playlist_image(unlock, playlist_id, data, mime))


async def remove_picture(store, user: str, playlist_id: str) -> None:
    await _as(store, user, lambda unlock: navidrome_admin.remove_playlist_image(unlock, playlist_id))


async def has_picture(store, user: str, playlist_id: str) -> bool | None:
    """Whether the playlist has a picture of its own - None when Navidrome doesn't say."""
    return await _as(store, user, lambda unlock: navidrome_admin.playlist_has_image(unlock, playlist_id))


async def renew_pass(store, now: float | None = None) -> dict[str, int]:
    """
    One pass over every kept key, one person at a time: dropped when its person has no session left (signed out
    everywhere, or the last one ran out), when it won't open or its address isn't NAVIDROME_URL; renewed with one
    `keepalive` when unused for RENEW_AFTER_SECONDS - Navidrome's 401 drops it, anything else (not answering) leaves
    it for the next pass. One person's failure never stops the rest.
    """
    now = time.time() if now is None else now
    counts = {"renewed": 0, "dropped": 0, "left": 0}
    rows = await asyncio.to_thread(store.native_keys)
    asked = False
    for row in rows:
        try:
            #? one statement decides it against the sessions: a sign-in during the pass keeps what it kept
            if await asyncio.to_thread(auth.drop_native_key, store, row["user"],
                                       "they aren't signed in anywhere any more", None, True):
                counts["dropped"] += 1
            elif now - row["renewed_at"] >= RENEW_AFTER_SECONDS:
                if asked:
                    await asyncio.sleep(RENEW_GAP_SECONDS)
                asked = True
                await _use(store, row, navidrome_admin.keepalive, now)
                counts["renewed"] += 1
            else:
                await _opened(store, row)
        except NeedsPassword:
            counts["dropped"] += 1
        except NativeError as e:
            counts["left"] += 1
            logger.info(f"could not renew {row['user']}'s key to Navidrome this time ({e.kind})")
        except Exception as e:
            counts["left"] += 1
            logger.warning(f"could not look after {row['user']}'s key to Navidrome ({type(e).__name__})")
    return counts


def forget_all(store) -> int:
    """Every kept key gone - at a start with logins off. SYNCHRONOUS; how many there were, said once in the log
    (never a key); a database that won't answer is logged and stops nothing."""
    try:
        gone = store.empty_native_keys()
    except Exception as e:
        logger.warning(f"could not empty the kept Navidrome keys with logins off ({type(e).__name__})")
        return 0
    if gone:
        logger.info(f"logins are off, so deadwax dropped the {gone} key{'' if gone == 1 else 's'} to Navidrome it kept "
                    f"for signed-in people")
    return gone


async def run_renewals(store) -> None:
    """The renewals, for as long as deadwax runs with logins on. A pass that fails is tried again next time."""
    while True:
        await asyncio.sleep(PASS_EVERY_SECONDS)
        try:
            await renew_pass(store)
        except asyncio.CancelledError:
            raise
        except Exception as e:
            logger.error(f"the pass over the kept Navidrome keys couldn't run this time ({type(e).__name__})")

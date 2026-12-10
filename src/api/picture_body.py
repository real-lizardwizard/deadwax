"""
A picture sent as a request's body (2.1.81 an album's cover, 3.0.1 a playlist's picture): read with a running cap.
deadwax's image has no form parser, and none is added - the picture IS the body, as it is.
"""

from fastapi import HTTPException, Request
from starlette.requests import ClientDisconnect


async def read_picture(request: Request, most: int, too_large: str) -> bytes:
    """
    The request's body, read a piece at a time and given up - a 413 saying `too_large` - as soon as it has run past
    `most` bytes.

    The count of what has arrived is the rule. A Content-Length that already says more is refused before anything
    is read, which saves a phone the sending; one that says less, or none at all (a chunked body), changes nothing:
    the pieces are counted either way, and nothing past the cap is kept.
    """
    refused = HTTPException(status_code=413, detail=too_large)
    declared = request.headers.get("content-length") or ""
    if declared.isdigit() and int(declared) > most:
        raise refused

    pieces, size = [], 0
    try:
        async for piece in request.stream():
            size += len(piece)
            if size > most:
                raise refused
            pieces.append(piece)
    except ClientDisconnect:
        #? whoever was sending it left: nobody reads this answer, and nothing was written
        raise HTTPException(status_code=400, detail="the picture stopped arriving before all of it was here")
    return b"".join(pieces)

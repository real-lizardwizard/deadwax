"""
What every test starts from (2.1.49): the Library's album lists kept from Navidrome's answers
(src/index_keep.py) are kept by a clock, for whoever asks - so a list one test read would answer the next
test's ask for the same person and scope. Dropped, and the library settled, before each.
"""

import httpx
import pytest

from src import index_keep


@pytest.fixture(autouse=True)
def no_album_list_kept():
    index_keep.reset()
    yield
    index_keep.reset()


#? (3.0.1) Every sign-in through Navidrome makes one login at its NATIVE API now (src/auth.py _native_login), and
#? most logins-on tests wire only a Subsonic fake. So the native client a test didn't wire is built here on a
#? transport that refuses to connect - what an unreachable Navidrome looks like (no key kept, the sign-in stands) -
#? and never on a socket. A test that wires its own (test_logins.wire_native, test_people's nd) is left as it is.
def _no_native_api(request):
    raise httpx.ConnectError("no native API is wired in this test", request=request)


@pytest.fixture(autouse=True)
def no_native_api_unasked(monkeypatch):
    #? imported here, never at the top: this file is read before pytest's own log handlers are on the root logger,
    #? and src.logger (which the module brings in) would then put deadwax's there for every test - the event log's
    #? tests add their own, and saw each line twice
    from src.api import navidrome_admin

    async def get(self, base):
        if self.client is None or self.client.is_closed or self.base != base:
            self.client = httpx.AsyncClient(base_url=base, transport=httpx.MockTransport(_no_native_api),
                                            follow_redirects=False)
            self.base = base
        return self.client

    monkeypatch.setattr(navidrome_admin._Client, "get", get)
    navidrome_admin._native.client = None
    yield
    navidrome_admin._native.client = None

# deadwax

<p align="center">
  <img src="interface/player/icon.svg" width="128" height="128">
</p>

<p align="center">
  <a href="https://github.com/real-lizardwizard/deadwax/releases"><img src="https://img.shields.io/github/v/release/real-lizardwizard/deadwax" alt="GitHub Release"></a>
  <a href="https://github.com/real-lizardwizard/deadwax/pkgs/container/deadwax"><img src="https://img.shields.io/badge/ghcr.io-real--lizardwizard%2Fdeadwax-blue" alt="Container image"></a>
</p>

*Formerly **jimbrainz**. Dead wax is the blank ring between a record's last groove and its label, where the matrix number that tells one pressing from another is scratched — which is the whole idea here.*

An app for finding music on MusicBrainz, pulling it down through slskd, keeping the result tidy afterwards, and playing it - on your phone's home screen or in a desktop browser. Search is centred on specific **Releases** and **Release Groups** rather than artists — because most of the time you want one particular pressing of one album, not somebody's entire discography.

Pick the release you actually want, and deadwax searches Soulseek, ranks what comes back against that release's real tracklist, and shows you why each candidate scored what it did. One tap queues it; when it finishes it gets tagged from the MusicBrainz data and filed into your library. Then the app plays it from Navidrome, shows you what you've actually got — including when you're holding three different pressings of the same record — and lets you correct anything that landed wrong.

![deadwax — Dummy, an album you don't have, on its 2017 vinyl: the Pressing list open, each pressing saying what it changes about the tracklist twelve of its twenty share](assets/images/search.png)

<sub>*Dummy*, opened from Search, on its 2017 vinyl: twenty pressings - vinyl, CD, cassette, SHM-CD, across seven countries - in the Pressing list, each saying only what it changes about the tracklist twelve of them share. This one drops "It's a Fire" and carries a shorter "Biscuit", marked in its tracklist; the CD pressing deadwax already holds is said under Get the album.</sub>

<!--
  These are captured from the running app, at 2x, against stand-ins for Navidrome and slskd
  shaped from their own code, with MusicBrainz's answers as it gave them (notes/screenshots.md
  says how). No screenshot claims a real download happened.

  The library is a throwaway one: real FLAC files tagged and filed by deadwax's own code from
  real MusicBrainz releases, with covers from the Cover Art Archive - but the audio is quiet
  noise of the right length, which is why its bitrate reads low for FLAC.

  A moving demo would still be worth having for the search -> candidates -> download flow.
  ffmpeg, for a README-sized GIF out of a screen recording (2-4MB rather than 21):

      ffmpeg -i recording.mov -vf "fps=12,scale=1200:-1:flags=lanczos,split[a][b];\
      [a]palettegen[p];[b][p]paletteuse" -loop 0 assets/videos/demo.gif
-->

_Please note; this is a silly and fun container i made for my own server, its probably kinda shitty, the code is a mess, and theres certainly better alternatives out there. buuut if you like it thats awesome :)_<3

> **New here?** [The guide](docs/README.md) covers everything, step by step: [getting started](docs/getting-started.md), [every setting](docs/configuration.md), [finding music](docs/finding-music.md), [downloading](docs/downloading.md), [organizing](docs/organizing.md), [the library](docs/library.md), [the app and its player](docs/player.md), [sharing deadwax](docs/sharing.md), [how matching works](docs/matching.md) and [troubleshooting](docs/troubleshooting.md). This README is the tour.

> **Heads up:** this is a fork of [LidBrainz](https://github.com/dual-shock/lidbrainz) that has diverged a long way. LidBrainz sends things to Lidarr; deadwax cut Lidarr out entirely and talks to slskd directly. If you want the Lidarr version, go use the original — it's good.

## Why not Lidarr?

Because of one specific thing that couldn't be fixed from the outside.

When you pick a *particular* release — the 2011 remaster, the deluxe edition — and hand it to Lidarr, all of that detail dies at the API boundary. Lidarr's search command only takes an album id, so the plugin doing the actual Soulseek search rebuilds a generic query from scratch and grabs whatever comes back. Tubifarry's own maintainer [confirms Custom Formats can't target the release variant you selected](https://github.com/TypNull/Tubifarry/discussions/138).

deadwax already knows everything about the release you clicked: its MBID, full tracklist with durations, edition tags, year, label. So it does the searching and the matching itself, and all of that context is actually used.

A caveat worth setting expectations on: this won't magically always find the exact remaster. Soulseek folder names are typed by strangers and frequently omit edition text entirely. What it does is *rank* candidates against your real tracklist and show its reasoning, so you can pick with actual information instead of hoping. Edition matching is a weighted signal, never a hard filter — filtering on it would hide perfectly good results.

## Installation

_The full walk-through, with the three folders explained, is in [Getting started](docs/getting-started.md), and every setting is in [Configuration](docs/configuration.md)._

_Note: this runs on **OpenMediaVault**, with **[Komodo](https://komo.do)** managing Docker, so the compose file below is the way to run it — see [below](#installation-openmediavault--komodo) for the parts worth getting right the first time. It's an ordinary compose stack, so anything else that runs one will do._

### Prerequisites:
1. a running [slskd](https://slskd.org) instance reachable from this container, with an API key
2. an email address to give MusicBrainz as a contact (deadwax builds the rest of its user agent itself)
3. docker
4. [Navidrome](https://www.navidrome.org), reading the same music folder deadwax files into, and an account on it of your own (not an admin one): the app shows and plays your library from Navidrome ([the app's guide](docs/player.md)). Searching, getting albums and following downloads work without it

### Environment:
1. either clone the repo: ```git clone https://github.com/real-lizardwizard/deadwax.git``` <br> or just grab the ```docker-compose.example.yml``` file
2. fill in the ```docker-compose.example.yml``` and rename it to just ```docker-compose.yml```. It's short on purpose: the image, the three folders (downloads, music, config) and the port - change the host side of each folder, and the port if you like
3. beside it, if you want one, a ```.env``` - ```.env.example``` renamed, with what you need uncommented (the example reads it only when it's there; that needs Docker Compose 2.24 or newer). It's for ```PUID```/```PGID```, the logins if you turn them on, and slskd's key and Navidrome's password if you'd rather keep them out of deadwax's database
4. start it, open it, and set the rest in **Server settings** (the desktop sidebar's Server settings, or Settings → Manage → Server settings on a phone): slskd's address and API key and MusicBrainz's email under Connections, then Navidrome, then how albums are named under Library. A saved setting applies at once, with no restart

   Every setting can be an environment variable instead, in ```.env``` or a compose ```environment:``` block you add - **[the full list](docs/configuration.md#environment-variables)** has every variable deadwax reads, its default, where it's set in the app and how to give one. A value saved in Server settings beats both, and a line under ```environment:``` beats the same one in ```.env``` (even an empty one - write literal values, never ```${VAR}```). An existing compose file that sets everything goes on working exactly as it did.

   MusicBrainz asks every app to identify itself with a way to contact whoever runs it, and rate limits the ones that don't ([their rules](https://MusicBrainz.org/doc/MusicBrainz_API/Rate_Limiting)). Set `MUSICBRAINZ_EMAIL` to your email address and deadwax does the rest: it sends `deadwax/<version> ( you@example.com )` with the version it's actually running filled in, so there's nothing to keep up to date when you upgrade. If you wrote a `MUSICBRAINZ_USERAGENT` by hand before this existed, it keeps working — its contact is lifted out and used — and Server settings says so.

**`SLSKD_URL` has to be reachable from inside this container**, which is not always the address you type into your browser. If slskd is another container on the same docker network, use its service name and internal port — `http://slskd:5030` — rather than your host's IP and published port. It needs the scheme (`http://`) either way; deadwax says so specifically if it's missing. It can't carry a user name or password, a `?` or a `#`, and **changing it from Server settings takes the API key again**, typed in the same save, so the saved key is never sent to an address it wasn't entered for (nor can the one in compose or `.env` be put back while the address is a new one) - so keep the address and the key together, both in Server settings or both in `.env`.

**The one that trips everyone up:** the `/downloads` mount has to be the *same files* slskd writes its finished downloads to. The image looks for them at `/downloads` (`SLSKD_DOWNLOAD_PATH`), so mount slskd's downloads folder there. If the two containers disagree about that folder, organizing quietly finds nothing. It's the most likely first-run problem by a mile.

`/music` (`LIBRARY_PATH`, which the image also sets) is where organized music goes, and it's also what deadwax reads to look after your library (Needs a look, Library care, the Edit panel). Mounted it somewhere else? Set `LIBRARY_PATH` to that path, in Server settings or the environment.

**Every finished download is moved into the library** - out of slskd's folder, tagged and filed - whenever `SLSKD_DOWNLOAD_PATH` and `LIBRARY_PATH` are both set, which the image does for you. There is no setting for it: there used to be an `ORGANIZE_MODE` (off, dry run, copy or move), and since 2.1.13 it is ignored. An old `ORGANIZE_MODE` line in your compose file or `.env` does nothing now and can be deleted; deadwax says so in its log when it starts. If you had left it at `dry_run`, the default, deadwax now **moves** your downloads into the library from the first one that finishes - check both mounts first. deadwax has to be able to write in slskd's download folders: mount `/downloads` read-write (no `:ro`, which copy was fine with) and run slskd as the same user and group as deadwax (`PUID`/`PGID`), since slskd makes each download's folder as its own user. A download deadwax can't move out is refused before anything moves, says why, and is filed by itself once it can be (at a restart, or within 15 minutes) - don't get it again. Keep `/downloads` and `/music` two separate folders, neither inside the other: while they overlap, nothing is filed.

### Upgrading from jimbrainz

It's the same app under a new name, and 0.7.0 is the first release under it. Point your compose file or Komodo stack at **`ghcr.io/real-lizardwizard/deadwax`** instead of `…/jimbrainz` — nothing redirects the old image name, and it stops getting updates at 0.6.20. Nothing else needs changing:

- **Your database is found where it is.** A `DB_PATH=/config/jimbrainz.db` line keeps working as it is, and if you never set `DB_PATH`, the old `/config/jimbrainz.db` keeps being used until a `deadwax.db` exists. Don't rename the file by hand to "match" — leave it.
- If you had the page open during the upgrade, reload it.

### Upgrading from 1.x

**Your library now comes from Navidrome.** 1.x browsed `LIBRARY_PATH` itself; in 2.0.0 the Library tab, album and artist pages, Home's shelves and the player show what Navidrome lists, and say *Connect Navidrome* until it's set up ([setting it up](docs/player.md#setting-it-up)). Search's MusicBrainz results, Get, Requests, Needs a look and Library care work without it.

`http://<host>:8080/` now opens the app at `/player/` - the old page there retired in 2.0.0, and bookmarks and home-screen icons for it land in the app. The last version with that page is the git tag `last-main-page`. [Getting started](docs/getting-started.md#coming-from-1x) says what carries over.

### Which image tag?

| tag | what it is |
| --- | --- |
| `:latest` | **the current release**, 2.0.0 onward: the app, slskd direct, no Lidarr, and what the settings above describe. |
| `:3.0.0`, `:2.1.0` etc | pinned releases of that same line (0.6.20 and older are under the old `jimbrainz` image name) |
| `:experimental` | `main`, rebuilt on every push. Ahead of `:latest` until the next release is tagged, and moves under you. |
| `:player` | the 2.0.0 pre-releases, no longer updated: move to `:latest` or `:3.0.0`. |
| `:0.2.1` and older | the original Lidarr-based line (git tag `v0.2.1`). Does **not** understand the settings above. |

> **If you were already pulling `:latest` from before 0.3.0, read this.** Up to 0.2.1 that tag was the Lidarr-based version. From **0.3.0 onward it is this slskd-direct rewrite**, which has no Lidarr support at all and takes different settings. Pulling `:latest` will replace one with the other. Pin **`:0.2.1`** if you want the Lidarr version to keep working.

The example compose file points at `:latest`, which moves only when a release is tagged. Pin a version (`:3.0.0`) to hold still for good, or use `:experimental` to follow development as it happens.

### Running
run docker compose from the same folder as your cloned repo / docker-compose file:<br><br>&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`docker-compose up -d`<br><br>this by default starts the container on localhost:8080, or whatever port you configured it to.

A finished download is **moved** into your library straight away - there is no dry run - so get the two mounts right before your first download: the event log names every album it files and where.

## Features (and sorta how they work)

deadwax is one app, at `/player/` (`http://<host>:8080/` opens it too): five tabs - **Home**, **Library**, **Search**, **Requests** and **Settings** - with a music player inside them, laid out for a phone, and for a desktop in a window 1024 pixels wide or more. Everything below is in it, on both.

### Release centered querying
<details>
<summary style="font-style:italic">Everything is a release group, not an artist</summary>
Most tools use Artist objects as the "main" form of adding and storing data, i didnt like this as 99% of the time i dont want ALL the releases of an artist, i usually just want 1-2 albums. deadwax searches release groups, then lets you drill into the exact pressing you want.
</details>

### Search
<details>
<summary style="font-style:italic">One box, your library first, then MusicBrainz</summary>
One box, one list as Apple Music shows it: <em>Top results</em> - the best artist, album or song, yours or not, each saying what it is - then <em>Artists</em>, <em>Albums</em> and <em>Songs</em>, each with yours first and then what you don't have yet (MusicBrainz's), chips to narrow it to one kind in full with <em>More</em> for the next pages, and nothing drawn ever moving under your finger as MusicBrainz's answers arrive. "portishead third" is read as Third by Portishead, "third portishead" too, and an artist's name alone asks MusicBrainz for their studio albums and EPs, said in a line under them. A song of yours plays from it through its album; a MusicBrainz song - every take of one song one row - opens onto the albums it's on (albums first, compilations and live albums behind one line), and its <em>Get</em> gets that album on a pressing with the song.
<br><br>
Everything MusicBrainz has answered before is saved on disk and searched too, under any words, its finds drawn first, as MusicBrainz's own rows would be - search "portishead", open Dummy, and "glory box" later finds Glory Box at once, even with MusicBrainz away.
<br><br>
An artist's name opens their page, with everything they've released, newest first - <em>Studio only</em> on to start with, and <em>Singles &amp; EPs</em> to add those to the list - because a search's fifty best matches are only the fifty most <em>relevant</em>, which for most artists means bootlegs with the actual albums scattered among them. Asking for everything credited to one artist is the only way the list is really theirs, in order. A box on the page searches that artist alone - their albums, singles and EPs by title as you type, and their songs, yours first - so a song of the same name by somebody else never comes back.
<br><br>

![Dance Gavin Dance's albums on their artist page](assets/images/discography.png)

</details>

### The album you don't have, and its pressings
<details>
<summary style="font-style:italic">Before you download a fourth copy of Dummy</summary>
An album you don't have opens laid out like an album you have, on its usual pressing - one with the album's most common tracklist, preferring an official CD or digital release - with a <em>Pressing</em> dropdown: every pressing MusicBrainz knows, each with its status, date, labels, catalogue number and barcode, and a filter for an album of more than 30. Under it, <strong>the tracklist, once</strong> - the one most of its pressings share - and each pressing says only what it changes about it: a bonus track and what it comes after, the song it's missing, a rename, and any track far enough off the usual length to be <em>another version</em> - The Slow Rush has two digital releases whose tracklists are identical apart from "Borderline" running 36 seconds longer, which is a different mix and nothing else would tell you. A second or two of difference is rounding and is ignored.
<br><br>
Every pressing you already have is marked <em>In your library</em>, so the one you don't have yet is the one without. It goes by the MusicBrainz ids in your tags, so it knows the <em>pressing</em>, not just the album: every album deadwax filed or corrected has them. A folder with no ids at all, from a library older than deadwax, can only be matched by artist and album name, so it says <em>maybe in your library</em> - the name can't tell which edition it is. Matching its release in <em>Edit</em> settles it. An album you have has <em>Pressings</em> on its own page, to get the deluxe beside the standard.
<br><br>

![Dummy, an album you don't have, on its 2017 vinyl: the Pressing list open, each pressing saying what it changes about the tracklist twelve of its twenty share](assets/images/search.png)

</details>

### Get, and the sources it ranks
<details>
<summary style="font-style:italic">Scored against the pressing you actually picked, with the reasoning shown</summary>
<strong>Get the album</strong> gets the pressing you chose. Each peer's files get grouped into (user, folder) sources (an album shared one folder per disc, <code>CD 1</code> and <code>CD 2</code>, is one source, and each track is paired with a file from its own disc) and scored on track count, fuzzy title match against the real tracklist, track durations, format/bitrate, availability, and edition/year. Each source is a card with its score as a percentage - <em>70%</em> - and a tap shows <em>why it's a 70% match</em>: the six signals as chips - <em>Track names</em>, <em>Track count</em>, <em>Track lengths</em>, <em>Edition</em>, <em>Format</em>, <em>Availability</em> - each with what it measures written beside it, and the edition words found in the folder's name. Above them are <strong>Lossless</strong>, <strong>24-bit</strong>, <strong>320 kbps</strong> (when that's your quality floor), <strong>Starts now</strong> (a free upload slot) and <strong>Complete albums only</strong>, and the sort - best match, highest quality or size; on a desktop, a <strong>Match details</strong> filter for the least each part of the score may be, and a sample-rate floor. Each floor is judged by the folder's worst file, and a folder whose user's client didn't say is left out rather than guessed at. <em>Search again</em>, at the top and under the list, edits the query.
<br><br>
The speed on a card says where it comes from. Soulseek reports the peer's average upload rate across their whole history, to everyone, so it reads <em>their usual speed</em> - not a prediction of your transfer. Once you've actually downloaded from someone, it reads <em>what you got from them</em> instead - what deadwax measured itself while bytes were moving, with queue time excluded, the one number on the card that was measured rather than claimed. Availability is the lowest of the six signals, a tiebreaker rather than a ranking criterion.
<br><br>
It searches under every name the artist has put records out under, because Soulseek needs every word of a search somewhere in a share's path - so a search for "Ye BULLY" can never find a share filed under <code>Kanye West/</code>. It tries the name on the release, the name the artist goes by now, and any name MusicBrainz marks as one they've stopped using, all at once rather than one after another.
<br><br>
<strong>Get</strong> won't fetch what you already have. On a pressing that's in your library complete it doesn't search Soulseek at all, and says where the album is, how many tracks and in what format; on one that's already downloading in full it names the user it's coming from and how far it has got. A pressing you have only part of is searched as usual, with a note saying which of its tracks you have and whether getting it would fill in that folder or add a separate copy. It's checked on disk each time, and it counts the pressing's tracks, not files. Settings' <em>Pick the best source for me</em> queues the best match itself when one scores 75 or more under your quality floor.
<br><br>
For an album MusicBrainz doesn't have, the iPhone and Mac app's manual search takes an artist and an album as typed, ranks the folders it finds by how closely their names fit them, then by format and availability, and files the one you get by its own tags, never into the folder of a pressing you've matched - <em>Edit → Release</em> matches it later.
<br><br>

![The Sources panel beside Dummy on a desktop, each folder scored against its tracklist, with the six signals behind every score](assets/images/candidates.png)

</details>

### Requests
<details>
<summary style="font-style:italic">slskd only knows "bob is sending you 12 files"</summary>
deadwax keeps the link between a download and the MusicBrainz release that started it, in a small sqlite database. That's what makes tagging possible later, and it's why <strong>Requests</strong> can tell you what an in-flight transfer actually is - with live progress, its place in the user's queue, and a real transfer rate worked out from byte deltas rather than slskd's cumulative average, which only ever creeps upward. A download is there the moment you tap Get, reading <em>starting…</em> while slskd connects to the source, and if slskd can't queue it, the row says why - usually that the source is offline.
<br><br>
One that fails, or that you cancel, can ask the same source again with <em>Same source again</em>, for just the files that didn't arrive, or move to the next source from the list you picked it from, with <em>Another source</em>, skipping any already tried; turn on <code>AUTO_RETRY_PEER</code> and it happens by itself. A download that arrives <strong>damaged</strong> - a FLAC with stray bytes after the end of its music, cut short, or broken inside - is never filed: every FLAC is checked whole before anything moves, one bad song refuses the whole copy, and the download moves to its next source by itself, setting or no setting, saying on its row and in the log what was wrong and how the new source differs - <em>"The copy from glassbeads was damaged (extra data after the end of 3 of 11 songs). Now coming from sofaking, as good a match: same quality, songs and edition."</em> The message shows whatever the people sharing are called, and is said once on a download that has stopped. Cancelling asks first, in the card, never in a pop-up that would hold up the music. A done download opens its album, and plays it from a round play button; Home shows what's arriving.
<br><br>

![Requests: one album coming in, one waiting in a user's queue, one refused with another source a tap away, and one filed](assets/images/downloads.png)

</details>

### Tagging and filing, with editions kept apart
<details>
<summary style="font-style:italic">Two pressings of one album no longer collide</summary>
Files land as <code>{artist}/{album} ({year}) [{edition}]/{NN} - {title}.{ext}</code>, tagged from the MusicBrainz release — including MusicBrainz IDs, so the library stays readable by Picard and beets instead of being a deadwax-only artifact. Track numbers and titles come from the matched tracklist, so they're right even when the peer named everything "Track 04.mp3". It never overwrites an existing file, and it won't file a second copy of an album beside the first: a track the folder already has, in any format, stays in slskd's folder along with that download's sidecars, while a missing one still files, so a second download can finish a partial album. The slskd folder it came from is cleared away afterwards, leftover junk and all — the art and sidecars worth keeping have already moved into the library by then — unless anything is still sitting in it besides art, scans, checksums, rip logs and system clutter: music in any format, or a file it doesn't know, means something in there was never filed, and the folder stays. Re-filing an album that empties its old artist folder takes that folder with it too.
<br><br>
The edition suffix is omitted for ordinary albums, and only appears when there's something to say. That includes <em>alternate performances</em> — an instrumental or acoustic version has the same track titles and numbers as the album it accompanies, so without a marker it would land in that album's folder, every file would be skipped as already-present, and the import would tell you there was nothing to do. The name comes from MusicBrainz's own disambiguation where it has one, then detected edition tags, then the format when it's something other than a plain CD or download — and two genuinely different releases that would still collide get separated by catalogue number. A folder counts as the release its tagged files name most often (untagged files don't count either way), so one untagged file in it - a hidden track, a bonus rip - doesn't let another pressing's download in. A track already there is matched by its number only in a file tagged with that same release; in any other file, by its title. The release's country isn't used unless you turn on <code>COUNTRY_IN_FOLDER</code> (in Server settings too), since nearly every CD is some country's and <code>Dummy (1994) [GB]</code> says nothing you needed.
<br><br>
The year is the <em>album's</em> year, not the pressing's, so a 2011 remaster of a 1975 record files under <code>Wish You Were Here (1975) [Remastered]</code> rather than landing in a different decade from the original. The file still records which pressing it actually is.
<br><br>
The artist folder is the artist's <em>current</em> name, so one artist is one folder however many names their records came out under. Ye's albums are credited "Kanye West" up to 2024 and "Ye" after; they all file under <code>Ye/</code>, with the <code>albumartist</code> tag to match, so players that group on that tag show one artist too. The credit isn't thrown away — each track's <code>artist</code> tag still says what the sleeve says, and the Soulseek search still asks for "Kanye West", because that's what people named their folders. Albums you already have under an old name move with <em>Move albums to …</em> on the artist's page, or when you pick their release again.
<br><br>
The album folder's name can be changed in Server settings with a template — <code>{year} - {album} [{edition}]</code>, say — from <code>{album}</code>, <code>{artist}</code>, <code>{year}</code>, <code>{release_year}</code>, <code>{edition}</code>, <code>{format}</code>, <code>{country}</code> and <code>{catalog}</code>. A token with nothing to say takes its brackets with it, so one template covers an album with an edition and one without, and the settings row previews it on two real albums. The artist folder above it is always the artist. Albums already filed keep their folders until a release is applied to them.
</details>

### The Library and the album page
<details>
<summary style="font-style:italic">Your library from Navidrome, laid out like Apple Music's</summary>
The <strong>Library</strong> is Navidrome's: at its top <em>Playlists</em> - Navidrome's own, made as you, so Amperfy shows the same ones - then <em>Albums</em>, <em>Artists</em> and <em>Songs</em>, each a page of its own, and the 12 albums added most recently with <em>See all</em> under them: your albums in a grid in seven orders - by artist (each artist's albums oldest first), by title, recently added, by year either way, recently played or most played - under headers for each letter, year or month, with an A-Z index down the edge to jump or drag through and a <em>Find</em> field that narrows the page as you type; and <em>Shuffle</em> at the top playing your whole library once through. With logins on they are yours - <em>Your albums</em>, <em>Your artists</em> - and a group headed <em>All music</em> has the whole collection everyone shares (<em>All albums</em>, <em>All artists</em>, <em>All songs</em>); Home's <em>Recently added</em> is the albums you added to your library most recently, as the Library's is.
<br><br>
An album's page has Play and Shuffle, a pin that puts it on Home, its artist a link to their page, an <em>In your library</em> badge, an "Also: …" chip for each other pressing you have and <em>Pressings</em>, and its discs under "Disc 1", "Disc 2" headings, with a disc's own title beside its number where it has one ("Disc 4 · Live at Wembley"). deadwax writes the title (the <code>DISCSUBTITLE</code> tag, which Picard and Navidrome use too) wherever MusicBrainz gives a disc one, and you can set it by hand for the discs it doesn't. Tap its cover to see it full size - zoom, pinch and drag - and at its foot <em>Properties</em> say the album's year against this pressing's ("1994 (this pressing 2014)"), its size, <em>MusicBrainz: View this pressing</em> (a link to musicbrainz.org) and when it was <em>Added</em> - and whether it was downloaded here.
<br><br>
deadwax reads your library off disk with mutagen too - every folder, ones Navidrome doesn't list included - for looking after it. The last scan is saved in deadwax's database, so after the first time it draws at once, says how old it is, and checks the disk for changes underneath. An album deadwax files from a download turns up on its own once Navidrome has scanned it. If you change files with another program, use <em>Rescan</em> in Library care.
<br><br>

![Wish You Were Here's two-disc Experience Edition, its discs headed "2011 Remaster" and "Unreleased Tracks"](assets/images/library.png)

</details>

### Edit: fixing things that landed wrong
<details>
<summary style="font-style:italic">Pick the release an album really is, and write it back</summary>
An album's page has <strong>Edit</strong> (for the admin - everyone, with logins off), which opens the <em>Edit album</em> panel beside the page on a desktop, or a sheet over it on a phone: <em>Release</em>, <em>Tags</em>, <em>Artwork</em>, <em>Lyrics</em> and <em>Delete</em>. <em>Release</em> is Picard-shaped, but small: it searches MusicBrainz straight away; the release your files are already tagged with sorts first and is marked <code>current</code>, so you can see what it currently matches instead of hunting for it. Pick a release and it fills in the fields, or type them yourself — artist, album, year, original year, and the edition name that names the folder. So if MusicBrainz says "remixed by john" and you'd rather the folder just said <code>[REMIX]</code>, type that.
<br><br>
Nothing is written until you press apply, and the preview showing what would change is produced by the same code that does the writing — so it can't drift into lying about it. When an apply changes both the tags and the folder, it writes the tags first and renames afterwards, because Navidrome loses an album's plays, ratings and favourites when both change at once: deadwax asks Navidrome, and renames as soon as Navidrome has scanned the new tags — usually a few seconds. If no scan comes within 90 seconds, or Navidrome can't be reached at all, it leaves the folder where it is and says so, rather than renaming blind. Apply again once Navidrome has caught up. It can also pull the release's cover into the folder, with the incoming art shown next to the one you already have: compare the two <em>at full size</em>, side by side, with their real pixel dimensions and the larger one marked, each zooming and moving on its own. Replacing yours saves the new one as <code>cover.jpg</code> (or <code>cover.png</code>, <code>.gif</code> or <code>.webp</code>, for a full-size original that isn't a JPEG) and then deletes the cover file it replaces - one named as a cover, like <code>folder.jpg</code> or <code>Cover.png</code> - so the new one is the one that shows; one with the very name it's saved under is simply overwritten, and there's no undo, so compare first. Only that one file goes, and never a folder's lone <code>scan001.jpg</code>, a link, or a picture in a folder with no music of its own: another <code>cover.*</code> that would still be shown first (a <code>cover.jpeg</code> beside the new <code>cover.jpg</code>) is left, and deadwax says so.
<br><br>
Multi-disc releases are tagged per disc, the way MusicBrainz and every player number them: disc 2 starts at track 1 of disc 2 rather than carrying on from disc 1. Single-disc albums aren't given a disc number at all, so an album that's already right still reads "nothing to change". An album kept one folder per disc — <code>Album (Disc 1)</code>, <code>Album (Disc 2)</code> — is flagged, and applying the release to each folder puts the discs back together in one, but only once it's certain they're the same release and different discs. Covers are saved at 500 × 500 unless you choose otherwise: <strong>Cover art</strong> in Server settings offers 250, 500, 1200 or <em>full size</em>, which is the original upload.
<br><br>
Tags record <strong>who</strong> as well as what: <code>musicbrainz_albumartistid</code> and <code>musicbrainz_artistid</code> go in alongside the release ids, and a track credited to somebody else — a split, a compilation, a guest spot — keeps its own artist, with credits read the way MusicBrainz writes them: "A / B", "A & B", "A feat. B".
<br><br>

![Needs a look with a stranger's rip of Portishead's Third, and the Edit album panel's Release tab on it: not matched to MusicBrainz, the folder's name not matching the tags, no original year, no cover - and Third's pressings on MusicBrainz, the first picked, with what applying it would change](assets/images/editor.png)

</details>

### Editing tags by hand
<details>
<summary style="font-style:italic">One track, or a whole selection at once</summary>
For everything a release can't fix — a genre MusicBrainz doesn't carry, a composer credit, the one track that ended up on the wrong disc. Select tracks in <em>Edit → Tags</em> (Shift selects a run on a desktop), then <strong>Edit N tracks…</strong>; with nothing selected it edits every track in the album, and a track's own page edits just that one.
<br><br>
It covers title, artist, album, album artist, track and disc number, disc title, year, original year, genre and composer. A field where the tracks disagree says so and starts empty, and <em>left alone it keeps each track's own value</em> — only the fields you actually change are written. Empty a field to remove that tag. The preview lists every change, file by file, before anything is written, and it comes from the same code that does the writing. If any part of an edit is invalid, the whole thing is refused rather than half-applied. It's tags only: no file is renamed.
<br><br>
A track's name opens what's inside it: every field deadwax reads, the pictures embedded in the file, its lyrics and every tag it carries.
</details>

### Needs a look, and Library care
<details>
<summary style="font-style:italic">What's wrong with each album, and the runs that fix a whole library</summary>
<strong>Needs a look</strong> lists the albums whose tags, folder or cover need fixing, the ones Navidrome doesn't list (<strong>Not in Navidrome</strong>, checked against Navidrome's albums by release id, or by name for an untagged rip) and the new downloads nobody has looked at, with a chip for each kind of issue (<em>Not matched to MusicBrainz</em>, <em>Folder name doesn't match the tags</em>…, each explained in a sentence) - among them a download whose FLAC files look like something else: an MP3 saved as FLAC (<em>Looks Like a Lossy Copy</em>), 16-bit padded out to 24 (<em>24-Bit in Name Only</em>) or a CD rip stretched to hi-res (<em>Looks Upsampled</em>), told from where its sound stops just after it's filed (or, for what you already had, by Library care's <em>Check for fake FLACs</em>), with what was measured said in its row - a likelihood, never proof, and nothing is held back or changed (<a href="docs/library.md#flac-files-that-arent-what-they-say">how, and what it can't catch</a>) - and, last, <strong>Marked fine</strong>, for the albums you marked <em>It's fine as it is</em> (undone with <em>Ask about it again</em>), so no folder on disk is ever out of reach. Tapping one opens the same Edit panel on it, which then steps through the list (<em>3 of 17</em>, Next) while the rows stay put, each saying Fixed, Marked fine or Deleted as you go. <strong>Refresh</strong>, in the page's bar, reads the list again when you ask. An album's own <em>Get cover</em>, <em>Get CD art</em> and <em>Get lyrics</em> say what came of them in a line under the button, and Library care's runs say what they did in sentences, with <em>Stop after this album</em> while they go.
<br><br>
<strong>Library care</strong> has <em>Rescan</em>, and <em>Get covers · N</em>, <em>Get CD art · N</em> and <em>Get lyrics · N</em>: runs over every album missing one, one album at a time, stoppable, narrowed by a few typed words if you like. <em>Check for fake FLACs · N</em> runs the same way over the FLAC albums not checked yet - it only reads them - and then lists what it found with the evidence for each: the flagged albums, the borderline ones, an odd song, and what couldn't be read. Each opens in the Edit panel.
<br><br>
An album raised as a fake FLAC has <strong>Find another copy</strong> - in its row in Needs a look, on its chip's line in the Edit panel and in Library care's flagged list. It searches Soulseek for the same pressing from somebody else (FLAC only; the person your copy came from, and anyone whose copy was refused before, are listed last with their Get off), asks once before anything is fetched, and checks the copy that comes where slskd put it. Only a copy in which every song was checked and nothing was found replaces yours: its songs take your songs' places under their file names, with their tags and pictures, and <em>your old songs are deleted - there is no undo</em>. A copy that fails is refused and the next source asked, three at most; anything doubtful waits in Requests for <em>Replace anyway</em>, <em>Try another source</em> or <em>Keep what I have</em>. The check is a likelihood, never proof, so try it on albums you know first (<a href="docs/library.md#find-another-copy">how it works, and what is kept</a>).
</details>

### Artist pages, with pictures

An artist's page has their picture, a <em>Pin</em>, Play and Shuffle over every album of theirs you have, a short description of them as Apple Music has one - with a Last.fm key, Last.fm's own words first (credited <em>More on Last.fm</em>), else the opening of their English Wikipedia article, found through MusicBrainz and Wikidata and credited <em>From Wikipedia</em>, else Navidrome's own (Deezer's or Last.fm's); without one, Navidrome's first, then Wikipedia's; three lines with <em>More</em> - and Wikidata's one line under their name (<em>English band</em>), their albums as MusicBrainz lists them - every one, newest first, with what you have marked and a Get on the rest (a renamed artist's albums under both names together) - and under them what your library holds of them, and who MusicBrainz says they are: their other names, where they're from, how long they've been going, what MusicBrainz tags them as, the line-up with instruments, and their official site and socials named after where they actually go (two of a kind say which is which: <em>Official site · portishead.co.uk</em>, and <em>(archived)</em> for one the Wayback Machine kept).

An album's page, and an album you don't have, carry the same kind of description of the album under its hero, headed by Wikidata's one line (<em>1994 studio album by Portishead</em>) ([descriptions](docs/player.md#descriptions)).

Their own pictures: **MusicBrainz has none** — the Cover Art Archive is for releases, and what musicbrainz.org shows on an artist page is a Wikimedia Commons photo reached through Wikidata. deadwax uses that too, and adds <strong>fanart.tv</strong> and <strong>TheAudioDB</strong> if you give either a key in Server settings — between them they have the banners, logos, backgrounds and wide shots an artist page is actually made of. fanart.tv's artwork is voted on by the people using it, so deadwax offers the most-liked of each kind first; its key is issued per application rather than per person, so you register your own at fanart.tv. <em>Artist images…</em> shows every candidate each source offered, so you choose which belongs at the top of the page, and they're written into the artist's folder, so <em>other things read them too</em>:

| what | file | who reads it |
| --- | --- | --- |
| square image | `artist.jpg` | **Navidrome, with no configuration at all** — its `ArtistArtPriority` already looks for `artist.*`. Kodi and Jellyfin too |
| banner | `banner.jpg` | Kodi, Jellyfin |
| logo | `logo.png` | Jellyfin; Kodi reads it as clearlogo |
| background | `fanart.jpg` | Kodi's fanart, and one of Jellyfin's backdrop names — one file serves both. The artist page uses it too |
| wide image | `landscape.jpg` | Kodi's landscape, Jellyfin's thumb |
| clear art | `clearart.png` | Kodi |

Finding the right artist copes with them having **renamed**, which is commoner than it sounds. MusicBrainz keeps one current name per artist and every previous one as an alias, while each release keeps the name it was *credited* under — so Ye's albums are credited Kanye West, your folder is called Kanye West, and MusicBrainz's artist is called Ye. deadwax searches aliases as well as current names, and compares them ignoring how a name happened to be typed, so `Motorhead` finds Motörhead and a plain hyphen finds JAŸ‐Z. The page says "Now: Ye" when MusicBrainz calls them something other than your folder does, and <em>Move albums to …</em> moves the old name's albums under the new one. Two artists genuinely sharing a name are refused rather than guessed at — that's what <em>Which artist is this?</em> is for.

![Pink Floyd's artist page: what MusicBrainz says about them, and their albums from MusicBrainz, with Get on the ones not in the library](assets/images/artist.png)

### CD art, and the pictures inside your files
<details>
<summary style="font-style:italic">Why a song can show a different picture from its album, and what to do about it</summary>
Players don't always show a song with its album's cover. Navidrome (and so Amperfy, and every other Subsonic app on top of it) shows a song's <strong>own embedded picture</strong> when its file has one, and otherwise the <strong>disc's</strong> picture when the song has a disc number — which it looks for as a <code>disc*</code> or <code>cd*</code> image beside the tracks. Files off Soulseek often carry a picture somebody else embedded, and downloads often come with a <code>cd.jpg</code> scan, so a song can end up showing another edition's sleeve or a photo of the CD. A track's <strong>Pictures in this file</strong> lists each one with its type (front cover, the disc itself, back cover…), its real size, and a tap to see it full size.
<br><br>
<strong>Get CD art</strong> (<em>Edit → Artwork</em>, or Library care's <em>Get CD art · N</em> for every album missing it) puts a proper picture of the disc in that slot, as <code>disc.jpg</code> beside the tracks — or <code>disc1.jpg</code>, <code>disc2.jpg</code> for each disc of a set, which is how Navidrome matches them to their disc. It comes from the Cover Art Archive's pictures of the disc for the <em>exact release</em> the album is tagged with, then from fanart.tv's disc art if you've given it a key. A <code>disc.*</code> file sits ahead of a download's <code>cd.jpg</code> in every player's order, so the scan stops being what shows without being deleted, and it never replaces CD art that's already there. It's the face of the record on the player's turntable, too.
<br><br>
If you'd rather songs always showed the album's cover in Navidrome, that's two of <em>its</em> settings: <code>ND_ENABLEMEDIAFILECOVERART=false</code> and <code>ND_DISCARTPRIORITY=cover.*, folder.*, front.*, embedded</code>.
</details>

### Lyrics
<details>
<summary style="font-style:italic">Synced where they exist, saved where your player looks</summary>
Lyrics come from <a href="https://lrclib.net">LRCLIB</a> — free, no key, and the one source with <em>time-synced</em> lyrics for a large part of what people actually listen to. Each track's are saved as a <code>.lrc</code> file with the track's own name, right beside it: <code>07 - Roads.flac</code> gets <code>07 - Roads.lrc</code>. Navidrome reads those with no configuration at all (<code>.lrc</code> is in its default <code>LyricsPriority</code>), and Jellyfin and Kodi read them too. The audio files themselves aren't touched.
<br><br>
They're fetched three ways. <strong>As an album is filed</strong> from a download, in the background so it never holds anything up — <code>FETCH_LYRICS=off</code>, or Server settings, turns that off. <strong>Get lyrics</strong> in <em>Edit → Lyrics</em> fetches whatever tracks are still without. And Library care's <strong>Get lyrics · N</strong> runs over every album that has none at all, one album at a time, stoppable, like Get covers. A track's page shows its lyrics, with the time beside each line when they're synced. So does Now Playing, as the song plays: <strong>Lyrics</strong> beside Up Next shows them in the cover's place — the line being sung lit and kept in view, a tap on any line playing from there — and on a desktop the player bar's <strong>Lyrics</strong> opens them beside the page. The iPhone app has them too, the same way on its Now Playing — and keeps a downloaded song's with it, so they show offline (<a href="docs/ios.md#lyrics">the iPhone app's guide</a>).
<br><br>
<strong>If lines land a beat late</strong> in your player (deadwax's own Now Playing included) — the line just sung still lit up on a fast song — that's LRCLIB's timings: they're tapped along by people and tend to trail the singing by a fraction of a second. <code>LYRICS_LEAD_MS</code> in Server settings moves every line earlier by that many milliseconds as it's written (300 is a good start), and <strong>Re-time saved lyrics</strong> beside it moves the ones already on disk. It changes the timestamps themselves rather than adding an offset tag, because some players (Amperfy among them) read that tag and ignore it. Re-timing only touches files that are still exactly LRCLIB's lyrics, so it's safe to run again, or after changing the lead.
<br><br>
It's matched on the track's title, artist, album and <em>length</em>, and the length is what keeps it honest: a result more than two seconds out is a different recording — a live take, an edit — and its timings would be wrong. One only a little out gives you its <em>words</em> without its timings. A <code>.lrc</code> already there is never replaced, and an instrumental gets nothing written — an invented "instrumental" line would be a lyric nobody sang.
<br><br>

![A synced lyric sheet for Roads, with the time beside each line](assets/images/lyrics.png)

</details>

### Deleting albums
<details>
<summary style="font-style:italic">With a confirmation that actually tells you what's about to go</summary>
<em>Edit → Delete</em>. The confirmation names the folder, the track count, the size, and any files in there that are neither audio nor artwork — a rip log or a cue sheet might be the only copy, so those get listed individually.
<br><br>
It's permanent, there's no undo, and it says so. It refuses anything that isn't an album inside your library, including artist folders, so it can't take a whole discography by accident.
</details>

### Server settings and the log
<details>
<summary style="font-style:italic">A straight answer about the container's configuration</summary>
Split into three pages — Library, Downloads and Connections — and a page says when it holds an unsaved change or a setting that needs attention, so neither can hide behind one you aren't looking at. One save button covers every page. Your own choices - what Get does, the quality floor, Format and whether cancelling asks first - are in Settings, under Getting albums, kept on deadwax so they follow you between devices.
<br><br>
Most of the container's configuration is <strong>editable</strong>. Changing a setting stores an override in deadwax's own database and applies it <em>without a restart</em> — it does not write to your <code>.env</code>, because editing that from inside the container wouldn't affect the running process anyway. An override wins over the environment (the alternative would mean your edit silently reverting on the next restart), the row says so, and one click reverts it. A few are shown but locked, each saying why: <code>DB_PATH</code> is the database the overrides live in, and the three logins settings (<code>AUTH_MODE</code>, <code>DEADWAX_SECRET_KEY</code>, <code>DEADWAX_ADMIN_PASSWORD</code>) are the environment's alone, so a wrong one saved here can't lock everyone out. <code>PUID</code>/<code>PGID</code> (applied before Python even starts) and <code>TRUSTED_ORIGINS</code> (it guards this page's own save) aren't shown at all: they're environment only (<a href="docs/configuration.md#environment-variables">the full list</a> says which are).
<br><br>
For every setting: the value this container <em>actually received</em>, <strong>which file supplied it</strong> (your compose <code>environment:</code> block or <code>.env</code> — indistinguishable from the value alone, and always the first question when something's wrong), and what is broken about it if anything. It resolves the paths rather than trusting them: <code>SLSKD_DOWNLOAD_PATH</code> pointing at a path that exists on the <em>host</em> but not inside the container is the most common first-run failure by a wide margin, and it is invisible from the value. It also answers "why did nothing get filed" once, in a sentence, with every reason listed. API keys and the Navidrome password are never sent to the browser at all.
<br><br>
The <strong>Event log</strong> is deadwax's log - searches, queueing, filing, and anything that went wrong, in slskd's or MusicBrainz's own words - the last 500 lines since deadwax started and then live, as text.
<br><br>

![Server settings' Connections page, saying where each setting came from and never showing a key](assets/images/settings.png)

</details>

### The player
<details>
<summary style="font-style:italic">Your library from Navidrome, on your home screen, without the App Store</summary>
Open <code>/player/</code> on your iPhone in Safari, tap Share, then <strong>Add to Home Screen</strong>, and deadwax opens full screen like an app. <strong>Home</strong> has what's arriving, only while something is; the albums and artists you've pinned, with <em>Edit</em> to reorder and unpin them; the albums you played most recently (yours with logins on, All music's included); the albums of your library that came into the collection most recently; and what you haven't played in a while. <strong>Settings</strong> has how Get works for you, the playback settings, whether deadwax can reach MusicBrainz, slskd and Navidrome (for whoever runs deadwax: an admin, or someone given Settings and the log), and the version (and, for an admin, whether logins are on) - with logins on, your name at its top and an <em>Account</em> section with <em>Change password</em> for your own Navidrome password (this device stays signed in, your others sign in again) and <em>Sign out</em> - and, for the admin, <em>Manage</em>: Needs a look, Library care, People (Navidrome's accounts, with logins on), Server settings and the Event log. Each tab keeps its own pages, as an iPhone app's do. It's set in Noto Sans, with the big titles in Noto Sans SemiCondensed and track numbers and times in Noto Sans Mono, all three served by deadwax itself, so nothing is fetched from the internet.
<br><br>
A mini player sits above the tabs, and a full now-playing screen opens from any tab and drags down to close - and close the app and open it again, on the same phone or a computer, and what was playing is back, paused where it stopped, Up Next with it (and a deadwax left open and paused on the computer shows what your phone is playing as the phone saves it, without a click), kept as your play queue in Navidrome. <strong>Shuffle</strong> and <strong>Repeat</strong> (all, or one) sit either side of its previous, play and next, and its <strong>Up Next</strong> shows what plays next - and, scrolled up, every song you've played, kept by deadwax for each person and going back as far as you scroll: tap one to go back to it, and everything played since moves back down into Up Next, in order, to play again from there - with the same two under the song playing, and every song's and every album's <strong>•••</strong> has <em>Play Next</em>, <em>Play Last</em> and <em>Add to a playlist…</em>. It keeps playing in the background, with the song, its cover, previous/next and a scrubber on the lock screen and in Control Center, and an AirPlay button when there's a speaker to send to. <strong>Info</strong>, from the now-playing screen's <strong>•••</strong>, has the song, its album and its artist, and <strong>Sound</strong> - the format, Gapless and what volume matching did (<em>Album volume matching, 3.6 dB quieter</em>) - in plain words; an admin has <strong>Debug</strong> too, with the numbers, and the album's folder on the server. A song that won't load is asked for once more and then skipped, with a note saying so, so one bad file or a dropped connection doesn't stop an album playing in your pocket. When something fails, the app says what happened and what you can do - try again, or tell whoever runs deadwax - never an exception, an address or a setting's name; an admin, or anyone given Settings and the log, sees those too, in a smaller line under it.
<br><br>
It has a second look, a <strong>turntable</strong>: the album's CD art on a record turning at 33⅓, or a black record with the cover as its label, and an arm that moves in towards the middle as the song plays. Turn the record to move through the song, 1.8 seconds a turn as real vinyl, backwards too - and, for a FLAC song, hear it as you turn it, faster, slower and backwards, silent while your finger rests, about an eighth of a second behind your finger (the first turn of any other song says that only FLAC songs make the record's sound); flick it and it keeps turning, coasting to a stop or, if the song was playing, brought back to speed by the motor. Drag the arm to jump anywhere; tap the record to pause, and the sound winds down with the record. Beside the platter a <strong>speed fader</strong>, as a deck's pitch control, plays the song from 0.25x to 2x with its pitch moving with it. At 1x nothing about playback is touched, and the record's sound is a separate stretch of the song deadwax cuts for it, so the song itself plays exactly as it always does. A <strong>test bench</strong> at <code>/player/lab/</code> turns the real turntable over test tones, or a song from your library, beside a perfect turntable turned the same way (<a href="docs/player.md#testing-the-turntable">the guide</a>).
<br><br>
<strong>Normalization</strong> brings every FLAC song to one loudness by deadwax itself (measured as ReplayGain 2.0 measures it, to -18 LUFS, never clipped, in 24-bit copies; nothing written to your files): an album you play kept at one level for the whole album, anything else levelled song by song, by default - or by song, by album, or <em>Off</em>, which is bit for bit what deadwax sends otherwise. Safari doesn't come in where it's asked in a FLAC whose loudness changes through the song, but it lands exactly in an MP4 holding the same FLAC audio, so Safari, and every browser on an iPhone, gets its FLAC songs repackaged that way: bit for bit the same audio, nothing transcoded, the library untouched. It's kept, up to 1 GB (<code>PLAYER_CACHE_MB</code>), in the container's temporary space, or on a fast disk of your choosing with <code>PLAYER_CACHE_PATH</code>. <a href="docs/player.md#seeking-and-where-safari-lands">The guide</a> has the measurements.
<br><br>
<strong>Gapless:</strong> with <strong>Gapless</strong> ticked in Settings, FLAC songs played one after another are joined into <strong>one stream</strong> on a single audio player, each song starting on the exact sample where the one before ends, so there's nothing to hear between them, locked or not. A 24/192 album joins the stream too: <strong>Maximum quality</strong> is set by default to <strong>Up to 48 kHz</strong>, which has deadwax resample FLAC songs above 48 kHz to 48 kHz (or 44.1 kHz), still lossless 24-bit FLAC - an iPhone plays at most 48 kHz anyway. <a href="docs/player.md#gapless-playback">The guide</a> has the rest.
<br><br>
It plays from <strong>Navidrome</strong>, and its library is Navidrome's, so deadwax needs one: set <code>NAVIDROME_URL</code>, <code>NAVIDROME_USER</code> and <code>NAVIDROME_PASSWORD</code> in Server settings (Connections), or in compose or <code>.env</code> - or from the app itself, a phone included: its <em>Set up Navidrome</em> opens Server settings at Connections. Use an account of your own; it doesn't need to be an admin. The login stays in deadwax, which passes the player's requests on, so the phone never sees your Navidrome password and only ever needs to reach deadwax. It's a short, fixed list of requests rather than a pass-through, so reaching deadwax never means reaching the rest of Navidrome. Plays are reported to Navidrome the way any Subsonic app reports them, so play counts and Last.fm or ListenBrainz scrobbling carry on working.
<br><br>
<strong>What it can't do</strong>, because it's a web page and not an App Store app: no CarPlay, no offline downloads, and no Siri. Playing with the phone locked, and moving to the next song there, have been seen working on a real iPhone. To use it away from home, reach deadwax over a VPN such as WireGuard or Tailscale rather than an open port. Everything else is in <a href="docs/player.md">the app's guide</a>.
<br><br>

<p>
<img src="assets/images/mobile.png" width="300" alt="Search on a phone: Top results, then artists, albums and songs, yours first">
&nbsp;&nbsp;
<img src="assets/images/mobile-library.png" width="300" alt="An album's page on a phone: its cover, Play and Shuffle, and its songs">
</p>

</details>

### An iPhone app, on the way
<details>
<summary style="font-style:italic">Native, for offline, seamless joins and a start never lost on AirPods</summary>
A native iPhone app is being built in phases, with its own audio engine: each song decoded on the phone at its own rate, the next one joined on the very next sample, and downloads to play offline. It's built on a Mac and installed with a free Apple account, which means installing it again each week with one command, <code>ios/scripts/install.sh</code>. <strong>Phases 1 to 8 are being built</strong> on the <code>ios</code> branch: your library as a grid or a list, album pages, the Queue (the web app's Up Next) with Play Next and Play Last, Now Playing with Shuffle, Repeat and AirPlay, normalization done on the phone (deadwax 2.1.1 or later, for now the <code>:experimental</code> image), the lock screen, plays counted, and picking up where you left off on the web app, and back; albums and songs downloaded to play offline, and your library downloaded by itself; lyrics on Now Playing, the line being sung lit as the web app lights it (deadwax 2.1.5 or later); the EQ, the turntable and play history; and (app 0.10) the Library as the web app has it - your playlists played, made, edited and downloaded, a switch between Albums, Playlists and Artists (and Songs as a fourth page with logins off; with logins on, every song is under All music > All songs) with a pull down that plays one random album, shown to you first (Shuffle is in the •••), artists and their pages (their albums you don't have yet listed among yours, from MusicBrainz), and every song, a page at a time; and (app 0.11) Search as the web app's - your library and MusicBrainz in one list, Top results first, a song playing from its tap, the albums, artists and songs you don't have yet opening their pages (an album's pressings and tracklists, an artist's albums), what deadwax has saved of MusicBrainz's answers drawn with your library at once, and More from MusicBrainz a page at a time; and Requests as the web app's - every download you asked for, wherever you asked, under Downloading, Waiting, Needs attention and Done, cancelled, tried again from another source and cleared on the phone, a finished album opened or played from its row, and the tab's badge counting what's on its way; and Get - an album you don't have got from its page, what deadwax already has of the pressing said under the button, the sources Soulseek has for it in a sheet with why each scored what it did, and the one you pick in Requests from your tap; and (app 0.12) a download somebody else asked for joined, a pressing in the collection added to your library, Pick the best source for me, and When I tap Get, Quality floor and Format chosen on the phone, kept for you on deadwax as the web app keeps them; and (app 0.13) Manage, the tools for looking after deadwax that you may use - editing an album, Needs a look, Library care, People, Server settings and the event log - and Change password, each at first opened in the web app in Safari; its You tab is Settings now, laid out in pages like the iPhone's own Settings, each choice a menu; and Phase 8, bringing those tools into the app one at a time, begun with Edit album - an album's folder, what's wrong with it, and the release it's matched to, chosen from MusicBrainz's pressings and applied on the phone, the preview of every change before it; then its tags, each track's file and everything in it, edited on one track or many at once with what would change shown first; then its artwork and lyrics, the cover and CD art shown and got, and lyrics got from LRCLIB; then deleting the album, what goes in the folder and whose libraries it's in shown first, and the phone asking once more before it goes; then the artist tools on an artist's page - Artist images, Which artist is this? and Move albums to their name now; then Needs a look, the review queue, with how many albums need a look beside it in Settings > Manage, each album opened in Edit album and worked through with Skip and Next album; then Library care - Rescan, and covers, CD art and lyrics fetched for every album missing one, one album at a time from the phone (the screen kept on while the page shows, a run stopped after its album if the app goes to the background, and Start carrying on), with In nobody's library for an admin; then Server settings - whether deadwax reaches MusicBrainz, slskd and Navidrome, and every setting of the server's, a group to a page and saved together from any of them, with Re-time saved lyrics and MusicBrainz's saved answers - and the Library's Set up Navidrome opening its Connections page over the Library; then the event log, the lines deadwax kept and each new one as it's logged, newest first, live only while the page shows; then Change password, your own Navidrome password changed on the phone, the phone staying signed in under the new sign-in deadwax gives it while your other devices sign in again; then People, Navidrome's accounts looked after on the phone - unlocked with your own Navidrome password, a person added, their password reset, made an admin or not, or removed with their name typed first, each person's permissions ticked and saved, and Forget for what deadwax still keeps for someone gone from Navidrome; and last, no way out to the web app left anywhere in the app, its only links out being to MusicBrainz, AutoEq on GitHub and the Sharing deadwax guide. Nothing of it has been seen on an iPhone yet. The same app runs on a Mac with Apple silicon too (macOS 14 or later), with a sidebar, a player bar and a side panel of tabs - Queue, Lyrics, Info and EQ - in a window that resizes freely, installed with <code>ios/scripts/install-mac.sh</code> into your own <code>~/Applications</code> - signed with no provisioning profile, so it never runs out (<a href="docs/ios.md#the-mac-app">the Mac app</a>). <a href="docs/ios.md">The iPhone app's guide</a> has the steps. The app talks only to deadwax, so deadwax 2.1.24 passes on the Cover Art Archive's covers of albums you don't have yet, for Search: it fetches each front cover the first time it's asked for and keeps it (up to 128 MB, beside the player's cache). Nothing you see changes, and the web app still loads those covers from the Archive itself. In the same way, deadwax 2.1.32 passes on the pictures <strong>Artist images…</strong> offers, for the app's own Artist images. They're on Wikimedia Commons, TheAudioDB and fanart.tv, and deadwax fetches each from those sites' picture addresses alone, only for someone who can Edit albums, and keeps none of them. Nothing you see in the web app changes. deadwax 3.0.1 can give <strong>a playlist of yours a picture of your own</strong> too, from the iPhone and Mac apps - the <strong>Picture</strong> box at the top of a playlist's Edit (the web app doesn't offer it): a JPEG, a PNG, a WebP or a GIF under 10 MB, kept in Navidrome (0.61 or later) as the playlist is, so every app that shows the playlist shows it. Navidrome lets only you change it, with a key your password gets - so with logins on, deadwax now asks Navidrome for that key as you sign in and keeps it, encrypted, only while you're signed in somewhere (<a href="docs/configuration.md#logins-environment-only">what it keeps, and when it's deleted</a>); with none kept, the app asks for your password once. And deadwax 2.1.81 takes <strong>a picture of your own as an album's cover</strong>, from the iPhone and Mac apps' Edit album → Artwork → <strong>Choose a Picture…</strong> (or a picture dropped on the cover, on the Mac), which turn a HEIC or any other kind of picture into a JPEG or a PNG first and never send a location (the web app doesn't offer it): a JPEG or a PNG of up to 25 MB, told by the picture itself rather than its name, saved into the album's folder as <code>cover.jpg</code> or <code>cover.png</code> exactly as it was sent - nothing is resized or re-encoded, and nothing else about the album changes. With a cover already there it's saved only when a replace is asked for, and the old cover file is then deleted, with no undo, as when a pressing's cover replaces yours. It's for someone who can Edit albums. <a href="docs/library.md#a-picture-of-your-own">The library's guide</a> has the rest. And deadwax 3.0.6 can say what each album's files are - their format, their bit depth, sampling rate and bit rate (every kind of file's since 3.0.7, which is what tells an AAC from an ALAC) and their size together - for a Format, a Quality and a Size column in the Mac app's Albums list to come. Nothing you see changes yet: no app asks for it, and the web app doesn't show it.
</details>

### AutoEq's corrections, for the iPhone app's EQ
<details>
<summary style="font-style:italic">Your headphones' correction, looked up by deadwax</summary>
The iPhone app's EQ, being built on the <code>ios</code> branch, can start from a correction for your headphones made by <a href="https://github.com/jaakkopasanen/AutoEq">AutoEq</a> (Jaakko Pasanen's project, MIT-licensed) from measurements by oratory1990, crinacle and AutoEq's other sources. deadwax 2.1.7 does the looking up for it, so the phone only ever talks to deadwax: it searches AutoEq's list - 8,850 corrections as this is written - by name ("hd650" and "HD 650" both find the Sennheiser), one row per headphone with its measurers in a fixed order (oratory1990's first, then crinacle's) and the others under it, and fetches one correction when you pick it - one at a time, for the person listening, never the set. <strong>The server needs to reach <code>api.github.com</code> and <code>raw.githubusercontent.com</code></strong>: deadwax fetches AutoEq's list from GitHub the first time someone searches it and again once a week after that when someone does, and keeps the list, and each correction once fetched (until AutoEq's list changes), in its database. If it can't, the app says <em>deadwax can't reach AutoEq just now</em> - <a href="docs/troubleshooting.md#autoeq-cant-be-reached">troubleshooting</a> has what to do.
</details>

### Last.fm, for the iPhone app's artist pages
<details>
<summary style="font-style:italic">Top songs, listeners, similar artists and radio, from a key of your own</summary>
The iPhone and Mac app's artist pages are getting an artist's listeners, their ten most popular songs, similar artists and radio from similar songs, all from <a href="https://www.last.fm">Last.fm</a>, with Last.fm's descriptions first on the web. They need a Last.fm <strong>API key</strong> of your own, free at <a href="https://www.last.fm/api/account/create">last.fm/api/account/create</a> - only the API key, not the shared secret - set as <code>LASTFM_API_KEY</code> in Server settings → Connections. deadwax does all the asking, so the phone never talks to Last.fm, and keeps its answers in its database, asking again after a week (and keeps none once the key is removed). <strong>deadwax 2.1.36 takes the key and checks it, 2.1.41 answers the app's artist pages with an artist's listeners and ten most popular songs</strong> - in Last.fm's own order, by how many people have played each, over all time (the only range its API has) - which the app draws from its next version, <strong>2.1.42 makes Last.fm's words the first of the artist and album descriptions</strong> on the web app's pages (then Wikipedia's, then Navidrome's - <a href="docs/player.md#descriptions">descriptions</a>), <strong>and 2.1.43 adds an artist's similar artists and their top albums on Last.fm</strong> to the app's artist pages' answer - up to 30 similar artists in Last.fm's order (the artist themselves and Various Artists left out), and up to 50 of their albums, each with its plays on Last.fm (or its listeners, where Last.fm gives no plays) - which the app draws from a later version, <strong>and 2.1.44 adds radio</strong>: from a song, the songs of your library (or the store, as the Library's switch says) that Last.fm calls similar to it - up to 100 of Last.fm's similar songs, each matched by its title and its artist, so another band's cover never stands in for it, and with fewer than 25 of them in your library, two each of Last.fm's similar artists' songs, until there are 25 - never the song itself or another copy of it, one copy of each song, no more than four by one artist, each next song by another artist whenever one is left to take, in the same order all day (a day by UTC, not your local one) - for the app's Start Radio and Autoplay, from a later version. Nothing else on the web app's pages changes. Without a key, nothing of Last.fm's shows and nothing else changes. <a href="docs/troubleshooting.md#settings-says-lastfm-refused-the-key">Troubleshooting</a> has what to do if Last.fm refuses the key, and <a href="docs/troubleshooting.md#radio-from-a-song-has-no-songs-or-says-the-library-is-too-big">why a radio can have no songs</a>.
</details>

### Song credits, for the iPhone app's Info
<details>
<summary style="font-style:italic">Who played what on each song, from MusicBrainz</summary>
The iPhone and Mac app's Info is getting a song's credits: who played what on it (the singer first, then each instrument, as the album credits it - "lead guitar", "rhythm guitar"), who wrote it, and who produced, engineered, mixed and mastered it, all from <a href="https://musicbrainz.org">MusicBrainz</a>. deadwax does the asking and keeps each album's credits for a month, so they show even while MusicBrainz is down. How much MusicBrainz knows varies, so the app always says what it is showing: the song's own credits, the album's as a whole, or, when there are none, the band's members on the date the album first came out (anyone MusicBrainz's dates don't rule out, with "joined" or "left" where they changed that year). A song is matched to its track by the recording id in its file, or by its disc and track number only when that disc's track numbers are exactly the release's. When it can't be sure, it shows the album's credits rather than another song's. No key or setting is needed, and nothing in the web app changes. <a href="docs/ios.md">The iPhone app's guide</a> has the cases, and <a href="docs/troubleshooting.md#a-songs-credits-say-they-cant-be-asked-for-just-now">troubleshooting</a> what to do when they can't be asked for.
</details>

### On a desktop
<details>
<summary style="font-style:italic">The same app, in a wide window</summary>
In a window 1024 pixels wide or more the app is laid out for a desktop: a sidebar instead of the tabs, an icon on each row - the search field, Home, Requests with its count, one <strong>Library</strong> (with logins on, a <strong>Yours | All</strong> switch beside its heading: your own albums and artists, or everything deadwax holds), <strong>Playlists</strong>, and under <strong>Manage</strong> Needs a look (with its count), Library care, People (with logins on), Server settings and Event log, Playlists and Manage each folding away from their heading, and <strong>Settings</strong> at the foot, always in view - and the albums in a grid six across, and a player bar along the bottom with the song, the transport - Shuffle and Repeat beside it - the scrubber, Up Next, Add to a playlist and Info. Info, Up Next, an album's sources and the Edit panel open in a panel beside the page - a third column from 1280 pixels, over the page's edge below that - so on an album you don't have, <strong>Get the album</strong> sits beside the Pressing button, the tracklist gains a "Compared with the usual" column, and choosing another pressing searches Soulseek again for it. Settings is laid out as a desktop's page - from 1280 pixels across the page in two columns, Playback on the right; narrower, each section's title beside its settings; the short choices a row of buttons - and leaves out Manage (the sidebar has it) and the phone's two Now Playing settings. Resizing across 1024 swaps the layout without stopping the music. There's no turntable on a desktop: instead the player bar opens a full-screen <strong>visualizer</strong> - Bars, Scope, Halo and Ambient, whose styles (a kaleidoscope Mandala, Waves flying towards you, Liquid ink, and five after Windows Media Player's) can rotate in a fixed order - coloured from the cover or in purple. It watches a silent copy of the playing FLAC's stretch that deadwax cuts for it, never the song you hear, so playback is untouched. <a href="docs/player.md#on-a-desktop">The guide</a> has the rest.
</details>

## (more importantly) Non-features (and how they dont work)

Being lightweight and fast (and working _just enough_) was and is the only focus, so recommendations and batch adding artist discographies are not present, and logins are off unless you turn them on.

### Adding whole artist discographies at a time
<details>
<summary style="font-style:italic">deadwax only uses release groups, not artists</summary>
Theres no native feature to add entire discographies quickly (unless you type really fast). There are much better alternatives for that out there.
</details>

### Metadata from anywhere but MusicBrainz
<details>
<summary style="font-style:italic">Tags come from MusicBrainz, and only from MusicBrainz</summary>
Everything deadwax writes into a file's tags comes from MusicBrainz, so if a release isn't there it can't tag it — you can still edit tags by hand. The pictures and lyrics are the exceptions, and they go in files beside the music rather than in the tags: covers from the Cover Art Archive, artist images from Wikimedia Commons (plus fanart.tv and TheAudioDB if you give them a key), and lyrics from LRCLIB.
</details>

### Recommendations
<details>
<summary style="font-style:italic">deadwax can only be used for searching stuff and downloading it</summary>
Theres no tracking of what you download or listen to, so theres nothing to base cool recommendations on.
</details>

### Logins, unless you turn them on
<details>
<summary style="font-style:italic">Off by default: anyone who can reach it can use it</summary>
Out of the box there is no login: anyone who can reach deadwax can use it, as its one admin. It can delete files and rewrite tags, so keep it on your own network or behind whatever you already use for the rest of your homelab, and don't expose it to the internet. To share it, turn logins on (<code>AUTH_MODE=on</code>, with <code>DEADWAX_SECRET_KEY</code> in <code>.env</code>): everyone then signs in with their own <strong>Navidrome</strong> account and has their own requests, their own library (their starred albums in Navidrome, so Amperfy shows the same), their own plays and playlists, while the collection on disk stays one (<em>All music</em> in the Library, <em>All</em> in the desktop sidebar) - and can change their own Navidrome password from <em>Settings</em>. Navidrome's admins are deadwax's admins: only they - and anyone an admin gives a permission to - edit the library, see Needs a look and the event log, or change the settings, and an admin can make, reset and remove Navidrome accounts from deadwax's <em>People</em>, make someone an admin, and choose what an ordinary person may do (Edit albums, Look after the library, Everyone's downloads, Settings and the log - or take Get albums away for a listen-only account). Plain http is fine on your own network and over WireGuard; put HTTPS in front of it before anything else. <a href="docs/sharing.md">Sharing deadwax</a> walks through it, and <a href="docs/configuration.md#logins-environment-only">the settings</a> are in configuration. With logins on or off, it refuses changes that another website sends through your browser: a page you happen to have open can't make it delete an album. Nor can a saved key or password be sent somewhere new: changing slskd's or Navidrome's address takes that service's key or password again, in the same save, and the one in compose or <code>.env</code> can't be put back while the address is a new one. With logins on, only an admin can change either address, its key or password, or <code>NAVIDROME_USER</code>. Behind a reverse proxy that rewrites the <code>Host</code> header, set <code>TRUSTED_ORIGINS</code> (see <a href="docs/configuration.md">configuration</a>).
</details>

### Undo
<details>
<summary style="font-style:italic">Nothing here can be taken back</summary>
Retagging and editing tags rewrite them in place, and deleting removes files for good. The previews before a retag or a tag edit and the confirmation before a delete are the whole safety net, which is why all of them try hard to tell you exactly what's about to happen.
</details>

## Installation (OpenMediaVault + Komodo)

This is how deadwax actually runs: OpenMediaVault for the box, Komodo managing Docker.

Komodo deploys compose stacks, so there's nothing deadwax-specific to learn — point a stack at this repo, or paste `docker-compose.example.yml` into one. Put `PUID`/`PGID` and any secrets in the stack's environment, which Komodo writes to a `.env` file beside the compose file (its default - keep the stack's env file path at `.env`) for the example's `env_file` to pass in; or keep a `.env` of your own there. With nothing to put in it, leave it out: the example's `env_file` is optional, so the stack deploys without one. Everything else is set in Server settings once deadwax is up ([every variable](docs/configuration.md#environment-variables)).

Five things are worth getting right the first time:

1. **`PUID`/`PGID` should match whoever owns the media on your OMV share**, and should be the same pair slskd runs as. If the two disagree, deadwax files albums away as a user slskd can't write — or the other way round. OMV's shared folders commonly sit in the `users` group.
2. **`SLSKD_URL` has to be reachable from inside this container.** If slskd is another stack on the same host, put both on one docker network and use its service name and internal port (`http://slskd:5030`) rather than the host address you type into your browser.
3. **The `/downloads` mount has to be the same files slskd writes** (the image's `SLSKD_DOWNLOAD_PATH` is `/downloads`). It's the most likely first-run problem by a mile, and it fails quietly: organizing simply finds nothing.
4. **Mount your library** at `/music`, where the image's `LIBRARY_PATH` points (or set it to where you mounted it), or deadwax has nothing to read.
5. **`NAVIDROME_URL` has to be reachable from inside this container** too: the app's library is Navidrome's, so point Navidrome at the same music `LIBRARY_PATH` mounts. With Navidrome on the same docker network, that's `http://navidrome:4533` (plus its base path, if it has one). Set it in Server settings → Connections (or all three `NAVIDROME_` settings in `.env`, kept together like slskd's). Give it a Navidrome account of your own that isn't an admin. You can also mount a folder on an SSD as `/cache` (the compose example has the line, commented out) and set two settings to it in Server settings: `PLAYER_CACHE_PATH`, for the songs it repackages for Safari and for Gapless (worth it if you'll listen in Safari or on an iPhone), and `MUSICBRAINZ_CACHE_PATH`, for MusicBrainz's saved answers (otherwise kept beside the database in `/config`). Both are only caches, so leave that folder out of your backups.

Finished downloads are moved from `/downloads` into `/music` as soon as they finish - there is no dry run any more - so check both mounts before the first one. An old `ORGANIZE_MODE` in the stack's environment is ignored and can be deleted.

The image has a healthcheck, so Komodo shows whether deadwax is actually working rather than just running. It only judges deadwax itself: slskd being logged out or MusicBrainz being down shows up in the app's Settings → Connections (an admin's, or that of anyone given Settings and the log), not as an unhealthy container, because restarting deadwax wouldn't fix either.

## who is this for?

Most of the music i listen to is on MusicBrainz, so this app uses MusicBrainz to find things and slskd to fetch them.

i didnt like using the MusicBrainz website as a search engine and then switching tabs to kick off a download, so i put it all into one ui. and i got tired of asking for a specific remaster and getting whatever turned up. if you feel the same, this could be for you.

## who is this NOT for
basically anyone who wants more functionality than whats mentioned above. if you want a full library manager with its own metadata pipeline, use Lidarr — genuinely.

## probable issues
- **Organizing finds nothing:** almost always the `/downloads` mount (or `SLSKD_DOWNLOAD_PATH`) not pointing at the same files slskd writes. deadwax says so explicitly when this happens rather than pretending it worked.
- **A download says it finished but the album isnt there:** if a folder with that name already existed, every file is skipped rather than overwritten, and the job now says so instead of reporting success. Usually means you already have that edition.
- **Rate limiting:** MusicBrainz rate limits requests that don't carry a contact, so check `MUSICBRAINZ_EMAIL` is set — Server settings shows the exact user agent being sent. deadwax also has a built-in rate limiter, so if you're getting rate limited more than you'd expect it's likely the contact.
- **A search fails and says slskd isn't connected to Soulseek:** slskd's web API answers whether or not slskd has logged in to the Soulseek network, so deadwax can reach it perfectly while no search can possibly run. Settings → Connections reports that connection rather than just the API, and a failed search says <em>Downloads aren't working right now</em> with slskd's reason under it for an admin, naming which of the two is wrong — including when slskd is waiting on a VPN container to come up, which is the usual cause when slskd runs behind one. It answers `409 Conflict` in that state, which is not what the word suggests.
- **A search returns nothing:** Soulseek search is a substring match over filenames people happened to type. Edit the query shown under "Nothing found for …" and press <em>Search</em> — trimming it down often helps more than adding detail.
- **MusicBrainz is just down sometimes:** it happens a lot. deadwax tells you thats what happened rather than showing you an empty result and letting you blame your search terms. Anything asked before still answers, though: deadwax saves every answer MusicBrainz gives it on disk - `musicbrainz-cache.db`, beside its database unless `MUSICBRAINZ_CACHE_PATH` names another folder, 200 MB at most (`MUSICBRAINZ_CACHE_MB`; [configuration](docs/configuration.md#musicbrainzs-saved-answers-settings--connections)) - so a search, an artist or an album asked again is instant, after a restart too - and Search looks through all of it under any words, before MusicBrainz is asked. Searches are refreshed after a week and the rest after a month, quietly, behind the saved answer; deleting the file only costs speed, and Server settings has a Clear for it.
- **slskd's incomplete folder fills with empty folders:** that's slskd - it writes each download under a folder per level of the sharer's path, and when the download finishes it only removes the last of them. Set `SLSKD_INCOMPLETE_PATH` to that folder and deadwax clears the empty ones every ten minutes. It only ever removes empty folders; a half-finished download, which slskd can resume, is left alone.
- **Needs a look or Library care says the library is empty:** check `LIBRARY_PATH` is set and points at the same music the container can see. It says which of those is wrong.
- **The app can't reach Navidrome:** Home and the Library tab say why, in place of your albums (Settings' Connections says it too) - to anyone who doesn't run deadwax, that their music isn't available right now, and to tell whoever does; [troubleshooting](docs/troubleshooting.md#the-player-says-connect-navidrome-or-cant-reach-navidrome) goes through each message, and through songs that won't start. If Navidrome goes down while music is playing, the player stops at the song it was on and says so, with the queue as it was, rather than skipping through every song.
- **An error says "Tell whoever runs deadwax":** something only whoever runs deadwax can fix - its database, a setting, slskd or Navidrome down. An admin (or anyone given Settings and the log) sees what went wrong in its own words under the sentence, and the log has the rest; [troubleshooting](docs/troubleshooting.md#an-error-says-to-tell-whoever-runs-deadwax) goes through each sentence.
- **An album says "Not in Navidrome":** Navidrome doesn't list that folder, so the app can't show or play it - usually Navidrome hasn't scanned it yet, can't read its files, or it's outside Navidrome's music folder. [Troubleshooting](docs/troubleshooting.md#an-album-says-not-in-navidrome) goes through each.
- **Plays from the app don't show up in Navidrome:** nothing on the phone says so - a play that can't be reported never interrupts the music. [Troubleshooting](docs/troubleshooting.md#plays-dont-show-up-in-navidrome) covers what counts as a play, and the usual reasons they go missing.
- the ui has many problems, i just wanted it to look pretty cause i like pretty things

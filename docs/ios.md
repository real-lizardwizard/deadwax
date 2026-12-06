# The iPhone app (early: app 0.13, downloads, lyrics, the EQ, the turntable, play history, your library, the Library, Search, Requests, getting albums, Manage, Edit album and the artist tools)

deadwax is getting a native iPhone app, built with SwiftUI and its own audio engine, for what a web page can't do
well: seamless joins and normalization done on the phone, downloads to play offline, and a song's start never lost on
AirPods. It's built in phases. Phase 0, "Hello, iPhone", was a single test screen that proved the tools, the
connection and the audio engine. Phase 1, the player (app 0.2), was the first version meant for playing your music day
to day: your library, album pages, the Queue, Now Playing, normalization, the lock screen, plays counted, and picking up
where you left off. Phase 2, downloads (app 0.3), followed: an album, or a song, downloaded to the phone plays from
there, bit for bit as deadwax has it - and goes on playing when deadwax can't be reached (see [Downloads](#downloads)
and [Offline](#offline)). App 0.4 added lyrics on Now Playing, as the web app shows them (see [Lyrics](#lyrics)). App
0.5 added the EQ: ten sliders and nine presets, kept for each output on its own - your headphones, the speaker, the
car - and switching by itself when the output changes, a correction for your headphones from AutoEq's measurements,
and - under Advanced - filters and a preamp of your own and Equalizer APO files in and out (see [EQ](#eq)). App 0.6
added the turntable: Now Playing's second look, as the web app has it - a record you can turn by hand and hear as you
turn it, with the album's CD art on its face (see [The turntable](#the-turntable)). App 0.7 added the turntable's
speed fader: the song faster or slower, its pitch moving with it, as a record deck's does - and at 1x the song exactly
as it is (see [The speed](#the-speed)). App 0.8 added play history: scroll up in the Queue, past the song playing, and
it goes on back through every song you've played - on the phone and in the web app, one list, as the web app's Up Next
has it - and the phone's own plays go into the web app's too (see [the Queue](#queue) and [What you've
played](#what-youve-played)). App 0.9 added your library downloaded by itself, as much as fits your storage limit,
kept in step with what you star and unstar anywhere - only while the phone is charging if you choose, and with the app
in the background when iOS allows (see [Your library on this phone](#your-library-on-this-phone)). App 0.10 added
Phase 4's Library: **playlists** - yours and those shared with you, played as the web app plays them, and made, added
to, edited and deleted on the phone as in the web app, and downloaded to play with no connection, kept in step as they
change (see [Playlists](#playlists)); the Library's switch - Albums | Playlists | Artists, and Songs with logins off
(with them on, every song is under All music > All songs), swiped between, in the order you choose - and a pull down
that plays one random album, shown to you first, with Shuffle in the ••• (see [The Library](#the-library)); **artists** - your artists, and an artist's page
with their albums, Play and Shuffle, and (with a Last.fm key on deadwax) their listeners and Top Songs (see
[Artists](#artists)); and **songs** - every song, a page at a time, each
opening its album (see [Songs](#songs)). **This is app 0.11, Phase 5's Search**: your library and MusicBrainz searched
as the web app's Search searches them, in one list - Top results, then artists, albums and songs, yours first - a song
playing from its tap; the albums, artists and songs you don't have yet, each opening its page (an album's pressings
and tracklists, an artist's albums); what deadwax has saved of MusicBrainz's answers, drawn with your library at once;
and **More** from MusicBrainz, a page at a time (see [Search](#search)). Phase 6 begins with **Requests**, still app
0.11: every download you asked for - in the web app, or on another phone - under the web app's four headings, with its
progress, cancelled, tried again from another source and cleared on the phone, and a finished album opened or played
from its row (see [Requests](#requests)). Then **Get**, still app 0.11: an album you don't have got from the phone -
what deadwax already has of the pressing said under Get the album, the sources Soulseek has for it in a sheet, each
with why it scored what it did, and the one you pick on its way in Requests from your tap (see [Getting an
album](#getting-an-album)). **App 0.12** finishes getting albums on the phone: a download somebody else asked for
**joined**, a pressing in the collection **added to your library**, **Pick the Best Source for Me**, and **When I tap
Get**, **Quality floor** and **Format** chosen on the phone (see [Settings](#settings)). **App 0.13** is Phase 7, the
last of the plan: **Manage** lists the tools for looking after deadwax that you may use - editing an album, Needs a
look, Library care, People, Server settings and the event log - each of which at first opened in the web app, in
Safari, as **Change Password** did (see [Manage](#manage)). Still 0.13, the tab that was called You is **Settings**
now: a short list of groups, each opening a page of its own, and every choice on them one row with a menu rather than
a list of ticks (see [Settings](#settings)). The web app's tab is called Settings too, since deadwax 2.1.35. Still
0.13, **Phase 8** begins bringing those tools into the app itself, one build at a time: first **Edit Album** - an
album's folder, what's wrong with it, and the release it's matched to, chosen and applied on the phone, from the
album's ••• or Settings > Manage > Edit an Album (see [Edit album](#edit-album)). Then its **Tags**: each track's
file, everything in it, and its tags edited on one track or many at once. Then its **Artwork** and **Lyrics**: the
cover and CD art, each full screen, and Get cover, Get CD art and Get lyrics on the phone. Then its **Delete**: what
deleting the folder takes, read as it is now, and whose libraries it's in, asked once more before it goes - and with
it nothing in Edit album opens the web app any more. Then **the artist tools**, from an artist's page: **Artist
Images…**, every picture of them found, chosen and saved into their folder; **Which artist is this?**; and **Move
albums to …**, their albums filed under an old name moved under the one they have now (see [Managing an
artist](#managing-an-artist)). Then **Needs a Look**: the albums that need fixing and the new downloads nobody has
looked at, how many beside it in Settings > Manage, each worked through in Edit album with **Skip** and **Next Album**
(see [Needs a look](#needs-a-look)). Then **Library Care**: Rescan, and covers, CD art and lyrics fetched for every
album without, one album at a time - with In nobody's library for an admin (see [Library care](#library-care)). Then
**Server Settings**: whether deadwax reaches MusicBrainz, slskd and Navidrome, and every setting of the server's, each
group a page of its own, saved together - with Re-time saved lyrics and MusicBrainz's saved answers - and the
Library's **Set Up Navidrome** opening it over the Library (see [Server settings](#server-settings)). Then the **Event
Log**: what deadwax has said since it started, newest first, each new line as it's logged, with Copy on a long press
and Clear for the phone's view (see [Event log](#event-log)). Then **Change Password**: your Navidrome password
changed on the phone, which stays signed in while every other sign-in of yours is signed out (see [Change
password](#change-password)). Then **People**, for an admin: unlocked with your own Navidrome password, every
Navidrome account with its permissions, a password reset, the admin role and Remove, Add a person, and the names
deadwax keeps things for with no account (see [People](#people)). And last, nothing in the app takes you to the web
app any more: what was left of the way out to it is gone, and the app's only links out are to MusicBrainz, AutoEq on
GitHub and the Sharing deadwax guide (see [Manage](#manage)).

**Nothing of Phase 2, the lyrics, the EQ, the turntable, play history, your library downloaded,
playlists, artists, songs, Search, Requests, Get or Manage has been seen on an iPhone yet.** It's built and tested on a Mac,
and what only a phone can tell is what [the checks](#the-checks) are for. Until they're answered, read
everything about downloads, lyrics, the EQ, the turntable, play history, your library, playlists, artists,
songs, Search, Requests, Get and Manage below as what the app is built to do.

**On a Mac too.** Still app 0.13, the same app runs on a Mac with Apple silicon - a sidebar, a player bar and side
panels in a window that resizes freely, with the Mac's menus and keys - installed with `ios/scripts/install-mac.sh`
and never running out. It has run on a Mac since 17 Nov; what is still to check there is in [The Mac
app](#the-mac-app).

The app talks only to deadwax, never to Navidrome, through deadwax's own routes, so the phone never
needs the Navidrome account deadwax itself uses. With logins on, you sign in with your own Navidrome
user name and password: the password goes to deadwax, and isn't kept on the phone.

**Which deadwax it needs.** Everything but normalization works with deadwax 2.0.0 or later.
Normalization needs **deadwax 2.1.1 or later**, which adds the route that tells the app what deadwax
has already measured of an album's loudness: each song's, and the album's as a whole. The app levels
songs on the phone from the same measurements the web app's Normalization uses. The route only reads
what's there and never measures anything itself, and it only answers about an album the signed-in
person can see in Navidrome. With an older deadwax, songs play as they are, and Info says "Not this
time - the album's volume couldn't be checked" ("the song's" for a song levelled on its own). 2.1.1
isn't a release yet: until it is, it's in the `:experimental` image, not `:latest` (see "Which image
tag" under [The compose file](getting-started.md#the-compose-file)). Settings > About shows which deadwax
you have. [Lyrics](#lyrics) need **deadwax 2.1.5 or later** - for now also only in `:experimental` -
and with an older one say "Couldn't load the lyrics." The EQ's
[AutoEq corrections](#autoeq-a-correction-for-your-headphones) need **deadwax 2.1.7 or later**, also only
in `:experimental` for now: with an older one, no suggestion appears and the correction picker's search
says "Something went wrong." - an admin sees why, folded under it: "This deadwax is too old for AutoEq's
corrections: they need deadwax 2.1.7 or later." The rest of the EQ is on the phone and needs nothing of
deadwax.

**Where Phase 1 is.** It's on the `ios` branch while it's being built. `main` has Phase 0, released
with deadwax 2.1.0. install.sh builds whichever branch is checked out, so to try Phase 1, switch to
`ios` once (step 1 of [Once](#once)).

deadwax 2.1.24 adds the route the app's Search draws covers from for the albums you don't have
yet, the ones it finds on MusicBrainz (with an older deadwax they're drawn as an empty square). deadwax fetches the album's front cover from the Cover Art
Archive the first time it's asked for and passes it on, so the app still talks only to deadwax. It
keeps each cover it fetched, up to 128 MB, in a folder of its own beside the player's cache
(`deadwax-covers`, in [`PLAYER_CACHE_PATH`](configuration.md#paths) or the container's temporary
space), so a cover it has kept is answered without asking the Archive (and fetched again behind it
once it's a month old). When the Archive has no cover, or can't be reached, deadwax says so within
seconds rather than keeping the app waiting, and the app can draw the empty cover. Like **Get
Cover**, it needs deadwax's container to reach `coverartarchive.org` and `archive.org`. Nothing
changes for the web app, which loads those covers from the Archive itself.

deadwax 2.1.72 adds the cover as it was uploaded to that route, for the app's full-size cover
viewer: the Archive's original, where the largest it passed on before was the 1200-pixel copy. An
original can be tens of megabytes, so deadwax fetches one only when it's asked for, passes it on and
keeps nothing of it. It never goes into `deadwax-covers` and doesn't count against its 128 MB. It
can take a while: deadwax gives the Archive up to a minute for one, fetches two at a time, and stops
fetching one as soon as nobody is waiting for it. An original over 30 MB, or one that isn't a
picture (the Archive takes PDFs too), isn't passed on, and the 1200-pixel copy is still there for
the app to show. Nothing changes for the smaller covers, or for the web app.

deadwax 2.1.32 adds the route the app's [**Artist Images…**](#managing-an-artist) draws its pictures from. The pictures
it offers are on other sites (Wikimedia Commons, TheAudioDB and fanart.tv), so deadwax fetches each
one when the app asks for it and passes it on, keeping nothing. It fetches only from those sites'
picture addresses, over HTTPS: `commons.wikimedia.org`, plus `thumb.wikimedia.org` and
`upload.wikimedia.org`, where Commons sends it; `r2.theaudiodb.com`; and `assets.fanart.tv`. It
never fetches from anywhere else, and only for someone who can **Edit albums**. When a picture can't
be had, deadwax says so within seven seconds rather than keeping the app waiting. Like **Artist
Images…** in the web app, it needs deadwax's container to reach those sites. Nothing changes for the
web app, which loads those pictures from the sites itself.

deadwax also adds the route the app's **Info** will draw a song's **credits** from: who played what on it
(lead vocals first, then other vocals, then each instrument, then an orchestra or conductor), who wrote it, and who
produced, engineered, mixed and mastered it. An instrument is named as the album credits it where MusicBrainz says
("lead guitar" and "rhythm guitar" on Back in Black, not "guitar" twice). They come from
[MusicBrainz](https://musicbrainz.org), and how much MusicBrainz knows differs from album to album, so the app
always says which of these it is showing:

- **On This Song**: MusicBrainz credits this recording itself.
- **On the Album**: MusicBrainz credits the album as a whole, not song by song.
- **The Band in 1980** (the album's year: when it first came out, not the pressing's or a single's date):
  MusicBrainz has no credits for the album, but its artist is a band, so it shows the members on the album's date,
  with what each played. Everyone is shown whom MusicBrainz's dates don't rule out, so others may be there who
  didn't play: where a member joined or left during the album's year and MusicBrainz can't say whether before or
  after it came out, they're shown with "joined 1980" or "left 1980". When MusicBrainz has no dates for any member,
  it's **The Band's Members**: everyone who was ever in the band. A compilation never shows the band, since its songs
  come from other years.
- **No credits yet**: MusicBrainz has none for the album, with a link to add them there. When other songs on the
  album do have credits, the answer says so too. Or the album isn't matched to a MusicBrainz release, so there's
  nothing to look up (**Edit → Release** matches it).

deadwax finds the song on its release by the recording id in its file, when the file has one (Picard writes it;
deadwax doesn't). Otherwise it uses the disc and track number, but only when that disc's track numbers in Navidrome
are exactly the release's. If it can't be sure which track it is, it shows the album's credits rather than another
song's. It asks MusicBrainz as it asks for everything else, and keeps each album's credits for a month, so
they're there even while MusicBrainz is down. When MusicBrainz can't be asked and nothing is kept yet, the app says
the credits can't be asked for just now
([troubleshooting](troubleshooting.md#a-songs-credits-say-they-cant-be-asked-for-just-now)). Anyone signed in can
see them, and no setting is needed. The web app doesn't show them yet.

deadwax 2.1.64 sends every track a source on Soulseek is missing, where it sent only the first five, so the app's
**Choose a Source** can list them all under a card's "Missing …" line. Nothing changes for the web app, whose cards
still name three and count the rest ('Missing “Mysterons”, “Sour Times”, “Strangers” and 7 more'), and an app built
before it says exactly what it said before.

<a id="the-words-in-title-case"></a>**The words, in title case.** Both apps, the iPhone's and the Mac's, write their
headings, buttons and menu items in title case, as Apple's own apps do: **Add to My Library**, **Go to Album**,
**Repeat Off**, **Needs a Look**, the
Library's **Year, Newest First** - and an option's name wherever it names the option, so a settings row's value too
(**Download over** says **Wi-Fi Only**). Everything else is in sentence case: a row's label ("Download over", "Plays
from"), a mark on a row or a cover ("In your library"), a value in Info's facts ("Album volume matching, 3.6 dB
quieter"), a placeholder, a note, an error, and anything that asks a question ("Which artist is this?", "Delete this
album?"). A name is never changed: an album's, song's, artist's,
playlist's or person's is drawn exactly as it's tagged or typed, even inside a heading ("Next from Wilco (The Album)",
"Use for Sennheiser HD 600"). This guide writes the apps' words as they draw them. The web app's words are as they
were, in sentence case, and so are this guide's quotes of them.

## What you need

- **A Mac with Xcode.** Xcode 16 or later opens the project. An iPhone on iOS 27 needs **Xcode 27**,
  because Xcode only installs on iOS versions it knows. No iOS Simulator is used or needed: when
  Xcode offers to download one, you can say no.
- **About 8 GB free** on the Mac: for the build, and for the copy of the phone's debug symbols Xcode
  makes the first time the iPhone is connected.
- **An iPhone on iOS 17 or later** and its cable, for the first install.
- **A free Apple account.** Its catch: **each install runs for 7 days**, and then the app won't open
  until you install it again. Installing it again is one command, below, and keeps everything on
  the phone. For an admin (with logins off, everyone), **Settings > This Phone > Debug** says when the install runs
  out; anyone else just finds the app won't open after the 7 days.
- **The test album.** "Start test (2026)" by "deadwax test" is ten short FLAC songs: eight of three
  beeps each, with the first beep at a known time, and two that are one steady tone cut in two. It's
  still the clearest test of a seamless join, and Debug's Test sounds play it.
  If you made it before it had ten, make it again: the same command adds songs 9 and 10. `ios/scripts/make-test-album.py` makes it, with any
  python3 and nothing to install (the Mac's own is `xcrun python3`):

  ```
  xcrun python3 ~/Developer/deadwax/ios/scripts/make-test-album.py <your music folder>
  ```

  It writes `deadwax test/Start test (2026)/` there (about 6 MB) and touches nothing else. Or make it
  in an empty folder and copy that into your music library. Then let Navidrome scan it. The app finds
  it by name.

## Once

1. **Clone the repo outside iCloud**, to `~/Developer/deadwax`:

   ```
   git clone https://github.com/real-lizardwizard/deadwax.git ~/Developer/deadwax
   ```

   Not Desktop or Documents: when iCloud syncs those, it can evict files from the Mac when space runs
   low, which stalls builds. install.sh pulls whichever branch is checked out: `main` has the app as
   released with deadwax (Phase 0 since 2.1.0), and the `ios` branch has the next phase while it's
   being built, Phase 1 now. To follow it:

   ```
   git -C ~/Developer/deadwax switch ios
   ```
2. **Open Xcode once** and let it finish installing its own components. Or run
   `xcodebuild -runFirstLaunch`. install.sh uses `/Applications/Xcode.app` by itself, so nothing
   system-wide has to change.
3. **Add your Apple ID to Xcode**: Xcode > Settings > Accounts > + > Apple ID. A "Personal Team"
   appears under it.
4. **Your team, in `ios/Config/Local.xcconfig`.** Run `ios/scripts/install.sh` once: it offers to
   write this file for you, from the teams Xcode knows, and then stops, saying the next step is
   step 5 (a build can't work before it). To do it by hand, copy `Local.xcconfig.example` beside it
   and put your team id in it. The file is yours: git ignores it.
   **Set the team only here, never in Xcode's Signing & Capabilities.** Xcode writes a team picked
   there into the project file, which is part of the repo, and the next `git pull` then refuses to
   run. If it has happened, `git checkout ios/Deadwax.xcodeproj` undoes it (install.sh says so too).
5. **The first install, from Xcode with the cable.** Open `ios/Deadwax.xcodeproj`, choose your
   iPhone at the top, and press Run. Signing & Capabilities shows your team, read from
   Local.xcconfig. Xcode registers the phone, makes the free signing profile, and prepares the phone
   for development. Then, on the iPhone:
   - turn on the iPhone's **Settings > Privacy & Security > Developer Mode**, which appears after that first
     connection, and restart when asked;
   - trust yourself as the developer: the iPhone's **Settings > General > VPN & Device Management > your Apple ID
     > Trust**.
6. *(Optional)* In Xcode > Window > Devices and Simulators, select the iPhone and tick **Connect via
   network**. Later installs then need no cable while both are on your home Wi-Fi.

**The app's id is `net.lizardlounge.deadwax`.** Keep it once the app is on the phone. A new
id makes a new, empty app: the sign-in, the songs kept on the phone and the settings stay with the
old one. It also uses up one of the few new app ids a free account may register each week.

## Every week, or when there's a new build

```
~/Developer/deadwax/ios/scripts/install.sh
```

It pulls the latest code, asks GitHub whether the app's checks passed on it (and asks you before
building one that failed or is still running), builds it (Release), and installs it **over** the app
on the phone, so everything on the phone stays. Then it opens the app and says how long the new
install runs: `Installed deadwax 0.13 (13), runs until Wed 18 Nov, 14:02`. It also says how long it
took and the Mac's free space before and after. Xcode doesn't need to be open.

| option | what it does |
| --- | --- |
| `--no-pull` | builds what's checked out, without `git pull` |
| `--yes` | doesn't ask: uses the first team it finds and the iPhone it installed on last (the first it finds the first time), and builds even if the checks failed |
| `--debug` | builds Debug instead of Release |

It remembers which iPhone it installed on, in `ios/Config/device` (also ignored by git). If that
iPhone isn't in reach - not unlocked, or not on the same Wi-Fi as the Mac or on its cable - it asks
before installing on another one, and with `--yes` it stops instead: "… isn't in reach now, so nothing
was installed", with the iPhones that are. To install on another iPhone, write its name in
`ios/Config/device`, or run it without `--yes` and say yes. The build
happens in `~/Library/Caches/deadwax-build`, and the last build's whole log is `last-build.log` there.

## The Mac app

The same app runs on a Mac too, built from the same code through Apple's Mac Catalyst - not the web app in a window,
and not a second app. It's the same version as the phone's (app 0.13 (13) now), it talks only to deadwax as the phone
does, and it plays through the same audio engine: seamless joins, normalization, the EQ, downloads. **This is its
eighth build** - the first ran and played (the Mac app's slice 1), the second added the Mac's menus, keyboard shortcuts
and right-click menus, and a window you can close while the music plays (slice 2), the third laid the window out as the
web app's desktop is laid out - a sidebar, the page, side panels and a player bar (slice 3), the fourth gave it the
Mac's own words - **This Mac** where the phone says This phone (slice 4), the fifth pauses for sleep and for headphones
taken out, reads a Mac's power for Only while charging, keeps a long run's display on, keeps work going with the
window hidden, and says the Mac's words for Download over (slice 5), the sixth brings EQ files in and out the Mac's way -
**File > Import EQ File…** ⌘O, Export…'s Save panel, Finder's Open With and a file dropped on the window or the Dock
(slice 6); this one is looking after deadwax on a big screen - Edit album sized by the window, Manage's pages at a
readable width, **File > Save changes** ⌘S for Server settings, Tab between the editor's fields, and the event log's
lines selected and copied with ⌘C (slice 7); this one begins the Mac's own look, the redesign drawn for it - a title
strip along the top naming the page, and the sidebar as drawn: words without glyphs, in the Mac's colours, corners
and type (the redesign's first slice; the pages themselves are still the phone's, and follow in the slices after).
**Most of it is still unchecked on a Mac** - it
has been opened and used on one since the first build (17 Nov), but what only a Mac can tell is what its checks are
for ([404-415](#the-mac-apps-checks-404-415),
[416-423](#the-mac-apps-menus-keys-and-window-checks-416-423), [424-433](#the-mac-apps-desktop-frame-checks-424-433),
[434-438](#the-mac-apps-words-checks-434-438), [439-446](#the-mac-apps-sleep-power-and-downloads-checks-439-446),
[447-451](#the-mac-apps-eq-files-checks-447-451), [452-458](#the-mac-apps-managing-checks-452-458) and
[518-525, 532-540 and 608-609](#the-mac-redesigns-checks-518-614)).

**Square, as the phone is (1 Dec).** The Mac's corners are square now, as the phone's have been since November: every
album, playlist and song cover wherever it's drawn - the album and playlist pages, the tiles and rows of the Library,
Search and Get, Requests, Downloaded, the Queue and Info, Edit album and Needs a look, an artist's albums and top songs -
and every button (the ✕ over a cover shown full size among them), field, box, folder tab, chip, count, checkbox and
toggle, the download bar, the joined buttons of the toolbar and the player bar, and a selected row. Round on purpose:
the player bar's play, previous and next keys, the dot under Shuffle or Repeat while it's on, an artist's or a person's
picture, and the sidebar's magnifying glass. The window's own corners and its three lights, and the menus - a pop-up's,
•••'s and a right-click's - and alerts, are macOS's, not deadwax's (checks [690-695](#the-mac-is-square-690-695)).

**What it is today.** The window is laid out as the web app's desktop is, whatever its size: the **sidebar** at the
left, the **page** you're on beside it, the **side panel** at the right when you open it - Queue, Lyrics, Info or EQ - and the
**player bar** along the foot, under a **title strip** along the top - the window's traffic lights at its left and
the page you're on named in its middle, as the **Window** menu names the window. Every page is the phone's own page,
in macOS's sizes and controls (the Mac idiom), until the redesign's later slices draw each one the Mac's way. The
window is at least 880 x 600 points - room for the sidebar, a page and the bar - as large as you like above that, and
opens at 1280 x 820; macOS remembers its size and place after that. What the phone does, the Mac does, with the Mac's
menus and keys, and these differences.

- **The sidebar** (200 to 280 points wide: drag its right edge - it starts at 220 and stays as you leave it; **View >
  Hide Sidebar** ⌃⌘S puts it away and brings it back, and deadwax opens with it hidden or shown as you left it), from
  the top:
  - **deadwax**, the app's name.
  - **The search field.** Type in it and Search's results fill the page - the same results as the phone's Search,
    which has no field of its own on the Mac. Return searches at once (MusicBrainz too), as the phone keyboard's
    Search does, and the cursor stays in the field; once the results are in, Return again - or ↓ - puts you in
    Search's results on the first one, where ↑ and ↓ move and Return does its row's button. Escape empties it while
    the cursor's in it. Putting the cursor in it - a click, or ⌘F - leaves the page as it is until you type, so a page
    opened from the results stays in front while you choose a pressing on it or open anything else over it. Opening a
    page from the results - **Get** on an album, say - takes the cursor out of the field, so the page's keys are its
    own, as on any page you open: Escape there leaves your words alone, and after a click ↑ ↓ and typing a name move
    in its list. Going back doesn't put the cursor in the field again: click it, or press ⌘F, to type a new search.
    **View > Search** ⌘2 shows the sidebar and puts the cursor here, its words selected - and so does **Edit > Find** ⌘F
    on a page with no Find of its own (see the menu bar below).
  - **Requests**, with the count of downloads on their way, as the phone's tab has it.
  - **Library.** With a library of your own, a switch beside the heading - **Yours** and **All**: Yours lists the
    Library's pages in the order you keep for its switch (Albums, Artists, ... - Playlists is its own group below),
    All lists all of deadwax's Albums, Artists and Songs. **Downloaded** follows on either. The switch follows where you
    are, and stays as you left it otherwise (kept on this Mac); turned with a page of the other side showing, it opens
    the same kind of page on this side - your Albums for All's Albums, All's Artists for your Artists. With logins off,
    the Library's pages and Downloaded, no switch. With the switch picked out by Tab, ← and → turn it.
  - **Pinned**, only once something is pinned (see [Pins](#pins)): your pinned albums and artists together, one row
    of words each, in the order you gave them on the phone or the web app. Click a row to open the album or the
    artist; right-click it for **Unpin** (dimmed until the Mac has heard from deadwax since it opened, so an order
    changed elsewhere is never undone). A pinned album that won't open says why when clicked ("Dummy: Removed from
    the collection."), as the phone's does. There's no dragging the rows here yet: their order is Edit's, on the
    phone's Library or the web app's.
  - **Playlists**: All playlists, then yours and those shared with you, by name - twenty at most.
  - **Manage** (only what you're allowed): Edit an album, Needs a look with its count, Library care, Server settings,
    Event log, People - the rows of Settings > Manage.
  - **Settings**, at the foot, in view however far the rest scrolls.

  Playlists' and Manage's headings fold their groups away; what's folded is kept on this Mac, and folded Manage shows
  Needs a look's count on its heading. The row for where you are is lit - a folded heading too, when the page showing
  is one of its rows. Clicking the row you're on goes back to its own page from whatever you opened over it - and
  on Requests, Settings or a Library page of Yours, clicking it there goes to the top of its list, as tapping the tab
  you're on does on the phone. A playlist's row or a Manage row opens its page over what's there, in place of another
  playlist's or Manage page rather than piling them up - except a playlist you're editing, or a Change password or
  People change still under way: the new page opens over that one, which waits under it (Back) as you left it. The
  rows are words alone, with no glyphs, and the lit one is drawn in the selection's purple with its edge.
- **The page.** The Library's **Albums** and **Artists** - yours and All's - are the Mac's own: a toolbar along the
  top - **Play**, **Shuffle**, **Sort** and its pop-up (the phone's orders), **Grid | List** and a **Find** field -
  over the albums or artists as covers, as many in a row as fit and none under 150 points across, or as a list in
  columns: Albums' **Album** (a small cover and its title, then **New** for an album new in your library and a purple
  **▶** for the one playing), **Artist** (with the album's download mark at its end), **Year** and **Songs**; Artists'
  **Artist**, **Albums** (Navidrome's count), **Songs**, **Plays** and **Last Played** ("today", "yesterday", "3 days
  ago", "last week", then the day - moving on at midnight with the list left open) added up from that artist's albums
  there. A split album or a compilation counts in the Albums of each artist on it, but its songs and plays only under
  the album's own artist. Every other row is faintly striped; click a row to light it, ↑ and ↓ move it, ⌘↑ and ⌘↓ go to
  the first and the last, Return or a double-click opens it, and right-clicking an album's row gives the album's menu,
  as a cover's does. Type the start of a name to light it: letters typed within a second of each other make one word
  ("wal", or "the w" - a leading "The" counts or not), each lighting the first row whose name starts so, and a word
  that names none leaves the row where it was; Space still plays and pauses. **Escape** lets the lit row go, and so
  does a click on the empty space under the last row (not a right-click or a ⌘-click) - Info then shows the song
  playing. In **Find**, Return (or ↓) puts you in the list: on the lit row if Find still shows it, else the first
  one; with nothing found, the cursor stays in Find. Drag the line between two column headings to size the columns, and right-click the headings to
  hide one (see **Columns** below); click a heading to sort by it (see **Sorting from the headings** below). **Play** plays the lit album, or the lit artist's songs, once they've come - dimmed until then,
  and holding the pointer over it while nothing is lit says to select one. **Shuffle** shuffles your library (All's,
  the collection), in Grid as in List. **In Grid** the tiles light as the rows do, and it's the same lit album or artist:
  it stays lit as you switch between Grid and List, and Play, Info and the status bar read it in both. Click a tile's
  name (or the line under it) to light it - its words in purple on the lit row's purple, its cover's edge purple - and
  double-click there to open it; a click on the cover still shows it full size, the ▶ on the cover still plays, and a
  right-click gives the tile's menu and leaves the lit tile as it is. Escape, or a click between or under the tiles,
  lets it go. Grid has no arrow keys, Return or typing a name yet. A click on a cover still loading (an empty face)
  lights the tile, and a double-click there opens nothing; a dimmed album (not on this Mac while deadwax can't be
  reached) doesn't light in Grid, though List lights it. With VoiceOver on, a tile's action opens its album or artist,
  as before. **Under the pointer** a list's row lights faintly - never the lit one, never a disc's or a group's
  heading, and Search's table's rows too (since 5 Dec); the event log and Library care's tables don't light yet - as do the
  sidebar's rows and a tile's name; a button's face lifts a shade (never one that's on, like Info's while its panel is
  open, nor a dimmed one); the player's keys, the Grid | List switch and the headings don't change. A row (or a button)
  scrolled out from under a still pointer should not stay lit - check 960 - nor should one when the rows of a list in
  its own box change under a still pointer (Find narrowing them, a download arriving or finishing in Requests, another
  kind or new words on Search), and
  the row then under the pointer lights as the pointer moves. On an artist's page, whose lists run down the page,
  a row arriving under a still pointer while the page is still loading can leave the old row lit until the pointer
  moves. On Search's table the same can happen when rows are pushed along by something that isn't a row - a note
  appearing above them (your library can't be reached, or a search went wrong), or a song's albums opening above the
  pointer - until the pointer moves. **Rest the pointer on a name** - an album's, an artist's, a playlist's, a
  song's, an album's artist in Albums and Downloaded, in any list, or on a Grid tile, and in Requests a download's
  artist and who it's from - and its whole name shows, however narrow its column. Grid or List is kept on this Mac,
  apart from the phone's. How many albums (or artists) and songs (or albums - each counted once) are listed, and "1
  selected", are in the status bar along the foot. **Playlists** is a list in columns too:
  **Playlist**, **Songs**, **Length**, **Whose** ("Yours", the owner's name, or "From a file"), **Changed** (Last
  played's words) and **On This Mac** (a chip once it's downloaded, else how far its download has got) - yours first,
  then those shared with you, then those from files, until you click a heading. On a page too narrow for them all, Whose and Changed are left
  out, so the name always has room - at the widths you've given the columns, so a wider Whose leaves them out sooner. Its toolbar has **New Playlist…**, **Play** and **Shuffle** for the lit playlist
  (dimmed until its songs have come - offline, only its songs on this Mac - and only while it's listed: a playlist
  **Find** hides is let go) and **Find in playlists**; right-click a row for its menu; the status bar counts those
  listed ("9 playlists · 7 yours · 2 shared with you" - only what Find finds while you type, nothing while there are
  none). Songs is still the phone's page, under the phone's top: the magnifying glass, the switch of the pages and
  the •••.
  **An album's page** is the Mac's own since the new look, across the window: a toolbar of **Play**, **Shuffle**, **Add
  to Queue**, **Add to a Playlist…**, **Download** (once asked for, a menu headed with how far it has got) and **Edit**
  (for someone who may edit albums), then **Pin** - **Pinned**, lit as a chosen thing is, once the album is pinned
  (click it again to unpin; see [Pins](#pins)). It fits the page at every window size, the side panel open or not;
  should it ever not fit (a download's long words), all but Play and Shuffle fold into a **•••** (the right-click's
  items, Edit album and Pin or Unpin among them). An album's right-click, anywhere on the Mac, has **Pin** or **Unpin**
  too. Under it the cover, the title, the artist in purple, the meta line and "Played yesterday · 12
  times" (Last played's words, moving on at midnight - Album info's **Played** says the same), the badge and the
  download line - and under them, beside the cover, **About** ([as on an artist's page](#artists)): its heading,
  Wikidata's line and three lines of the words, no wider than 420 points. The three lines stay three on this page, and
  **More** (there when the words run past them) opens all the words in a popover beside it - long ones scroll inside
  it - with the link. The three lines show only where the songs lose nothing by them - in the window as it first
  opens, and taller; in a shorter window About is one row instead, its heading and **More…** (the same popover), so
  the songs keep the room they had before About came up beside the cover. Dragging the window taller or shorter
  switches between the two once, at one height, never back and forth. Then the songs in columns - **#** (the song's own
  number, a ▶ for the one playing), **Title**,
  **Plays** (blank for a song never played, never 0), **Length** and a **•••** - with a heading row above each disc's
  first song where the phone has one ("Disc 2", or "Disc 2 · Live" for a disc with a title); double-click or Return
  plays from the lit song; then **Properties**: Released, Added, Format, Size (only when every song says its own) and,
  for an admin, **Folder** (or **Folders**, for an album in more than one), as Album info shows it. The status bar has
  the songs, their length and the size.
  **A playlist's page** is drawn the same way: the toolbar (Play, Shuffle, Add to Queue, Add to a playlist…, Download,
  Edit - dimmed for one you can't change), the mosaic, the name, whose it is and when it changed, its songs and length,
  then the songs in columns - **#**, **Title**, **Album** and **Length**. Its **Edit** is the phone's form, as before.
  There's no Play Next or Play Last (the queue's one item is Add to Queue, as on the phone and in the right-click), and
  no list of the album's other pressings.
  **An artist's page** is the Mac's own too: a toolbar of **Play**, **Shuffle** and - once their albums on MusicBrainz
  are asked - **Studio Only | Everything**, with **Artist Images…**, **Move Albums…** and **Which artist is this?** at
  its end for someone who may ([Managing an artist](#managing-an-artist)), then **Pin** (**Pinned**, lit, once they're
  pinned), folded into a **•••** in a narrow window (Pin or Unpin in it). On the Library's Artists, right-click an
  artist's row or picture for **Pin** or **Unpin** - the one thing it offers.
  Under it a band: their round picture, their name, who they are on MusicBrainz ("Group · Sydney · since 1973"), their
  Last.fm listeners, and chips at its right - "6 in your library", "2 in the collection", "10 more to get" (that one
  only for someone who can get albums) - and under their name, **About** ([as on the phone](#artists)): its heading,
  Wikidata's line and three lines of the words, no wider than 640 points, the band growing down to hold them - their
  picture, name and chips stay where they are as About comes in; **More** opens the rest where they are. VoiceOver
  reads their name and its lines, then the chips, then About. Then **Top Songs** (all ten, with **From Last.fm**
  under them - after the albums when Last.fm answered late), **Albums** - at its heading's end the order, a pop-up of
  **Newest First** and **Most
  Played** ([from Last.fm](#artists): in Most played order an album's plays end its In your library, "4.1M plays") -
  the discography in columns: **Album**, **Year**, **Songs**, **In Your Library** (a chip, then the album's format once
  its songs have come, "2 pressings", or "not in your library") and the buttons: **Play** and **Open** for an album of yours, **Get** for one nobody has (it opens the album you don't have;
  for someone who can't get albums - with logins on, an admin gives **Get albums** - it's **Open**), **Open** for one of
  theirs the library holds - then **Your Most Played**: the songs of theirs you've played most, each once however many
  pressings it's on, with its plays (no section at all until you've played one of them) - and at the page's foot
  **Similar Artists** ([from Last.fm](#artists)), a row of round pictures that two fingers on a trackpad scroll
  sideways, with **See All** for a grid of them all.
  Double-click or Return plays from a song or opens an album - a
  double-click on a row's buttons is the buttons', not the row's; right-click one of yours for its menu. Click a
  heading of Albums to sort them by it (see **Sorting from the headings**) - the page stays where it is. The tables are part of the page, which scrolls as one; ↑ and ↓ move through the table you last
  clicked, bringing its row into view. VoiceOver reads an album's row as one - "Low, 1977, in your library, FLAC" - its
  Play, Open and Get as its actions. The status bar: "16 albums", "6 in your library", "59 songs".
  **Downloaded** is the Mac's own since the new look: **Albums | Playlists**, **Remove All…** (which asks first) and
  **Find** in its toolbar, the phone's **Download your library?** question over the albums until it's answered, then
  the columns **Album** (or **Playlist**), **Artist**, **Songs** ("7 of 13" while only some are
  here), **Size** and **On This Mac** - a meter while it downloads, amber words if some of it didn't, else the day its
  last song came (today, yesterday, 4 days ago, 21 Nov). Double-click or Return opens it, right-click for its page's
  ••• items; the status bar says how many albums, songs and how much are on this Mac, how many are downloading, and
  the free space. The full Downloads page - Download your library, other accounts' downloads, what didn't download -
  is Settings' **Downloading and Downloaded…**. The Downloaded list has no grid or index down the edge: it's a
  table, the albums still coming first until you click a heading to sort by it (see **Sorting from the headings**) -
  each tab keeping its own order.
  **Settings** is one page of boxes since the new look, the phone's pages row for row: **Playback** (Gapless, a fact;
  Normalization; **Open the EQ**, the side panel's), **Getting Albums** (the three, and Confirm before cancelling),
  **This Mac** (what's downloaded, the free space, Storage limit, Download over, **Show Downloaded**, **Downloading and
  Downloaded…**, the address and **Change Address…**, **Debug…** for an admin), **Account** and **About** - each
  note under its control; two columns only in a very wide window (from about 1300 points), one in the window's
  first size and beside a side panel; **Server Settings** (if it's yours) and **Sign Out** in its
  toolbar; the status bar says "Saved as you change them". Manage is the sidebar's.
  **Sign In** is one dialog - Where deadwax Is, then Who You Are - over the same calls as the phone's; Return in the
  password does what the button that's on would (Check until deadwax has answered, then Sign in).
  The album you don't have sits in the middle of the page at a readable width (760 points); it scrolls with the pointer
  anywhere across the page, their scroll bar at its right edge. Pages you've opened stay as you left them as you move
  between the sidebar's rows - Library, Search, Requests and Settings each keep their pages, where you'd scrolled to and
  what you'd typed or begun, a playlist's Edit included, as the phone's tabs keep them. One thing starts again: All's
  Albums, Artists, Songs and Downloaded each open in place of the last one, so going back to one after another starts
  it at its top.
- **The player bar**, always there along the foot, 66 points tall. At its left the keys in one row: **Shuffle**,
  **Previous**, **Play/Pause** (the big purple one, with a spinner while a song loads), **Next** and **Repeat** - Shuffle
  and Repeat light while on. Then the display, the bar's whole height: the song's cover flush at its left - click it for
  the cover full size, as a click on any album's cover does on the Mac (see Every cover opens full size, below) - and
  three lines beside it. The first is the song's title, with **Next** and the song that then
  plays at its right; the second **Artist — Album**, which goes to the album's page, with a readout like "3 of 11 · FLAC
  16/44.1" at its right - the song's place in what you queued and its format; the third the time played, the scrubber
  and the time left (click or drag on it to move in the song). In a narrow window the first line leaves out Next when
  it has no room for it and the second its readout, each on its own; hold the pointer over a cut-short title or name
  and it shows whole. Then the tools: **Queue**, **Lyrics** and **Info** as one joined strip, the **EQ**, where the
  music plays - AirPlay's button and the output's name, the name left out in a window under 1000 points wide (hold the
  pointer over the button for it) - and **•••**, Now Playing's: Info, Add to a playlist…, Go to album, Start Radio
  (with a Last.fm key), the song's download items, the EQ. With nothing queued the keys are dimmed and the display says **Nothing playing**.
- **The side panel**: a strip of tabs along its top - **Queue**, **Lyrics**, **Info** and **EQ**, and **Sources** first
  while an album you don't have's Get is open (see [Getting an album](#getting-an-album)) - and the tab's page under
  them, one at a time, 400 to 520 points wide: drag its left edge (it starts at 400). Open it from the bar's Queue,
  Lyrics, Info and EQ buttons (each lit
  while its tab shows), the •••'s Info and EQ, or **View > Queue** ⌥⌘U, **Lyrics** ⌥⌘L, **Info** ⌘I and **EQ** ⌥⌘E, each ticked while its tab shows; or click a
  tab to move to it. A tab's key (or menu item) shows its tab - opening the panel if it's shut, switching to it if
  another tab shows - and closes the panel when its tab is the one showing; a click on the tab that's showing or
  Escape closes it too (not **Sources** while its search words are changed and not yet searched).
  Switching tabs keeps **Lyrics**, **Info** and **Sources** as you left them - unless the song, the selection or
  Sources' search has moved on meanwhile, when the tab you switch back to shows the new one, loaded afresh.
  With the window 1280 points wide or more the panel is a column of its own and the page narrows beside it; narrower,
  it lies over the page's right edge. That point moves with the sidebar's and the panel's widths: out by as much as
  they're wider than 220 and 400 - with the panel at 520, say, it's 1400 - and in by as much as the sidebar is
  narrower (1260 with it at 200). Lying over the page the panel never leaves less than 200 points of the page showing
  beside it, so it's narrower than you left it in a window too small for it, and back to your width when there's
  room - dragging its edge there changes your width only if you move it. Either way the page, the sidebar and the bar
  still answer. The Queue is the
  phone's, worked as the Mac's other lists are and with no Edit - a click selects a song, a double-click or Return
  plays it, Delete or a right-click's **Remove** takes it out, a drag moves it (see [Queue](#queue)) - Lyrics the
  lines Now Playing shows on the phone, lit as they're sung, and the EQ the phone's EQ for the
  output playing now, every control working there, drawn the Mac's way (see [EQ](#eq)); its Import… opens its preview over the window, and a shared
  or opened EQ file (File > Import EQ File…, Open With, a file dropped on the window) shows the EQ tab with its preview
  over it - the Mac has one EQ. **Info** is about what you've selected - an album's row selected in a list shows its
  Album info, an artist's their name and Go to artist, headed **Selected Album** or **Selected Artist** - and with
  nothing selected about the song playing, headed **Playing**. When the queue ends the Queue closes, and Info unless
  something is selected; Lyrics stays, saying Nothing playing. With nothing playing, the Queue tab - and Info, with
  nothing selected either - says **Nothing playing** too. Settings' **Open the EQ** (Playback) opens the EQ tab. Going to an album from
  the bar, Info or ⌘L closes a panel lying over the page, so it doesn't cover the album.
- **Dragging the sidebar and the side panel.** Hold the pointer over the sidebar's right edge or the side panel's left
  one and the line there lights; drag it to make the sidebar 200 to 280 points wide, or the panel 400 to 520. The
  pointer stays an arrow - macOS's resize pointer isn't one deadwax can show. A click on the edge does nothing. With
  VoiceOver, each edge is **Sidebar width** or **Side panel width**, read with its width, and adjusts 10 points at a
  time. This Mac keeps both widths, whether the sidebar is shown, and the panel as you left it - open on its tab, or
  closed - for the next time deadwax opens; **Sources** is the exception, closed again, since the Get it belongs to
  isn't. They're this Mac's, not a person's: **Sign Out** closes the panel, as it always has, and it stays closed,
  while the widths and the sidebar stay as they are. When deadwax opens on the **Queue** (or **Info**, with nothing
  selected), it says **Nothing playing** until the queue you left is put back, then shows it.
- **No Now Playing.** The Mac has no Now Playing screen, and so no turntable: everything Now Playing has is in the bar
  and the side panel.

**The menu bar** keeps the Mac's own menus - Undo to Select All, Close Window ⌘W, Enter Full Screen, the Window menu -
and adds deadwax's:

| menu | what deadwax adds |
| --- | --- |
| **deadwax** | About deadwax, **Settings…** ⌘, (the Settings tab), Hide deadwax ⌘H, Quit deadwax ⌘Q |
| **File** | **Import EQ File…** ⌘O: the Mac's Open panel, for an EQ setting's `.txt` (see EQ files below); **Save Changes** ⌘S: Server settings' Save changes, while one of its pages is in front - and in Edit album, its foot's own button, named as it is: **Apply** on Release, **Apply to 3 Tracks** on Tags (see Managing below); Close Window ⌘W - and no New Window: there is only ever one window |
| **Edit** | **Find** ⌘F: the cursor in the page's own Find, its words selected, on a page that has one - Albums, Artists, Playlists, Downloaded, the Event log, Library care's Narrow to, and Edit album's Find folders; on any other page (Requests too), the sidebar's search field, the sidebar shown if it was hidden. The Mac's own **Copy** ⌘C and **Select All** ⌘A also copy and select the event log's lines (see Managing below) |
| **View** | **Show Sidebar** or **Hide Sidebar** ⌃⌘S; **Queue** ⌥⌘U, **Lyrics** ⌥⌘L, **Info** ⌘I, **EQ** ⌥⌘E - each shows its tab of the side panel, or closes the panel when its tab is showing, ticked while it shows; **Refresh** ⌘R: the page you're on, asked again (see below); **Row Size** - **Small**, **Medium** or **Large**, the one in use ticked, then **Make Bigger** ⌘+ and **Make Smaller** ⌘−: how tall every list's rows are (see below); **Columns** - the columns of the list on the page in front that can hide, each ticked while it shows, then **Reset Columns** under a line - and on Requests **Default Order** under that (see Sorting from the headings below): dimmed unless that page has a list whose columns hide (see Columns below); then the sections: **Library** ⌘1, **Search** ⌘2, **Requests** ⌘3 and **Settings** ⌘4 - in the tabs' order, the phone's, not the sidebar's - the one showing ticked, each as you left it (a page opened in it is still there: the key never goes back to its top), and Search with the cursor in the sidebar's search, its words selected; then **Back** ⌘[ and **Forward** ⌘]: Back goes back a page within the section showing, as the page's own back does, and Forward opens again the page Back (or the page's back) just left - until you open another page there, or another Library page from the sidebar; each section keeps its own, nothing is kept after you quit, sign out or someone else signs in, and neither ever changes section. Back is dimmed at a section's first page and while a page holds work its back would lose - a playlist's Edit, Edit album with changes, People or Change password while they write - and ⌘[ does nothing then either. With Edit album the page in front - its album shown or still coming - the same items are Edit album's: **Release** ⌘1, **Tags** ⌘2, **Artwork** ⌘3, **Lyrics** ⌘4 and **Delete** ⌘5, its tabs, the one showing ticked, and **Previous Album** ⌘[ and **Next Album** ⌘], its ‹ and Skip › while you work through Needs a look (dimmed otherwise) - so the sections can't be reached by key from there (see Managing below) |
| **Controls** | **Play** or **Pause** (Space), **Next** ⌘→, **Previous** ⌘←, **Forward 10 Seconds** ⌥⌘→, **Back 10 Seconds** ⌥⌘←, **Shuffle**, **Repeat** (Repeat off, Repeat all, Repeat one - the one that's on is ticked), **Autoplay** (with a Last.fm key on deadwax: ticked while it's on, the Queue's chip - see [Radio and Autoplay](#radio-and-autoplay)), **Go to Current Song** ⌘L (the album of the song playing) |

Format has nothing of deadwax's in it (there's nothing to format), and there's no deadwax Help (no Mac help book:
this guide is the help). Every Controls item is dimmed while nothing is queued. Shuffle is named as Now Playing's
Shuffle button is: during the Library's Shuffle it reads **Shuffle - Shuffling Your Whole Library** (**Shuffle -
Shuffling All Music** for all of deadwax's), ticked and dimmed, as Now Playing's is - that order is the shuffle - and
while the queue has a radio or songs Autoplay added it's dimmed unless it's on (it can still be turned off). The
Repeat submenu's three items are the words the Queue says to VoiceOver as Repeat changes: Repeat off, Repeat all, Repeat
one. Queue is dimmed with nothing queued (unless its tab is showing: then it closes the panel), and Info too unless a
row is selected, and Lyrics with nothing queued or for a song known to have none. **While a sheet is up** (Edit album's Tags, Artwork, Lyrics or Delete, Add to a playlist, the EQ, a cover full size - whichever cover you clicked - any of them)
Settings…, Import EQ File…, Find, Refresh, Go to Current Song, the sidebar, the side panel's tabs, the sections, Back and Forward, and Edit album's tabs and steps
are dimmed: they'd act on the window under the sheet - and Save changes is, unless the sheet is Server settings' own page (the Library's Set up
Navidrome) - and all of them until you're signed in. **While a text field has the
cursor** - Search, Find in the Library, a name - Space types a space and ⌘→ and ⌘← move along the line: they don't
play, pause or skip then (their menu items still do). Forward and Back stay within the song. There's no volume of deadwax's own: the Mac's
volume keys and menu bar volume work, as for any app.

The rest of the differences:

- **Pull to refresh** isn't on the Mac: macOS refuses it in the Mac's layout. **View > Refresh** (⌘R) does what the
  page's pull does on the phone, on every page that has one - and on the Library, an album and a playlist, whose pull
  plays music on the phone (a random album, or the album or playlist shuffled), what their **•••** > **Refresh** does. Refresh is dimmed on a page that has none, while one is
  on its way, and while a sheet is up - unless the page in front inside the sheet has a refresh of its own (Edit
  album's release page).
- **Right-click** a song, an album or a playlist for the menu its **•••** has: a song's row (on an album, a playlist,
  All songs or Search) its own •••'s; an album's tile or row (the Library's albums in Grid or List, Search's, an
  artist's, Downloaded's) the album page's •••; a playlist's row (Playlists, Downloaded's, and the sidebar's) its
  page's •••. Only the page's own Refresh is left out - that's ⌘R on the page.
  An album's right-click, away from its page, starts with **Play** and **Shuffle**, then a line, then the •••'s items
  in their order: Play plays the album from its first song, Shuffle shuffles it - offline, or for an album deadwax no
  longer has, only its songs on this Mac, as the album's page does. Both are dimmed until the album's songs have come.
  They aren't on the album's own page: its •••, and a right-click on the top of it, have neither, as Play and Shuffle
  are its toolbar's.
  An album's or a playlist's menu needs its songs, which deadwax is asked for each time the pointer rests on it: until
  the first answer the menu says Loading - right-click again - unless the album or playlist is downloaded, when the
  downloaded one's menu shows at once. After Edit album writes to an album, or a change you make to a playlist, the
  menu waits for deadwax's new answer, so it never queues songs that have gone. An album deadwax no longer has but
  that's downloaded on this Mac has its page's menu - Add to Queue and Album info, no Add to a playlist, Edit album or
  download items. An artist's row on the Library's Artists has **Pin** or **Unpin** alone in its right-click (see
  [Pins](#pins)). The EQ's correction
  keeps its long-press menu, as a right-click; the event log's lines have none on the Mac (its toolbar's Copy, and
  ⌘C).
- **Add to a Playlist** in a right-click is a submenu: your playlists, as the sheet lists them (the one changed last
  first, only those you can change), then a line, then **New Playlist…**, which opens the sheet with a new playlist's
  name ready to type. Choose a playlist and the songs are added, and the app says so ("Added 11 songs to Late
  night"); if any are in it already, nothing is added yet and the sheet opens on its question, as
  [Add to a playlist](#add-to-a-playlist) has it - when some of them are, **Add Them All** or **Skip those 3**; when
  all of them are, **Add Them Again** or **Cancel** - so nothing is ever skipped, or added twice, without your say.
  While an add is on its way every playlist in it is dimmed. Until deadwax has listed your playlists it says
  **Loading**: right-click again. The **•••** menus, the toolbars' **Add to a Playlist…** and the player bar's still open the sheet.
- **Every cover opens full size.** A click on an album's cover shows it full size, wherever the Mac draws one: a
  Grid tile's, a list's thumbnail (Albums in List, Search, Requests, an artist's songs and albums, an artist you don't
  have, All Songs, the Queue, Downloaded, Settings > Downloads), the album page's, Get's, Info's and Album Info's, and
  Edit album's - its header's, Release's two in the Cover box (the folder's and the pressing's) and each pressing's in
  its list, Artwork's cover and CD art, a track's pictures in Tags, Delete's, Compare covers', and the folder list's
  and Needs a Look's thumbnails. A click on a pressing's cover opens it and doesn't choose the pressing - its title and
  the rest of its row do. It opens on black, filling the window, with ✕ at its top right: a
  double-click zooms in about that point and another goes back, a pinch on the trackpad zooms, a drag moves it while
  zoomed, and ✕ or Escape closes it - a click on the picture doesn't (Edit album's pictures used to close on one).
  **A click on a cover no longer does what its tile or row does.** In Grid a click on the album's name and artist,
  under the cover, lights the tile and a double-click there opens the album; in a list a click on a thumbnail doesn't select the row - its words and other columns do, and
  a double-click on them opens or plays as before. Only a cover that's showing opens: an empty face, or one still
  loading, does what the tile or row does. A dimmed album or song (not on this Mac while deadwax can't be reached) still
  opens a cover it shows - in the side panel's Queue too, where the song stays dimmed and still doesn't play. In a
  sheet - Album Info, Compare covers, a file's every tag - the cover opens over the sheet,
  which stays. At the bottom, on the black, the picture's own size: "3000 × 3000" (nothing while the picture is still
  coming; if it can't come, the size of the one shown, with "· Preview"). A front from the Cover Art Archive - Get's,
  Search's and Requests' covers of albums you don't have, and Edit album's pressings' - shows its 1200-pixel copy at
  once, "1200 × 1200 · Preview",
  then the original as it was uploaded over it when deadwax has fetched it, which can take up to a minute (deadwax
  2.1.72 or later). If the original doesn't come - the Archive is away or too slow, or it's over 30 MB or not a
  picture - the 1200 stays, with "· Preview". A front the Archive has only smaller than 1200 is its whole picture
  already: its own size, no Preview, and nothing more is fetched. Closing the cover stops the fetch. With VoiceOver a
  cover on its own is a button - "Cover of Dummy - show full screen" (Edit album's Release tab's two say their captions
  first: "In the folder, cover of Dummy - show full screen", "This pressing, cover of Dummy - show full screen") - a
  Grid tile's cover a button of its own, and a list row's cover its row's action, **Show Cover Full Screen**. A CD art
  picture and a picture in a track (Tags) are read as before - "disc1.jpg - see it full size", "Front cover - see it
  full size" - while the picture loads and after it fails; once it shows, each is also a button, with **Show Cover Full
  Screen** among its actions. **Artists' pictures open
  too**, the same way: the Artists page's (in Grid and in List), an artist page's own, the side panel's, Search's artist
  rows and Similar Artists'. In Similar Artists the name under the picture opens the artist, and a click just beside
  the circle does too; in the Artists Grid a click on the name lights the artist and a double-click on it opens them
  (a click beside the circle lights them too, and a double-click there opens nothing). Each opens as large as deadwax has it - Navidrome's picture of them as Navidrome
  holds it, or the square Artist Images… saved in their folder - so its own size, with no Preview. With VoiceOver it
  is "Picture of Portishead - show full screen", and a row's action **Show Picture Full Screen**. An artist you don't
  have shows the person mark, which opens nothing, and Artist Images…'s pictures are still chosen by a click.
  Playlists' covers don't open. The phone is as it was.
- **A cover's play button.** In Grid - the Library's Albums, and Downloaded's covers while deadwax can't be reached -
  holding the pointer over an album shows a small square **▶** at its cover's bottom-left. It's dimmed, and a click
  on it does nothing, until the album's songs have come (asked for as the pointer rests, as a right-click's are);
  then a click plays the album from its first song. A click anywhere else on the cover shows it full size (above),
  and the album's name under it opens the album. It goes when the pointer leaves. VoiceOver doesn't read it on its
  own: a Grid album's actions always have **Play**
  and **Shuffle**. Its songs are asked for as VoiceOver lands on it, as the pointer's rest asks them; chosen before
  they've come, either says "Loading" and plays nothing - try again in a moment.
- **Row Size.** **View > Row Size** sets how tall the rows are in every list the Mac draws as its own: **Small** - as
  they've always been, rows 30 points tall with a cover 20 across - **Medium** (40, with a cover of 28) or **Large**
  (52, with a cover of 40). The one in use is ticked. **Make Bigger** ⌘+ and **Make Smaller** ⌘− go one size at a time
  and stop at the ends: Make Bigger is dimmed at Large, Make Smaller at Small. ⌘+ (typed ⌘⇧= on a US keyboard) and ⌘−
  are the menu's keys, so they work wherever the menu does. ⌘= - the same key without Shift, as Finder takes it - works
  too while deadwax's main window is the one in front. All of them change together: Albums and Artists as a list, an
  album's songs, Playlists, a playlist's songs, Requests (whose rows are 34 at Small, with room for a meter), Search's
  table (34 too) and an album you don't have's tracklist. Only
  the rows and their covers grow: the words stay their size, in the middle of the row, and the column headings and a
  disc's heading row keep theirs. The row you've selected stays in view as the rows grow or shrink. A bigger cover
  leaves a playlist's or a request's name the room it had, so at Large Playlists still shows every column in the
  smallest window and beside the side panel, and Requests still fits a window as it first opens. In a short window an
  album's songs box gives way first, scrolling inside, so Properties stays on the page at Large too - and About,
  beside the cover, gives way before the songs do: one row, "About" and **More…**, which stays on the page. Row Size
  is kept on this Mac, as Grid or List is, and is as you left it after you quit; the phone has no Row Size, and its
  rows don't change. All songs is still the phone's page, so it doesn't follow it yet. The side panel's Queue keeps
  its rows 40 tall with a cover of 28 at Small and Medium (since 2 Dec, when every row got its cover), and grows them
  to Large's 52 and 40. A bigger Row Size gives the name column (an album's, an artist's, a song's) a little more
  room at its narrowest, as its cover grows (see Columns).
- **Columns.** In every list the Mac draws as its own, the line between two column headings drags. Hold the pointer
  over it and it lights in the selection's purple, staying lit as you drag it and going out as you let go - lit again
  as the pointer comes back over it (the pointer stays the arrow: the Mac's resize pointer isn't
  offered to an app built this way); drag it, and the column on its left grows by what the column on its right gives
  up, the line staying under the pointer. So to widen a column right of the name - Albums' **Artist**, say - drag the
  line on its left, between Album and Artist, to the left. Each column stops at its narrowest - three fifths of the
  width it first has, and never under 40 points; the name column 160, more at a bigger Row Size; a column that shares
  the room left over (an artist's **In Your Library**) 120 - and a column of a set width (Year, Artist on Albums) at
  its widest two and a half times the width it first has. Only a line between two titled columns drags: never beside
  **#**, Tags' checkbox, or a column of buttons (an album's **•••**, an artist's **Play** and **Open**). A click on a line does nothing, and there's no double-click to
  fit. The widths are kept on this Mac, each kind of list its own: Albums' Yours and All share one, Downloaded's two
  tabs are two, an artist's Top Songs, Your Most Played and Albums are three, and every album's songs share one, as do
  every playlist's. They're as you left them after you quit, and signing out or in as someone else keeps them - they're
  this Mac's, as Row Size is. A narrow window squeezes the columns toward their narrowest without changing what's
  kept: widen it, and they're back as you left them. In a window too narrow for even that, nothing squeezes: the
  columns stand at the widths you left and run past the edge, as every list did before. A drag keeps only the two
  columns beside its line, each at the width it had when you let go - so even in a squeezed list the line stays within
  a few points of where you let it go - and a column the window squeezed that you didn't drag is never kept at its
  squeezed width. **Hiding a column**:
  on Albums, Artists, Playlists, Downloaded, an album's songs, a playlist's songs, an artist's Albums, Requests and
  Search, right-click the headings for every titled column but the name, each ticked while it shows - untick one to hide it,
  the others taking its room - then **Reset Columns** under a line. **View > Columns** has the same for the list on
  the page in
  front. **Reset Columns** puts that list's widths back and shows every column it hid - only that list's, and never
  its order; it's dimmed while there's nothing to put back. The other lists - Edit album's Tags and Release, the
  folder lists, Needs a look, Get's tracklist, People - size their columns too, and their right-click has Reset
  Columns alone. On Playlists, Whose and Changed left out for room aren't offered - in the right-click or View >
  Columns - until there's room for them again. **Requests**' table is one of these lists since 5 Dec: its lines drag
  (never beside its buttons), and every column but Album and the buttons hides. Narrower than its columns, it doesn't
  squeeze them: it scrolls sideways, headings and rows together, the headings staying put as the rows scroll down -
  so beside the side panel it scrolls, and hiding From and Speed makes it fit. While the table is scrolling sideways,
  a drag of the line beside Album keeps Album as wide as you let it go. Where the table fits its page, Album takes
  whatever room the other columns leave. A column you widen stays that wide, so a narrower window may then scroll.
  **Search**'s table is one of these lists too since 5 Dec: its lines drag (never beside its buttons), and every
  column but Name and the buttons hides - **Kind**, **Artist**, **Year** and **In Your Library** - staying hidden
  however wide the window. In a narrow window or beside the side panel the year, then the kind, then the artist still
  make room, at the widths you've left them - so a column you widened makes the next give way sooner - and come back
  once there's room; one left out for room isn't offered in the right-click or View > Columns until it's back, as on
  Playlists. Once its page is narrower than Name at its least and the other columns shown at the widths they have -
  about 530 with nothing widened, In Your Library counting at its 200 - it scrolls sideways as Requests' table does.
  Search stays ranked: its headings don't sort, and a click on one does nothing.
  With VoiceOver on, each heading is read on its own, and a column that sizes can be widened or narrowed 10 points at
  a time with VoiceOver's adjust (as a slider's).
- **Sorting from the headings.** On Albums, Artists, Playlists, Downloaded (each tab) and an artist's Albums, click
  any titled column's heading to sort the list by it; click it again for the other way, and again to go back. A
  column's first click is A to Z for words, **Most First** for Songs, Albums and Plays, **Largest First** for Size,
  **Newest First** for Year, Last Played and Changed, **Longest First** for Length, **Coming
  First** for Downloaded's On This Mac (what's still coming, then what didn't come, then what's here), **Yours First**
  for Whose and In Your Library, and **On This Mac First** for Playlists' On This Mac. The sorted heading has a small
  arrow after its word, pointing up for A to Z and the "first" orders that start small or old (Oldest, Fewest,
  Smallest, Shortest First, and Here First, Yours Last, On This Mac Last), down for the rest. Rows that tie stay in
  the order they had; in an order of this Mac's own (below) a row with nothing in the column - an artist you've never
  played, a playlist never changed - goes last either way. On Albums, Artists and an artist's Albums the headings and
  **Sort** are one order: a click that lands on one of the pop-up's orders (the phone's own) chooses it there, as
  choosing it in the pop-up does - Albums' **Album** A to Z is **Title**, **Artist** A to Z is **Artist**,
  **Year** either way **Year, Newest First** or **Oldest First**; Artists' **Artist** A to Z is **Name** and
  **Albums** Most First is **Most Albums**; an artist's **Year** Newest First is **Newest First**. Any other (Songs,
  Plays, Album Z to A...) is the Mac's alone, kept beside the pop-up's choice, which it leaves as it was: the pop-up
  says it ("Songs, Most First") and has it as a last item under a line, ticked, with nothing above it ticked;
  choosing any item above it - the one chosen before too - goes back to that. **Recently Added** and **Most Played**
  have no column, so no arrow.
  On **Requests**, **Album**, **Artist** and **From** sort within each heading: Downloading, Waiting, Needs Attention
  and Done keep their order and no download leaves its heading - only the rows under each are put in order. Progress
  and Speed don't sort. Requests starts in its own order (each heading's as deadwax lists it), which has no column, so
  no arrow; **Default Order**, under Reset Columns in the headings' right-click and in View > Columns, puts it back, and
  is dimmed while it's the order. A download moves in an order only when its words do (its source, when it moves to
  another) - never as its progress or speed changes - and one arriving under a heading lands in its place there. The
  purple **Another Source** is the first one drawn, whatever the order.
  Downloaded starts on On This Mac, Coming First, and Playlists on Whose, Yours First - the orders they always had.
  Every order is kept on this Mac, after you quit and whoever signs in. The rest of the page follows the list: the
  Grid's tiles are in the same order, ↑ and ↓ move through it, and the lit row stays lit and is brought into view -
  except on an artist's page, which stays where it is. A column hidden, or left out for room, keeps its order without
  its arrow. While its column is hidden, an order no Sort pop-up on the page says - this Mac's own on an artist's
  Albums with no Sort showing, any but the one they start with on Downloaded, Playlists and Requests - is named at the
  end of the status bar: "Sorted by Size, largest first". The other lists - an album's or a playlist's songs, Top Songs,
  Your Most Played, Edit album's lists, Get, Needs a look, People and Search's table - don't sort from their headings. With VoiceOver
  on, a heading that sorts is read as a heading and a button, the sorted one with its order ("sorted, newest first").
- **Escape** closes the sheet in front - its Close, Cancel or Done, so where Close asks before throwing away what you
  typed (Artist images, a playlist's Edit), Escape asks too. Where Close doesn't ask, Escape does nothing
  while you've typed something Close would throw away - Add a person's passwords, Reset password's, Which artist is
  this?'s and Artist images' searches, Choose a source's search words, a new playlist's name: click Close or Cancel
  then. It closes a cover shown full size - whichever cover it is, and only the cover. In the window itself Escape
  goes to one thing at a time, in this order: a
  text field with the cursor (the sidebar's search field's Escape empties it; a page's Find lets the cursor go), then
  the lit row of a list where you pick something to play, open or read about - Albums, Artists, Playlists,
  Downloaded's two tabs, an album's or a playlist's songs, an artist's three lists, Search's and Requests' tables -
  then the side panel, whichever tab shows - then a playlist's Edit, as its Cancel. A list whose lit row is what the
  page beside it shows or edits keeps it: Edit album's folders, Needs a look and People, and the Queue's is the
  panel's (Escape closes the panel there, as before). **Return never confirms a delete or a write** in a question
  deadwax asks: Return is the question's Cancel (Keep editing, Keep it, Keep as it is, Cancel). A text field's own
  Return is as on the phone - New playlist's name field creates the playlist.
- **Closing the window** (⌘W, or its red button) leaves the music playing, as Music's does. Click deadwax in the Dock
  and the window comes back on the tab and page you left, the Library on the page it showed. **⌘Q** quits deadwax,
  and the music stops. While Edit album has changes, or a playlist's Edit has, the window can't be closed - Close
  Window is dimmed and the red button off - until you've finished or thrown them away.
- **No turntable**: there's no Now Playing on the Mac to show it, and Settings' Playback hasn't Now Playing opens as
  or Pause winds the record down. The turntable stays the phone's.
- **Your sign-in** is kept in a file rather than the Keychain - see [Where the Mac keeps your sign-in](#where-the-mac-keeps-your-sign-in).
- **EQ files.** An Equalizer APO setting - a `.txt` from AutoEq, say - comes in five
  ways, each to the preview the phone's Import from Files… shows, For the output playing now (from an EQ page's
  Import… or Paste, that page's output, as on the phone), over whatever page or sheet is up:
  - **File > Import EQ File…** ⌘O, from any page: the Mac's Open panel, for one plain-text file.
  - The EQ page's **Import…** (the phone's Import from Files…): the same Open panel.
  - **Finder's Open With**: right-click a `.txt` > Open With > deadwax. deadwax is offered for a text file but never
    made the Mac's default for one - a double-click still opens TextEdit. It comes to deadwax's one window, never a
    second, and with the window closed, that window comes back for it.
  - **Dropped**: drag a `.txt` onto deadwax's window - or onto the EQ's sheet, a window of its own - or onto deadwax's
    icon in the Dock.
  - **Paste**, the EQ page's button, as on the phone: copy the setting's text anywhere, then click Paste. There's no ⌘V
    for it - Edit > Paste is the text fields'.

  The file stays where it was, unchanged: deadwax only reads it. deadwax may read a file you choose, open with it or
  drop, and write one you save, and nothing else outside its own folder. **Export…** has four items on the Mac:
  **Save the Whole Curve…** and **Save the Correction Alone…** open the Mac's Save panel, the file named
  `<output name> EQ.txt` as the phone's share names it, and write it where you save it; then **Share the Whole Curve**
  and **Share the Correction Alone** hand it to the Mac's Share menu - AirDrop, Mail. The correction alone needs a
  correction, as on the phone (dimmed otherwise). A file saved or shared imports again.
- **Managing on a big screen.**
  - **Edit Album** is a page, not a sheet: Settings' **Edit an Album**, every album folder down its left (**Find**,
    and **All | Needs a Look**) and the folder you pick at its right - its header, **Release | Tags | Artwork | Lyrics
    | Delete** as tabs, and Release's boxes, with **Revert** and **Apply** at its foot. An album page's **Edit** and a
    Needs a look row open this page on that folder. **Tags** is the folder's tracks, each with its tick, beside the
    fields for the ones ticked (**Edit 3 Tracks**, or all of them with none ticked), **Apply to 3 Tracks** at the foot,
    and **See a File's Every Tag…** (or Return) for everything in the file of the row you last clicked. A click
    anywhere on a row ticks it, or unticks it - ⌘-click too - and a ticked row is drawn as a selected one; ⇧-click
    gives every row from the one you last clicked to this one the tick your click left that row with, so click 2 and
    ⇧-click 6 ticks 2 to 6 (a click you took back with **Keep Editing** doesn't count, and after Select All or
    Deselect All a ⇧-click is a plain click); **Select All** beside See a File's Every Tag… ticks every track
    (**Deselect All** once they all are). A right-click or a ⌃-click on a track ticks nothing. The row you
    last clicked, or reached with ↑ ↓, keeps an edge round it; a double-click opens nothing, and Space is still Play or
    Pause. "Tick tracks to edit only those." says so under them. **Artwork** the Cover box
    (**Get Cover**, **Compare with This Pressing…**) and the CD art box (**Get CD Art**); **Lyrics** the count and **Get
    Lyrics**; **Delete** what goes, with **Delete Permanently** at the foot and the same question as on the phone.
    While it has changes, or an Apply runs, there's no Back, and another folder, another album's Edit or a tick that
    changes which tracks Tags edits asks **Discard changes?** first - once for a ⇧-click's run, or for Select All.
  - **Right-click a folder** - in Edit an Album's list, or an album in Needs a look's - for **Open Album**, **Copy
    Path** and **It's Fine as It Is**. Open Album is there for a folder tagged with a release: its album's page opens
    over the list's page, which stays as you left it under it (Back returns to it, anything typed still there); when
    Navidrome doesn't list the album yet, "Navidrome doesn't have this album yet." is said over the player bar, as a
    short failure is. Copy Path copies the folder's path under the library, the words the editor's header shows. It's
    Fine as It Is (with Edit albums and Look after the library) marks fine the folder's issues still outstanding -
    without opening it: in Needs a look its row says Marked fine, in Edit an Album's list its issue count leaves the
    row, and the sidebar's count follows - and is dimmed with none, while deadwax can't be reached, or while the editor
    is writing to that folder. The list of tracks in Tags has no right-click: its clicks are its ticks.
  - **Release, on the Mac** (the phone's Release is as it was). **The foot's line** beside Revert and Apply says the
    most pressing thing: what went wrong with an Apply, or with working out what it would do (red); after an Apply that
    ended with problems, "1 problem - see What Apply Does" (amber, never green); what an Apply did (green); the
    problems What Apply Does found, as "2 problems - see What Apply Does" (amber) - the count is always the number of
    problems What Apply Does lists just then, each once (a problem the Apply ended with that the next preview finds
    again is one line); "Working out what Apply would do…"; else the tab's own line. Beside a
    problems line, **Show** scrolls the tab to What Apply Does, where each problem is said in full. Tags' foot says the
    same, but its problems stay beside its fields. **The pressings** list five, then **Show 7 More Releases** - the
    folder's own pressing and the one you chose are always shown, and a new search folds the list again. Each pressing
    is its cover, its title, its facts, and a third line of its label, barcode and - for a set - the tracks on each disc
    ("3 + 3 + 3 + 2"); the track count stays at the right. The pointer (and VoiceOver) has the whole row, with its
    status, full date, packaging and disc titles. A click on a pressing's cover opens it full size and doesn't choose
    it (see Every cover opens full size, above). **Tracks**, under Pressing:
    the chosen pressing's tracks beside your files, as deadwax paired them - "10 tracks · 10 files · all within 2 s"
    only when every length was compared, or "… · 2 differ" with only the lines that need a look: a file 3 s or more
    longer or shorter than its track, in amber with how far ("+4 s"), and "another version?" when it's off by 15 s and
    8% of the track or more; **No file** for a track none of your files matched; **No track** for a file matched to no
    track. A length that isn't known (MusicBrainz has none, or your file's couldn't be read) is never counted as a
    difference: the line says how many, "3 lengths unknown" (or "lengths unknown" when none is known), and **Show All
    Tracks** - the whole table (#, Title, Length, Your File, Its Length) - shows a dash in its place. "Reading your
    files…" shows until your files' lengths are in, and again while they're read after an Apply or a gap; if they
    can't be read, the box says so - with **Look Again**, unless the editor already says it over its tabs with its
    own: one Look Again on the page. Tags does the same, and Delete says it in words alone, leaving Look Again to the
    line over the tabs. **What Apply Does** says each tag once: "date 1980 → 2003" when
    the change is the same on every file, "date 1980 → 2003 on 3 files" when it's the same but only on some of them,
    "title on 10 files" when it differs from file to file, a MusicBrainz id by its name alone; **Show Every Change**
    adds each file's list under it. With two or more issues in Needs a Look and
    Look after the library, each has **It's Fine** at the end of its line, marking that one issue alone (on the Needs
    a look page too; deadwax 2.1.70 or later keeps the ones marked before). None of this is remembered: another album opens with the list folded, Tracks short and each file's changes shut.
  - **Manage's pages** - Needs a look, Server settings and each of its groups,
    People and a person's page - sit in the middle of the page at the same readable width as an album's, scrolling
    with the pointer anywhere across the page. **Library Care** (In nobody's library with it) and the **event log** are
    the Mac's own pages, across the whole page: their buttons in the toolbar, their counts in the status bar.
  - **Tab** goes to the next field, and **Shift-Tab** back, in the order they're drawn: Edit album's Release and Edit
    tags, People's Add a person and Reset password. Past the last field (or before the first) Tab is the Mac's own.
  - **Return in a field never applies, saves or deletes** there: Apply, Save changes and Delete permanently are clicks.
    In Add a person and Reset password, Return goes to the next field; in People's Unlock, it unlocks; in Choose a
    release, it searches. Change password is as on the phone: Return in its last field changes it.
  - **File > Save changes** ⌘S is Server settings' **Save Changes**, the same as clicking it: on while a Server settings
    page is in front with something unsaved; dimmed while nothing is, while a save is on its way, with deadwax out of
    reach, and with another page or sheet in front.
  - **Edit album's keys.** With Edit album the page in front - Edit an Album's, or Needs a look's - File's ⌘S is the
    foot's purple button, named as it is: **Apply** on Release, **Apply to 3 Tracks** (**Apply to All 10 Tracks**) on
    Tags. It's on exactly when that button is, and dimmed when it is - while Apply works out what it would do, while
    anything is being written - and under **Discard changes?** and any sheet. It's never anything else: on Artwork,
    Lyrics and Delete it reads **Apply**, dimmed (never Get Cover, Get Lyrics or Delete Permanently), and so it does
    once Apply has become **Next Album**. It stays on while a field has the cursor: ⌘S types nothing. View's **Release**
    ⌘1 to **Delete** ⌘5 show the tabs by number - ⌘5 is always Delete, dimmed for an account without it, as a tab not
    offered is - with what's typed kept, as clicking a tab keeps it. **Previous Album** ⌘[ and **Next Album** ⌘] are
    ‹ and Skip › while you work through Needs a look, dimmed when they are and asking **Discard changes?** first as they
    do; outside it (Edit an Album's own list) they're dimmed, and ↑ ↓ in the list step folders.
  - **The event log's lines** are selected as a Mac list's rows are: click a line, ⌘-click to add another, ⇧-click for
    a run of them, or - once a line is selected - **Edit > Select All** ⌘A for every one. **Edit > Copy** ⌘C copies
    them as they're shown - each line's time, level, part and words, one to a line, newest first - ready to paste into
    Notes or a message. Edit > Copy is dimmed with no line selected; the toolbar's **Copy** takes the lines selected,
    or every line shown when none is. A line has no right-click menu.
  - **A run and ⌘Q.** While a Library care run (or Re-time saved lyrics) is under way its page says what quitting
    does: "Quitting deadwax stops the run - open deadwax again, and Get covers carries on." (Get CD art or Get lyrics
    for theirs; "Quitting deadwax stops it - open deadwax again, and running it again carries on." for Re-time). ⌘Q
    doesn't ask first: deadwax's own Quit could ask, but quitting from the Dock, by logging out or restarting can't
    be asked about in an app like this one, so the page says it instead - and the run stops there. Started again, a run
    takes only the albums still without, and Re-time leaves an album already at the lead as it is.
- **The Mac's Now Playing** - in Control Center and the menu bar - shows the song, its artist and cover, and whether
  it's playing or paused; its buttons, the keyboard's media keys (F7, F8, F9) and AirPods' presses play, pause and
  skip, as the lock screen's do on the phone.
- **Picking up where you left off** calls the Mac "Mac", as the web app does for Safari on a Mac: play on the Mac,
  and the phone's notice says "Picked up from your Mac".
- **The Mac's own words.** Where the phone says this phone, the Mac says this Mac: Settings' **This Mac** (the
  phone's This phone), Downloads and Download your library ("Waiting for space on this Mac", "Downloads stay on this
  Mac when you sign out."), an album's and a playlist's download lines, Album info's **On This Mac**, the offline
  banner ("Offline - showing what's on this Mac", then "Join a network to play what isn't on this Mac." - a Mac has no
  Airplane Mode), Pull to shuffle's "songs on this Mac", Lyrics' "not on this Mac", Change password's and
  Normalization's lines. Where the phone says to close deadwax from the app switcher and open it again (downloads it
  can't read, the EQ), the Mac says to quit it. The EQ calls the Mac's own speakers **Mac speakers**, with a speaker
  for their picture - their EQ the same one the Mac kept before, under another name - and its Import from Files… is
  **Import…**. The address screen says macOS 15 or later asks about the local network, and when deadwax can't be
  reached the words point to the Mac's **System Settings > Privacy & Security > Local Network** - on macOS 15 or
  later: macOS 14 has no such switch, and never asks. **Settings > This Mac > Debug…** says "This install doesn't
  expire: a Mac keeps opening deadwax without installing it again." - see below - or, for a build installed with a
  provisioning profile (`install-mac.sh --allow-profile`), the date it runs out.
- **Sleep.** Playing when the Mac goes to sleep - the lid closed, Apple menu > Sleep, or asleep by itself when left -
  pauses the music, and the Mac wakes with it paused at the same place: nothing plays until you press Play, which goes
  on from there - never music out of a laptop opened in a meeting. With the lid closed on an external display the Mac
  doesn't sleep, so it plays on.
- **Headphones out.** Unplugging headphones, AirPods or a Bluetooth speaker disconnecting, a USB DAC pulled out: the
  music pauses, as on the phone. Choosing another output yourself (the menu bar's Sound, say) doesn't pause.
- **Download over** (Settings > This Mac, and Settings > Downloads) is **Wi-Fi or Ethernet Only** (the default) or **Any Connection** - "Downloads
  use Wi-Fi or a cable alone - never a hotspot or Low Data Mode." and "Downloads use a hotspot too, when this Mac is on
  one." Under it the Mac says "On Wi-Fi or Ethernet now." (a cable counts as Wi-Fi), and on a phone's hotspot -
  over Wi-Fi, a cable or Bluetooth - "On a hotspot now - downloads wait until you're off it." A download waiting for
  it says "Waiting for Wi-Fi or Ethernet". It's the same setting the phone keeps, by its Mac names.
- **Only while charging** reads where the Mac's power comes from: plugged in, your library downloads; on battery it
  waits ("Waiting for the Mac to charge") until you plug in. A Mac with no battery (a Mac mini, an iMac, a Studio) is
  always plugged in, so it never waits. Debug's Power says "Plugged in" or "On battery".
- **A long run keeps the display on.** A Library care run, or Re-time saved lyrics, keeps the Mac's display awake
  while its page is in front, as the phone keeps its screen on, until the run ends.
- **Work goes on out of sight.** A download or an apply (Edit album's, say) carries on at full speed while the window
  is hidden (⌘H) or covered by other apps - macOS doesn't slow it down. So does a Library care run or Re-time while
  its window is covered. Hiding deadwax or minimizing its window may count as the app going to the background, as
  switching apps does on the phone - only a Mac can tell - and then a run stops after the album it's on and says so,
  as on the phone: running it again carries on. A download still lets the Mac sleep when it's left alone, as it would anyway (a MacBook downloading a whole library
  on battery isn't kept awake for hours); a run or an apply keeps it awake until it ends.
- **Clicks, not taps**: where the phone's words say tap, the Mac's say click - "Couldn't open it - click to try
  again." in Requests, "Click the cover to see it full size." in Edit album, Settings > Getting Albums' **When I click
  Get**, the Library's downloaded playlists, Debug's test sounds. After People's permissions are saved: "Saved - Sam
  has them from the next thing they do in deadwax." The note after a force quit says "force quit", not the app
  switcher.
- **Still the phone's words**: in Debug (an admin's), some of the audio engine's rarer errors, which say "phone" or
  "iOS".

That is the last of the Mac app's planned builds. What comes next is what its checks find - tables in place of Needs
a look's or People's lists, say, if [457](#the-mac-apps-managing-checks-452-458) finds the lists don't read well wide.

### What the Mac needs

- **A Mac with Apple silicon** (M1 or later), on **macOS 14 or later**.
- **Xcode 16 or later**, opened once, with your Apple ID added (Xcode > Settings > Accounts) - steps 2 and 3 of
  [Once](#once). No iPhone is needed, nor any Simulator.
- **Your team in `ios/Config/Local.xcconfig`** - step 4 of [Once](#once): `ios/scripts/install.sh` writes it the
  first time you run it, or copy `Local.xcconfig.example` and put your team id in it. If you already install on the
  phone, it's there. install-mac.sh signs with that team.
- **About 4 GB free**: the build's own files are about 1 GB, and Xcode needs room on the way there.

### Installing it, and again for a new build

```
~/Developer/deadwax/ios/scripts/install-mac.sh
```

It pulls the latest code, asks GitHub whether the app's checks passed on it (they build the Mac app too) and asks
you before building one that failed or is still running, then builds the Mac app (Release, for Apple silicon) and
checks what it made: signed, in the App Sandbox, allowed out to the network and to open and save a file you choose, with the
app's id, and with no provisioning profile in it - one Xcode added after all would make the app stop opening when it
ran out, so install-mac.sh stops there and installs nothing, saying how to be rid of it (`--allow-profile` installs
it anyway). If deadwax is open, it asks "deadwax is open - quit it to install the new one? (If it's playing, the music
stops.)": on yes - or Enter - it asks deadwax to quit, as ⌘Q would - never by force; on no it stops and installs
nothing. `--quit` quits it without asking; `--yes` never does. Then it copies the new app to
**`~/Applications/deadwax.app`** - your own Applications folder, never the Mac's - keeping the old one until the
new one is in place, and opens it. It ends with the version, how long it took and the free space before and after:
`Installed deadwax 0.13 (13) in ~/Applications - it doesn't run out`.

| option | what it does |
| --- | --- |
| `--no-pull` | builds what's checked out, without `git pull` |
| `--yes` | doesn't ask about GitHub's checks: builds even if they failed or are still running. Only that - it never quits deadwax for you |
| `--quit` | quits deadwax if it's open without asking (which stops the music) |
| `--debug` | builds Debug instead of Release |
| `--dry-run` | says what it would do - the build, the quit, the copy, the open - and does none of it |
| `--allow-profile` | installs a build Xcode signed with a provisioning profile after all - which then stops opening when the profile runs out, until install-mac.sh runs again. Without it, such a build isn't installed |

The build happens in `~/Library/Caches/deadwax-build-mac`, and the last build's whole log is `last-build.log` there.
Deleting that folder only means the next build starts afresh.

**It doesn't run out.** The Mac app is signed with your team and no provisioning profile, so - unlike the phone's
free install - it opens for as long as you like, and takes none of a free account's three devices. Run
install-mac.sh again only for a new build. Everything the app keeps - your sign-in, settings, downloads and EQ - is
in its own folder, `~/Library/Containers/net.lizardlounge.deadwax`, so a new install keeps it all. Deleting the app
leaves that folder; deleting the folder too (with deadwax quit) starts it afresh.

**The first time it opens**, macOS may ask a few things:

- **"deadwax would like to find devices on your local network"** (macOS 15 or later - macOS 14 doesn't ask):
  **Allow**, as on the phone - deadwax at a `192.168.…` address or a name on your network can't be reached without it.
- If macOS says it **can't check deadwax for malicious software**, or that it **can't be opened**: an app you built
  yourself shouldn't be stopped, but if it is, open **System Settings > Privacy & Security**, and under the message
  about deadwax choose **Open Anyway**.
- The first time install-mac.sh quits deadwax for you, macOS may ask whether **Terminal may control deadwax**: OK lets
  it ask deadwax to quit. If you said no, install-mac.sh says so - quit deadwax yourself (deadwax > Quit deadwax) and
  run it again, or allow it in System Settings > Privacy & Security > Automation.

Then deadwax's address and the sign-in, as in [The first time you open it](#the-first-time-you-open-it).

### Where the Mac keeps your sign-in

On the phone, the session deadwax gives you at sign-in is kept in the Keychain. On a Mac the Keychain would need a
provisioning profile, and a free account's runs out after seven days - so the Mac keeps it in a file in the app's
own folder:

```
~/Library/Containers/net.lizardlounge.deadwax/Data/Library/Application Support/deadwax/sessions/
```

one file for each deadwax address you've signed in at, named after the address, that only your account on the Mac
can read or change (`-rw-------`, in a folder only you can open). It holds the session and nothing else: **your
password is never kept**, on the Mac as on the phone. **Sign Out** (Settings > Account) deletes that address's file
once deadwax has answered it, as the phone's Sign out clears the Keychain. When your sign-in ends some other way - it
ran out, or an admin reset your password - the session ends on deadwax, so the file left behind opens nothing, and
signing in again replaces it. Deleting the file yourself, with deadwax quit, signs the Mac out.

The `sessions` folder is kept out of Time Machine (deadwax marks it so each time it saves a sign-in), as the phone's
Keychain item is kept to that phone: a backup restored to another Mac brings everything of deadwax's but the sign-in,
and you sign in again there. The rest of the app's folder - settings, downloads, the EQ - is backed up as usual.

Looking in that folder from Terminal (`ls`, or deleting the file), macOS may ask whether **"Terminal" would like to
access data from other apps**: **Allow** is right - it's deadwax's own folder you're asking to see, and deadwax
itself never needs that. If you chose Don't Allow, macOS remembers it, and `ls` says "Operation not permitted": that's
macOS keeping one app's data from another, not a missing file.

## The first time you open it

The sign-in is one screen (one dialog on the Mac) since the build after the phone went flat (still 0.13): **Where
deadwax Is** - the address and **Check** - then **Who You Are** - your name, password and **Sign In**. Sign in stays
dim until Check has found deadwax at the address in the box; change the address and it's dim again until you Check
it. While a sign-in is on its way (**Signing In…**), the address and Check are dim too: the sign-in goes to the
address it was pressed for, and they're back as soon as it answers. With logins off, Check alone opens the app.

1. **deadwax's Address**: the address you open deadwax at, by IP (`192.168.1.20:8090`) or by name.
   `http://` is assumed when you don't type it, and a pasted web-app link (`.../player/`) works too.
   **Check** asks deadwax whether it's there, and the address is kept only once it answers. The first
   time, iOS asks to let deadwax **find devices on your local network**: say yes. Give the address deadwax
   answers at itself: the app follows a redirect only within that address - the same `http://` or `https://`, name
   and port - since every request carries your sign-in (and a sign-in or Change password your password). A proxy
   that sends `http://` on to `https://`, or one name on to another, is refused, so Check fails at that address;
   type the `https://` address (or the other name) instead.
2. **Sign In**, when logins are on: your Navidrome user name and password, as on the web app (a
   password manager can fill them in). The password isn't kept on the phone. Only the session
   deadwax gives back is kept, in the Keychain, for that address (on a Mac, in a file of the app's own - see [Where
   the Mac keeps your sign-in](#where-the-mac-keeps-your-sign-in)). With logins off there's no sign-in,
   and the app opens on the Library.

From then on the app opens straight into your music. It keeps who deadwax last said you are, so it
opens at once and asks deadwax behind it: if your sign-in has ended, the sign-in comes up over the
app, and if deadwax doesn't answer, the app stays open (Settings > About says it couldn't check). Only a phone that
has never been let in at that address waits for deadwax; if it doesn't answer, that one says "Can't
reach deadwax. Check you're on the right network (or your VPN is on) and try again.", with **Try
Again** and **Change Address**, and tries again by itself whenever you come back to the app.

A play made while deadwax can't be reached isn't lost: it's kept on the phone with the time you played
it, and sent - oldest first - as soon as deadwax answers again, so Navidrome (and Last.fm or
ListenBrainz behind it) count it.

If your sign-in ends while you're using the app (it ran out after 30 days unused, an admin reset
your password, or your password was changed from another device), the sign-in comes up over the
app with deadwax's reason, Now Playing closes, and the music plays on underneath. Signing in again as
the same person carries on where you were. Signing in as someone else starts afresh: nothing of the
first person's queue stays.

The app has four tabs, **Library**, **Search**, **Requests** and **Settings** (a gear - the web app's tab of that
name), along a bar at the foot of the screen: square, the full width, flush with the bottom edge, black with a thin
line along its top. The tab you're on is purple, with a short purple line over it on the
bar's top edge; the others are grey. Requests carries a small purple count over its icon's top right corner, of the
downloads on their way, as on the web app, and none when there are none. Tapping the tab you're on goes back to its
first screen, or to the top of it. Once something is playing, the mini player is the top of the tab bar: one solid
block with the tabs, a thin line between them (see [Playing](#playing)). Every screen scrolls far enough for its last
row to come up above the whole block. While the keyboard is up, the tab bar and the mini player both stay under it.
VoiceOver reads the bar as a tab bar, the tab you're on as selected, and Requests with its count ("Requests, 2
arriving"); at the largest text sizes its words stop growing, and holding a finger on a tab shows it large.

Everything is squarer since the build after app 0.11's Search (still 0.11): album covers have the smallest of
corners, everywhere they're drawn - the album page, Now Playing, the tiles and the rows - and the notices, cards,
buttons and chips small square ones. The mini player is square, as the tab bar it sits on. Artists' pictures and
the avatar stay round.

**The phone is flat** since the build after the Library's one-row top (still 0.13): it is drawn as Now Playing is,
words and glyphs straight on the page with thin lines between things, and nothing grey laid on top. Four kinds of
thing keep a face: the purple button (and the red ones, **Cancel Download** and **Forget This Output**), a sunken
track (the EQ's sliders, a download's meter), a picture, and anywhere you type - every field is still a box. Any
other button is its words or its glyph in purple, as tall as before, fading while your finger is on it. A card (a
download on Requests) has no panel, a thin line under it; a group (the EQ's Correction) is a grey heading over its
rows - Info's (since 2 Dec) a white, larger one, with more room above it. A switch or a strip of choices (the Library's pages, the Now Playing sheet's Queue, Info and
EQ) is words over a thin line, the chosen one white over a short purple line. A chip (an album's In your library) is
coloured words, a dot before the green, amber, red and purple ones. The mini player and the tab bar are black under a
thin line. Menus, toggles, the count on Requests' tab, covers, the scrubber and Now Playing are as they were, and the
Mac's look is unchanged.

The app's words are in **M PLUS 1**, on the iPhone and the Mac, since 1 Dec's build (still 0.13): every screen's
titles, rows, buttons and notes, the navigation bars' titles, and the search fields. Its readouts are in **M PLUS 1
Code**, the same family's fixed-width face: the numbers the new look draws as data (a song's length, its number on
the album, the time left in the Queue on the iPhone, a download's progress in Requests), and the ones that change as
you watch them - the clocks under the scrubber and in the player bar, the speeds in Requests and the Mac's status bar,
the EQ's values (deadwax's own preamp too), Library care's last scan and Debug's measurements. Every M PLUS 1 Code
character is the same width, so a number that changes keeps its place as it counts. M PLUS 1's own figures are all one
width too, so a count inside a sentence - in M PLUS 1, as the new look draws it: "Downloading - 4 of 12 songs",
Settings > Downloads' amount and counts while songs come, an album's download line, the Mac Queue's time left - holds
still as well, and so does the size of this device's downloads in Settings, in M PLUS 1 since 2 Dec. A readout beside
words sits on the same line as them. Since 2 Dec's builds a row of facts - a label and its value, in Info, Album info,
the Mac album page's Properties, Settings (About's versions, this device's downloads and, on the Mac, its free space)
and a track's every tag - has one face: every value in M PLUS 1, as its label is, a number, a code or an id as much as
a word. Edit Album's Delete too: on the iPhone its Tracks row, on the Mac the count and "and 2 other files:" at the
top of its grey box. What stays in M PLUS 1 Code is a folder or file path, a file's name (a track's File name, and
the other files' names under Delete on both), deadwax's address (in Settings and on the sign-in screen) and the EQ's
preamp, which ticks as you drag a band. Lines are
spaced as the design draws them, 1.35 times the text's size (M PLUS 1's own would be 1.45), on iOS 26 and macOS 26 and
later - except in text iOS draws itself: the navigation bars' titles, the search fields, the segmented controls and,
most likely, the boxes you type in keep the font's own, taller line. On an older iPhone a title or note that wraps
sits a little further apart everywhere. Lines are taller than in the 25 Nov build: words' lines about 11% and a
readout's alone about 20%, so a row as tall as its text (Info's facts, a note, a description, Now Playing's times) is
a point or two taller - as the design draws it. (Until 25 Nov the app was in Noto Sans, the web app's face, which the
web app keeps; from 25 Nov to 1 Dec in another pair.) Both faces cover Latin with every European language's accents,
Vietnamese, and Japanese - the kana and some 5,300 kanji drawn in the faces' own design, so a Japanese title matches
the rest; a rarer kanji is drawn in iOS's own face, partway through the title. Neither face has Greek or Cyrillic:
those, like Korean or Arabic, are drawn in iOS's own face, a letter at a time. Both grow and shrink with your text size as iOS's own did. A few things are still in iOS's
face: the symbols, the menus, alerts and swipe buttons (iOS draws those itself), and ids, paths and versions on screens
the new look hasn't redrawn, which keep the phone's monospace. **Bold Text** (the iPhone's Settings > Accessibility >
Display & Text Size) makes iOS's face heavier, but not M PLUS 1 or M PLUS 1 Code.

## The Library

The Library opens on its pages, side by side: **Albums**, **Playlists**, **Artists** and - without a
library of your own - **Songs**. Its top is one row: the **magnifying glass** (Find - below) at the left, the
**•••** at the right - two bare white glyphs - and between them a switch with a word for each page, in the order you
keep (Edit order - below), a thin line under them; the page you're on is white over a short purple line, the others
grey. Tap a page's word to go to it, or swipe left and right between the pages, the purple line following you. The
switch's words grow with the text size, up to the tab bar's largest; where the pages don't fit across beside the two
glyphs with room between their words (four pages - logins off - on most phones at the standard text size; on a
narrow phone, Yours' three at the two largest standard sizes and All's at the largest), the switch moves onto a row of
its own under them, rather than cut a word short; the two glyphs stay on the top row. The row is the Library's own,
on the page's black just under the status bar and the Dynamic Island: the app reads from the screen how much of the top
they take and brings the row down below them (an admin can see the numbers in Settings > This Phone > Debug's Library
**Row** line). iOS's own bar isn't over the Library's pages; the pages you open from them - an album, an artist,
Downloaded, All songs - have it, with their title and the way back. The Library opens on the first page each time the
app starts, and when someone else signs in; after that it stays on the page you left it on. Tap the Library tab while
you're on it, and the page goes back to its top.

Under the top each page has its own quiet line, all words, nothing boxed: how many there are ("3012 albums"), then -
on Albums and Artists - its order, in purple (tap it to choose another), or on Playlists **New Playlist…**. At the
end of Albums' line are its **grid** and **list** marks, and - with a library of your own - every page's line ends
with **Yours** and **All** (below). Each of those is grey until it's the one chosen: the layout showing and the side
you're on are white over a short purple line, the same line the switch above marks its page with (and VoiceOver says
"selected"). Purple words on the line are only ever something to tap that opens or goes somewhere: the order, with
its little arrow, and **New Playlist…**. Where a line is too long for the phone's width
(a long order, a big count, Find's "12 of 140", a larger text size), the count gives way first - "140 · Recently
added", the number without its word (VoiceOver still says "140 albums") - and only where even that is too long does
the line's end move onto a line of its own under the words, at the right, the count saying its word again. The
order's words are never shortened, and no word is ever cut.

**Find** is hidden until you tap the magnifying glass: then its field comes up under the top, for the page
you're on ("Find in albums", "Find in playlists"...), with the keyboard up. Each page keeps its own words while
Find is open - swipe to another page, or tap its part of the switch, and the field shows that page's. **Cancel**
puts Find away and clears the words of every page, so no page is ever left filtered with Find hidden. The keyboard's
Search key puts the keyboard away and leaves the words. At the larger text sizes, holding a finger on the
magnifying glass or the ••• shows it large.

With logins on, **Albums** is **Your Albums**: the albums in your library, as the web app's Library has them
([sharing deadwax](sharing.md) says how an album gets there), and **All**, at the end of the page's line, shows the
whole collection's instead: its Albums, Artists and Songs as the pages, and **Yours** your own again. Yours | All shows
while the Library is on your albums and deadwax can be reached - and stays while you're on **All** when deadwax drops
out: All keeps its pages, showing what the app already has, until you tap **Yours**. On Yours it's put away until
deadwax is back. With logins off, and for the break-glass `deadwax` sign-in, Albums is the whole
collection. **Playlists** is your playlists (see [Playlists](#playlists)), **Artists** the artists of
your albums (see [Artists](#artists)), and **Songs**, with logins off and for the break-glass sign-in, every
song in the collection (see [Songs](#songs)). With logins on there's no Songs page: Navidrome can't list
your library's songs alone, so every song is the collection's: Songs is a page of **All**, never beside your own
albums.

**The •••** at the top's right (VoiceOver reads it "More for the Library"):

- **Shuffle**: your whole library, shuffled - see [Shuffling your library](#shuffling-your-library). Until
  it's ready it reads "Getting Ready…", dimmed.
- **Downloaded**: what's on this phone (below), opened over the Library. While deadwax can't be reached the
  Albums page is Downloaded itself, so this is **Your Albums** (or **Albums**) instead, the way back to the list.
- **Refresh**: your albums, your playlists and the artists asked for again now - and the Songs page, once
  you've opened it, from its top.
- **Edit Order**: the pages as rows - drag them by their handles into the order you want, and **Done**. The
  Library opens on the first, and this phone remembers the order. A page that's new since you last
  arranged them (Artists and Songs, for an order arranged before they came) joins at the end. With logins
  on, Songs isn't a page, so it isn't listed, and keeps its place for a sign-in without a library.

The orders and Grid or list moved into the ••• when Artists joined, and Playlists' **+** became the •••'s New
playlist when the top got its magnifying glass. In the redesign they came out again, onto each page's line, and All
music became **Yours | All**. For a day the top was "Library" over a row of buttons, Downloaded the last of them;
now it's the one row again, and Downloaded is back in the •••.

On the Albums page:

- **Grid or list**: the list mark at the end of the page's line switches to rows, the grid mark back to
  covers. It starts as a grid, and this phone remembers your choice - apart from a Mac's.
- **The order** (on the page's line): **Artist** (the first time), **Title**, **Recently Added**,
  **Year, Newest First** or **Year, Oldest First**, under headers: the first letter (names that don't
  start with a letter come last, under #), the month it was added ("Date Unknown" when deadwax
  doesn't know), or the year ("No Year"). In Your albums, Recently added means when the album came
  into your library; in All albums, when the collection got it. This phone remembers the order.
- **Find** (the magnifying glass) keeps the albums whose title or artist holds every word you type, in any
  order and anywhere in a word ("eat" finds the Beatles). The count above the albums then says "12 of
  3012 albums". Each page keeps its own words in Find.
- **The index** down the right edge, once a list has 50 albums or more: A to Z and # for Artist and
  Title, decades for the two Year orders. There's none for Recently added, or while you're finding.
  Touch or slide along it to jump - even while the list is still gliding from a flick: the touch stops it and
  jumps.
- **New** marks an album that came into your library and that you haven't opened yet, here or on the
  web app. Opening it clears the mark, on both.
- **Tap an album** to open its page. Nothing plays from a tap, nor from the Library itself but the pull and the
  album's own menu.
- **Touch and hold an album** - a cover, a row, an album on an artist's page or in Search - for its menu, iOS's own:
  **Play** and **Shuffle** first, then a line, then what the album page's **•••** has, in its order (**Add to Queue**,
  **Add to a Playlist…**, the download items, **Pin**, **Album Info**, **Edit Album** for someone who may edit
  albums). Play plays the album from its first song, Shuffle shuffles it - offline, or for an album deadwax no longer
  has, only its songs on this phone, as the album's page does. The album's songs are asked for as you press, so the
  menu says **Loading** under a dimmed Play and Shuffle until they come - at once for an album downloaded to this
  phone; if it's still Loading when it opens, let go and touch and hold it again. **Add to a Playlist…** opens your
  playlists, as the •••'s does. A tap still opens the album, and the Library's pull still plays a random album.

The list is kept on the phone, so the Library shows at once when the app opens, and is asked for
again when it's more than a minute old, each time the Library comes into view; ••• > Refresh asks now.
If deadwax can't be asked, the list stays as it was, under "Couldn't update this list - showing it as it
was." deadwax lists at most 10,000 albums; past that, the Library says "Showing the first 10000 albums -
deadwax reads at most that many."

An empty Your albums says "Nothing in your library yet.", with **See All Music** to add some from
the collection. (Its words mention Search and Get: those are the web app's, for now.)

### Pins

Pin an album or an artist and it stays at the top of the Library's Albums or Artists page, in the order you give it,
whatever order the page is in. Pins are deadwax's, kept for you: the same ones as the web app's Home and Library and
the Mac's sidebar, so one pinned on any of them is pinned on them all.

- **Pinning**: the **pin** at the right of an album's or an artist's top row - a bare glyph, filled once it's pinned
  (VoiceOver reads it "Pin", then "Pinned" or "Not pinned") - or **Pin** in that page's **•••**. Tap it again, or
  **Unpin**, to let it go. An album you don't have can be pinned too, by the pin at the top of its page, keyed on the
  pressing chosen there, as the web app does - it opens once deadwax has that pressing. A pin shows at once and is
  sent to deadwax as you tap; if deadwax won't keep it, it goes back and the notice says why ("Couldn't pin Dummy.
  …"). The pin is dimmed while the page is still loading, and for an album or artist gone from the collection.
- **On Albums and Artists**, with something of that kind pinned, the page starts under its line with **Pinned** and
  **Edit** in purple at its end, then the pins drawn as the page is - covers in Grid, rows in List, artists as rows -
  then **All Albums** (or **All Artists**) over the whole list in its own order. With nothing of that kind pinned the
  page is just as it was. Pins show on **Yours** and on **All** - over an empty list too - and the line's count is
  still the list's. Once you type in Find the pins are put away, so Find looks only in the list (tapping the
  magnifying glass alone leaves them where they are); clear what you typed and they're back. The pins come with the
  page: the phone keeps each person's from last time and shows them at once, and deadwax's answer - asked each time
  the page shows, and when the app comes back to the front - puts any change in place. Only the very first time
  someone opens the app on a phone do they arrive a moment after the page. Until deadwax has answered, the pins from
  last time are only shown: **Edit** waits, dimmed, until deadwax has answered (if it can't be asked, until it can),
  so an order changed on another device since is never undone from this one.
- **Edit** turns the pins into rows, each with a red **−** to unpin it and a handle (three lines) at its end to drag it
  into place; **Done** saves the new order and anything unpinned in one go. Nothing is sent before Done, and nothing
  you did in Edit is lost before it: typing in Find puts Edit away with the pins, and clearing it brings Edit back as
  you left it. A drag the phone takes away (a call coming in, Notification Centre) puts the rows back where they were.
  VoiceOver has Move up, Move down and Unpin on each row. If deadwax won't keep the change, "Not saved." and why show
  under the pins. A pin made while Edit is open, on this device or another, joins its rows at the top once the phone
  has deadwax's word of it - as soon as deadwax has kept one made here, and the next time the page asks for one made
  elsewhere - and Done saves it wherever you leave it.
- **A pinned album that won't open** keeps its name, dimmed, with why in place of its artist: "Removed from the
  collection" for one deadwax deleted ("Removed from your library" with logins off), "Can't be found right now" for
  one whose folder isn't there just now, "Not ready to play yet" for one Navidrome hasn't listed (or one you don't
  have yet). Tapping it says so ("Dummy: Removed from the collection.") and opens nothing; Edit unpins it.
- **While deadwax can't be reached** the pin controls and Edit are dimmed: nothing is sent. A **Done** tapped then
  keeps Edit open with your changes and says "Not saved. Can't connect to deadwax. Check your connection, then try
  again." under the pins - tap Done again once deadwax is back. Artists keeps its pins as they were (but for the list
  of only the artists on this phone it shows when it has no list in hand, which has none). Albums keeps them while
  you're looking at it; but once deadwax is out of reach while the Library isn't on screen - another tab, a page
  opened over it, the app in the background - or when the app opens without it, the Albums page is Downloaded (see
  [Offline](#offline)), and Downloaded has no pins. They're back on Albums once deadwax is and the Library is
  Albums again. If deadwax's database can't keep pins the controls are dimmed too, and a tap says so (to whoever runs
  deadwax, why).

### A random album from the pull

**Pull down** on any page of the Library - Albums, Playlists, Artists or Songs - a good way past its top, and it
plays an album picked at random. As the page comes down, a band opens above the first row showing the album it will
play: its cover, "Pull to play a random album", its name and "artist · year · N songs" (say "Pink Floyd · 1975 · 5
songs"). At the line the phone ticks and the words turn purple: "Release to play". Let go then and the album plays
from its first song, in order - as its own page's **Play** plays it, not shuffled. Push back up a little before you
let go and it's "Pull to play a random album" again; let go before the line and nothing plays. It's always an album,
whichever page you pull: never a random artist or playlist.

- **From the side you're on**: your library on **Yours**, all music on **All** (without a library of your own, the
  collection's albums).
- **A new pick each time**: never the album playing now, and never the one the pull played last; otherwise plain
  chance, with no weighting by plays. With only two albums it's never the one playing, and with only one it plays that
  one even if it's playing.
- **Ready before you let go**: the album is picked, and its songs fetched, as the Library comes into view and again
  each time you use the pull, so the music starts the moment you let go. Until its songs are here the band says
  "Finding an album…" and the pull doesn't tick or play. If they couldn't be fetched (deadwax didn't answer, say), it
  tries again a few seconds later while the Library is on screen, and again as soon as you start a pull or use
  ••• > Refresh - still "Finding an album…" until they're here. A pick made more than ten minutes ago is picked again
  as the Library next comes into view, and one that starts playing some other way is replaced at once.
- **While deadwax can't be reached** it picks from the albums downloaded on this phone and plays the songs of it that
  are here. With nothing downloaded the band says "Nothing on this iPhone to play"; with no albums on the side you're
  on, "No albums here to play" - no cover, and no tick.

A pull never refreshes the Library: it asks for itself as it comes into view, and ••• > Refresh asks now. The lists
opened over the Library - Downloaded, Downloaded playlists, and All albums from See All music - still refresh when
pulled. An album's page and a playlist's still pull to shuffle that album or playlist (see [An album's
page](#an-albums-page)). With **Reduce Motion** on, the band's words change at once. On **iOS 17** there's no pull.
On the Mac, the Library's pages keep the shuffle pull they had (see [Shuffling your library](#shuffling-your-library)).

**VoiceOver** doesn't read the band. Instead each page of the Library that has the pull has an action, **Play a
Random Album**: it plays the album a release would, from its first song, in order. When none is ready it says why -
"Finding an album…", "No albums here to play" or "Nothing on this iPhone to play" - and plays nothing. The action is
set on the page's scrolling list, not on each row: whether VoiceOver offers it as you swipe up or down on a row (or
only somewhere else, or not at all) hasn't been seen on a phone yet - check 790 finds out. ••• > Shuffle is there
too.

### Shuffling your library

**••• > Shuffle** shuffles your library; **All**'s pages shuffle the whole collection. On the phone a pull down on the
Library plays one random album instead, shown to you first (see [A random album from the
pull](#a-random-album-from-the-pull)).

**On the Mac** (macOS 15 or later), the Library's pages that are the phone's - Songs without a library of your own,
and Albums and Artists while Albums is set to Downloaded - still pull to shuffle, as they always have: pull down a
good way past the top and a ring round the shuffle mark fills, the mark growing and turning, "Pull to shuffle" under
it. At the line the ring becomes a purple disc and it says "Release to shuffle" - let go then, and your library plays
shuffled ("Shuffling"). Push back up a little before you let go and it's the ring again; let go before the line and
nothing plays. Until the shuffle's first songs are here, the ring fills but never turns purple, and says "Getting
ready…"; while deadwax can't be reached it's "Pull to shuffle your downloads", or "Nothing on this Mac to shuffle".

It's deadwax's shuffle, the web app's Library > Shuffle: every song of your library (of the collection,
without a library of your own) once, in an order deadwax makes, played from the first. Its first 200
songs are fetched before you ask - as the Library comes into view, and again when that was more than ten
minutes ago - so the music starts the moment you tap. More are added to the end of the Queue as it plays,
whenever fewer than 50 of its songs are left after the one playing, until every song is in. With Repeat
All, once they've all played, a new order begins, never with the song that just ended. If deadwax no
longer has the order (it restarted, or a day went by), a new one carries on and the app says "Your
shuffle started over - deadwax no longer had its order", once. With Normalization on, each song is
levelled on its own, as a playlist's are.

Until its first songs are here, ••• > Shuffle reads **Getting Ready…**, dimmed. If deadwax couldn't get them ready,
it says why in its place, dimmed - that it couldn't get your songs ready to shuffle, or, for a library of more than
200,000 songs, that it's too big to shuffle here - and tries again the next time the Library comes into view, or with
••• > Refresh. With no songs at all, there's no Shuffle in the •••.

While deadwax can't be reached, it shuffles the songs on this phone instead: ••• > **Shuffle Downloads**. With
nothing downloaded there's no Shuffle in the •••.

Wherever the ring is drawn - the Mac's pages above, and [an album's page](#an-albums-page) and a playlist's: with
**Reduce Motion** on, the mark doesn't grow, turn or spin; the ring still fills as you pull, and the states change at
once. **VoiceOver** and Switch Control use the page's **Shuffle** (the Library's ••• > Shuffle); the ring isn't read.

**Downloaded** (in the Library's •••) is every album with a song on this phone, whoever's library it's in, drawn as
the other lists are: the same orders, Find, headers and index. An album your library is downloading by
itself shows there once a song of it is here or downloading, never while it only waits its turn.
Its **Recently Added** means downloaded to this phone, newest first. Each album there has a third
line: "12 songs", "3 of 12 songs", "Downloading", "Waiting", or, in amber, "Didn't download". With
nothing on the phone it says "Nothing downloaded yet." At its top, **Downloaded Playlists** when you've
[downloaded a playlist](#downloading-a-playlist).

**Keep your library on this phone?** The first time you open Downloaded while your library has albums, a
card at its top asks whether to [download your library](#your-library-on-this-phone) by itself ("Keep the
collection on this phone?" with logins off), as much as fits in your storage limit. **Turn On** turns it
on; **Not Now** puts the card away. Either way it doesn't come back, and the setting is in Settings > Downloads.

**The download marks**, at the end of an album's artist line on every list (and on a song's row on an
album's page): a filled arrow for downloaded (all of it, or some of its songs), a dotted one while it
waits, a ring filling as it downloads, and an amber **!** for didn't download. VoiceOver says them in
words after the artist: "Downloaded", "Partly downloaded", "Downloading", "Waiting to download",
"Didn't download".

**The Library needs Navidrome**: it's the albums Navidrome lists, through deadwax. If deadwax can't
reach Navidrome, or hasn't been told where it is, the Library says so in place of its pages (see
[When something goes wrong](#when-something-goes-wrong)) - with **On this phone > Downloaded** under
it when anything is downloaded, since those play from the phone. It checks again each time you come
back to the Library tab or the app, and when you pull down. When deadwax hasn't been told where Navidrome is, an
admin sees **Set Up Navidrome**: it opens [Server settings](#server-settings)' Connections page in a sheet over the
Library - see [Set up Navidrome](#set-up-navidrome).

## An album's page

- **At the top**: the cover, the title, the artist, and a line like "Electronic · 1998 · FLAC" (the
  genre, the year, and the format when all its songs share one). It says whether the album is **In
  your library** or only **In the collection**. With logins off, and for the break-glass `deadwax`
  sign-in, every album reads In your library.
- **Play** plays the album from its first song. **Shuffle** plays it in a random order, with Shuffle
  on. Play is the purple button, square, and Shuffle beside it its word in purple with no face (at the largest text
  sizes one over the other).
- **The top row**: ‹ back, named for the page it goes back to (**‹ Library**), and at the right **Edit** (see
  below), then the **•••**, then the **pin** ([Pins](#pins)) - purple words and bare glyphs, with no circle behind
  any of them. The ••• has **Pin** or **Unpin** too. Swipe from the screen's left edge to go back, as anywhere in the
  app.
- **Pull down** at the top of the page, a good way past it (the Library's pages play a random album instead - see [A
  random album from the pull](#a-random-album-from-the-pull)): the ring over the cover fills, "Pull to shuffle"; at
  the line a tick and the purple disc, "Release to shuffle"; let go and the album plays just as **Shuffle** plays it.
  While deadwax can't be reached, or for an album gone from the collection, it's only the album's songs on the phone
  ("Pull to shuffle the songs on this phone"), or "Nothing on this phone to shuffle" with none. While the album is
  still loading, or couldn't be loaded, the pull shows nothing and plays nothing. A pull doesn't refresh the page any more: ••• >
  **Refresh** does (while deadwax can't be reached, it checks whether it's back), and an album that couldn't be
  loaded has **Try Again** under why. With Reduce Motion on, and with VoiceOver, the ring is as on the Mac's Library
  pages (see [Shuffling your library](#shuffling-your-library)).
- **About**, under Play and Shuffle (and under Add to my library, and the notes under it, where it has them), above
  the songs: what deadwax says of the album, as on [an artist's page](#artists) but short, so the songs start on the
  first screen - no "About" heading, two lines of the words, then **More** and the link; Wikidata's line shows once
  you tap **More**, with every word (with no words to show, just Wikidata's line, the line shows on its own, with no
  **More**). VoiceOver reads it as About's heading: "About", the words, then "heading". It's asked by the album's
  release group (as deadwax's record of your library's
  folder of it says) and Navidrome's id, once the page knows which it is: it draws one answer, never one and then
  another in its place. What's under it moves at most once as it comes in, smoothly (see
  [an artist's page](#artists)).
- **The songs**, under a heading for each disc when there's more than one, or a disc has a title
  ("Disc 2", or "Disc 2 · Live" with its title). The song playing has moving bars instead of its
  number. **Tap a song** to play the album from it. **Swipe a song right** to add it to the queue (see [Adding
  to the queue](#adding-to-the-queue)). Under the songs: how many and how long ("10 songs, 42 min").
- **•••** at the end of a song's row has **Add to Queue** and **Add to a Playlist…** for that song; the
  **•••** at the top has them for the whole album (see [the Queue](#queue) and [Add to a
  playlist](#add-to-a-playlist)). Each menu opens from the ••• you tapped, and a tap anywhere else
  closes it.
- **Edit**, at the top right before the •••, for someone who may edit albums (Edit albums or Look after the library -
  an admin, or everyone with logins off): the album's editor - Settings' Edit an album page, on this album's folder -
  see [Edit album](#edit-album). It's dimmed while deadwax can't be reached, and for an album gone from the collection. (A
  right-click on the album elsewhere on the Mac still has **Edit Album** in its menu.)
- **Album Info**, in the last part of the top •••'s menu, for everyone: everything known about the album, on a sheet
  of its own with **Done**. See [Album info](#album-info). **Refresh** ends that part: the album asked for again now.
- **Add to My Library** and **Remove from My Library**, with logins on. Removing takes the album out
  of your library only: "it's still in the collection, and nothing was deleted."
- **The artist's name**, in purple, opens [their page](#artists). An album that names no artist to go to
  shows the name in grey, and it opens nothing. While the album is still loading, and the list you came
  from didn't say who its artist is, the name is purple but can't be tapped yet, so it never changes
  colour as the album comes in. If the album doesn't come - it couldn't be loaded, it's gone, or deadwax
  can't be reached and it isn't on the phone - the name is grey.

**Downloading it** (see [Downloads](#downloads)):

- **Download**, in the top •••'s menu (where the download button at the top right was until the new look): it
  downloads every song of the album that isn't on the phone yet. Once it's asked for, that part of the menu is
  headed with how it's going, in words ("Downloading - 4 of 12", "Waiting for Wi-Fi" with "Download over is Wi-Fi
  only - in Settings > Downloads." under it, "Downloaded · 412 MB", "2 songs didn't download" and why), with
  **Remove Download** (and **Download Again** when a song didn't download). VoiceOver says when it has finished.
- **Under the title**, the same in words: "Downloading - 4 of 12", "Waiting for Wi-Fi", "Downloaded",
  "3 of 12 songs downloaded", "2 songs didn't download".
- **Each song** has its mark before its time, and its **•••** has **Download** (or **Remove
  Download**, or **Download Again**); the **•••** at the top has them for the whole album. Removing
  says "Removed from this phone: Dummy".
- **Under the songs**: "412 MB on this phone", or "3 of 12 songs on this phone · 92 MB".
- An album that's gone from the collection, with songs of it still on the phone, says "This album
  isn't in the collection any more - the songs on this phone still play.", and its ••• has only
  Remove Download.

With [Download your library](#your-library-on-this-phone) on:

- An album it downloaded has the same Download part in the •••, headed "Downloaded with your library". **Remove
  Download** removes it, and your library then leaves it off this phone - the page says "You removed
  this download - your library leaves it off this phone." - until you download it again with **Download**.
- An album of your library that doesn't fit says, under the title, "Your library doesn't all fit in 20
  GB - this one waits for room." **Download** downloads it anyway, as yours: first in line, and never
  removed to make room.
- A song your library downloaded has no Remove Download of its own (it would only come back): remove
  its album instead.
- **Remove from My Library**, when your library downloaded the album and you downloaded none of it
  yourself, says "Its download goes from this phone too." - and it does, as soon as deadwax's list
  agrees, usually at once.

With Normalization on, opening an album that has FLAC songs asks deadwax to measure it, if it hasn't
yet, so its first song is less likely to wait when you play it.

### Album info

**Album Info** (the album page's top **•••**, or under the album in [Info](#info)) is everything known about an
album as a whole, grouped. A line with nothing to say is left out, never shown as "Unknown".

- **Quality**: **Format** - "FLAC · 24-bit / 96 kHz · all 10 songs", or one line for each kind when the songs
  differ ("FLAC · 16-bit / 44.1 kHz · 8 of 10 songs", "MP3 · 320 kbps · 2 of 10 songs"). Only a lossless format
  (FLAC, ALAC, APE, WAV, AIFF, WavPack) shows a bit depth; anything else - MP3, AAC, Opus, DSF - shows its bitrate on
  the same line instead ("MP3 · 245 kbps on average"). An M4A says which of the two is inside it: **ALAC** when the
  file's type names ALAC, **AAC** when it names AAC, and otherwise - Navidrome calls both "audio/mp4" - ALAC only when
  the album's M4As average over 400 kbps (iTunes' and Apple Music's AAC is at most 320; ALAC is rarely under 500), so
  an AAC is never shown as "16-bit / 44.1 kHz". **Bitrate**, for an album that is all lossless: "1,411 kbps" when
  every song has the same, otherwise "1,350 kbps on average" (each song's bitrate weighed by its length). An album
  that mixes lossless and lossy files has no Bitrate line - each kind says its own. **Channels**: Mono, Stereo, 5.1
  surround, 7.1 surround.
- **The Album**: how many **Songs**; **Discs** when there's more than one, with each disc's title and songs ("Disc
  2 · Live at Wembley · 3 songs"), or the **Disc title** of a single disc that has one; its **Length** and **Size**.
- **On This Phone**: **Downloaded** - "All 10 songs · 412 MB", "3 of 12 songs · 92 MB" or "Not downloaded", with
  what's under way ("Downloading - 4 of 12 songs", "Waiting for Wi-Fi") under it.
- **The Release**: **Media** ("CD", "2×CD + DVD-Video", 12" Vinyl, "Digital Media"), **Label**, **Catalogue
  number**, **Barcode**, **Country** ("United Kingdom", "Worldwide", "Europe", and the countries MusicBrainz still
  lists that have gone: "Soviet Union", "East Germany", "Czechoslovakia", "Yugoslavia", "Serbia and Montenegro";
  MusicBrainz's "unknown country" is left out), **Released** and **First released** (when it isn't the same: "26
  September 2011", "1 March 1973"), **Type** ("Album · Live", "Compilation", "DJ mix", "Mixtape/Street"),
  **Status** ("Official", "Promotion"), **Edition**, **Genres**, and **Added** - when deadwax first saw the album,
  with "downloaded by deadwax" when that first copy is one deadwax downloaded and filed itself.
- **MusicBrainz**: the **Release** and **Release group** ids, each with a **Copy** button, and **This Pressing on
  MusicBrainz** and **Every Pressing on MusicBrainz**, which open those pages in Safari.
- **On the Server**, for an admin: the album's **Folder** (one per disc for a set kept that way), with **Copy**.

The media, catalogue number, barcode, country and status come from the album's files themselves, read as the sheet
opens - so they show only for an album whose files carry them. MusicBrainz Picard writes all five. When deadwax files
an album it writes the country into every file, and the media and catalogue number into a FLAC or MP3 but not an M4A
(the tag library it writes with has no M4A names for those two); it never writes the barcode or status. Its media
is the whole release's ("CD + CD" in every file of a 2-CD set), which Album info says once, as "2×CD". An album that
isn't matched to MusicBrainz has no folder deadwax knows by its id, so none of the five show for it - the sheet says
"deadwax doesn't know where this album's files are, so nothing was read from them."

The first three parts show at once. The rest comes from deadwax: "Reading the album's files…" shows for a moment
in their place (a box set on a disk that's asleep can take a while - its folders are read two at a time), then they
appear. While deadwax can't be reached, the sheet shows what the phone has - with the label, year and genre the album
already said - and, while anything is still missing, "The rest shows once deadwax is back."; it fills in by itself
when deadwax is back. If something couldn't be asked - the album itself, where its files are, or the files - the
sheet says which, and why, in a line of its own ("The album's files couldn't be read just now. …"), so a missing line
never looks like a tag the files don't have.

Opened from Info, it stays on the album it was opened for: if the song changes to another album while you're reading
it, the page doesn't change under you. Back returns to Info, which by then shows the song now playing.

Each id, the barcode, the catalogue number and the folder are in the typewriter face; you can select them, and
**Copy** puts the whole of one on the clipboard, its button a tick for a moment. If Safari can't open a MusicBrainz
page (turned off in Screen Time), the sheet says so under the link.

### Edit album

**Edit Album** is the web app's album editor, on the phone: which release the album on disk really is, and its tags
and folder put right to match. It opens from an album page's top **•••** (**Edit Album**, between Album info and
Refresh), from Settings > Manage > **Edit an Album**, or from a row of [Needs a look](#needs-a-look) - with ‹, Skip and
Next album at its foot to work through the list - for someone who may edit albums - Edit albums or Look after the
library: an admin, or everyone with logins off. It's a sheet over the tabs, titled Edit Album, drawn flat on the
page's black: a header, a strip of the editor's parts, then the part chosen - Release first, with **Revert** and
**Apply** at its foot.
**Close** is at its top left, and at its top right **Matched** (green) when the folder is tagged with a MusicBrainz
release, **Not matched** when it isn't. (On the Mac, Edit album is a page of its own - see [The Mac app](#the-mac-app).)

**Finding the folder.** The editor works on the album's folder in deadwax's library, which the phone finds as the web
app does: the folder deadwax knows the album by, else the folder tagged with the album's release, else an untagged one
with its name and artist. "Finding the album's folder…" shows while deadwax reads the library (the first time on a big
library, a minute or more). When it can't find one it says why ("deadwax can't find this album's folder: …") with
**Look Again** and **Choose the Folder**. Several folders with the album's name and nothing to tell them apart:
"Which folder is this album?" over a **Folder** menu of their paths - pick the right one. An album kept as one folder
per disc opens on the first, with the Folder menu to move between them.

**Choose the Folder** (Settings > Manage > Edit an Album, or the editor's own when it can't find the folder) is every
album folder deadwax's library has, with a search at the top ("Folder, artist or album"): type any words of its
artist, album or path, accents and capitals aside. The first 50 matches show, and the line over them says how many
there are ("The first 50 of 1060 folders - type more of the folder's name to narrow them."). Each row is the folder's
cover, its album, its artist and its path. Tap one and Edit album opens for it - the way to a folder Navidrome
doesn't list. Pull down to read the library again.

**The editor's first page:**

- **The header**: the folder's cover, the album, the artist (and its edition), the folder's formats and track count
  ("FLAC · 12 tracks · 2 discs"), and the folder's path under them in the typewriter face, which you can select.
- **Folder**, a menu, when the album is in more than one folder.
- **The strip**: **Release**, **Tags**, **Artwork** and **Lyrics** with Edit albums, **Delete** with Look after the
  library. Each is drawn on this page, under the strip, its button at the page's foot where it has one - Release's
  Revert and Apply, Tags' Select all and Edit tracks…, Delete's Delete permanently (all below).
- **Needs a Look**, with Edit albums, when something's wrong with the album: each issue, with what it means ("Not
  matched to MusicBrainz", "No cover art"...), as Needs a look in the web app says them. With **Look after the
  library** too, **It's Fine as It Is** under them takes the album out of Needs a look for those issues; after it,
  "Marked fine: …" says which, with **Ask About It Again** to put it back. A mark deadwax refuses says why under them;
  one it doesn't answer (or answers with a server error) may still have been kept, so the album is read again and shows
  what deadwax now holds - as an apply that got no answer is. Someone with Edit albums alone sees the
  issues, but not the two buttons - marking an album fine is the library's keeper's call - and someone with Look after
  the library alone has only Delete in the strip, as in the web app.

**Release**, under the strip, is four groups - the release, the fields, the cover and what Apply will do, top to
bottom - with **Revert** and **Apply** at the foot of the page, staying there under the keyboard while you type:

- **Release**: the pressing chosen - its title, **Current** when the folder is already tagged with it, its year and
  what tells it apart ("2011 · CD · GB · SHVL 804") with its track count (in amber when it isn't the folder's).
  **Change…** opens **Choose a Release** - **Choose a Release**, with none chosen yet.
- **Fields**: **Artist**, **Album**, **Year**, **Original year** and **Edition**, as the web app's editor has them -
  the years with the number pad, **Done** above the keyboard. Choosing a release fills them in from it (Edition left
  blank, worked out from the release). "Blank fields are left alone rather than cleared. The folder is named after the
  original year and the edition, so a remaster files under the album's own year."
- **Cover**: a switch, "Save this pressing's cover" - or "Replace your cover with this pressing's" when the folder has
  one that a replace takes away -
  on at first only when it has none, beside the folder's cover and the release's. Under it, with no cover there, where
  it comes from and the size it's saved at; with one, "This album already has a cover. With this on, Apply deletes it
  and saves this pressing's cover in its place — at 1200 × 1200. It can't be undone."; with one only inside the music
  files, "This album's cover is stored inside its music files. This one will be saved beside them — at 1200 × 1200 —
  and shown instead. The files keep theirs, so nothing is lost." With the switch on and nothing to fetch (the release
  has no MusicBrainz id, or the files join a folder with a cover of its own), it says so instead: "This pressing has no
  cover to save." ("Your cover is kept: this pressing has none to save in its place." with a cover there; "No cover is
  saved: the folder these files are joining keeps its own."). When the image there is one Apply keeps - not named like
  a cover (cdart.png, scan001.jpg) - the switch's line, on or off, says "This folder already has an image
  (cdart.png). This pressing's cover will be saved beside it, at 1200 × 1200, and shown instead. The image already
  there stays."; when it's a link, "Your cover (folder.jpg) is a link to somewhere else, so it stays." Either way
  nothing is replaced, so the switch reads "Save this pressing's cover". **Compare**
  opens them side by side, larger (Compare covers, below). On
  the Mac the two covers' captions say "Your cover now" and "Would replace it" once the folder has a cover file ("In the
  folder" and "This pressing" without, and "This pressing" while no pressing's cover is shown).
- **What Apply Does**, worked out by deadwax as you go: "Working out the changes…" (or "Fetching the tracklist…" while
  a release you chose loads), then anything worth reading first - a track count that differs, files the tracklist
  didn't reach - in amber; when the folder will be renamed, **Folder** with its path now and → its new path (**Merge**
  when the discs of one release join one folder, and what moves where); when the rename waits, why ("Writes the tags
  first and renames the folder once Navidrome has scanned them (usually a few seconds), so Navidrome keeps this
  album's plays, ratings and favourites."); and "3 of 12 files would change, and the folder would be renamed", which
  opens **Changes** - each file's tags, what each holds now and what it would hold. Or "Nothing to change." When the
  folder has a cover, a line of its own under that says what happens to it: "Your cover is kept." with the switch off,
  "Your cover will be replaced with this pressing's." with it on (and at the top of Changes too) - or "This pressing's
  cover will be shown instead. The image already there (cdart.png) stays." when the image there is kept ("Your cover
  (folder.jpg) is a link to somewhere else, so it stays." for a link). When another
  cover file in the folder would still be shown before the new one, it says so after: "cover.jpeg will still be the
  cover you see. It isn't removed." - or, saving at full size, when the new file's name isn't known until it's fetched,
  "cover.jpeg may still be the cover you see." It's worked out again a moment after you stop typing.
- **Apply**: on once What Apply does is for what the page shows now and has something to change. It writes the tags,
  renames the folder and saves the cover, as the web app's Apply does; nothing on the sheet can close it while it runs,
  and it says what it's waiting for: "Applying, waiting for Navidrome", or "Applying, renaming in 20s". Then what it
  did: "Updated the tags in 12 files, moved the folder to match its tags." The folder is read again, and the album page
  under the sheet shows the album as it is now.
- **Revert**, beside Apply: Release put back as the folder has it - the fields, the cover's switch and the release
  it's tagged with - writing nothing. It's on only once you've changed something, and not while anything is being
  written or the folder is being read again after an Apply.

**Choose a Release** is MusicBrainz's pressings of the album, best first, as the web app's editor lists them: it
searches for the fields' artist and album (or for words you type at the top), takes the three albums that match best
and lists every pressing of them, the closest first - the one the folder is tagged with marked Current. Each row is as
on Release. Tap one: its tracklist loads (a spinner on the row), the fields fill in, and you're back on Release. While
MusicBrainz is away: "MusicBrainz is unreachable right now, so there's nothing to match against. You can still correct
the fields by hand." - and the fields still apply.

**Compare Covers** shows the folder's cover ("Current", or "No cover on disk") beside the release's ("From This
Release", through deadwax). Tap either for it full screen. **Replace Your Cover with This One** - "Deletes your
current cover and saves this one. Nothing else changes. It can't be undone." - saves the release's cover into the
folder in place of the one there: "Replaced your cover (cover.png) with this pressing's." - once the old file is gone.
Its line follows What Apply does' reading of the folder, and where nothing is replaced the button is **Save This
Cover**: over an image Apply keeps, "This folder already has an image (cdart.png). This one will be saved beside it and
shown instead. The image already there stays."; over a link, "Your cover (folder.jpg) is a link to somewhere else, so
it stays. Nothing else changes."; and when another cover would still be shown first, it says so after. When the old
file is gone but another cover is still shown first, what it did says both: "Replaced your cover (Cover.jpg) with this
pressing's. cover.jpeg will still be the cover you see. It isn't removed." - each file named as it is on disk, capitals
and all, as everywhere the cover's words name one. When the old one was left where it was, it
says that instead ("Saved cover.jpg, but the old folder.jpg is a link to somewhere else, which deadwax won't
remove."). With no cover file in the folder it's **Save This Cover** too: "Save this cover into the album folder, and
change nothing else.", then "Saved this pressing's cover (cover.jpg)." When the album's cover is only inside its music
files, it's **Save This Cover**, its line "This album's cover is stored inside its music files. This one will be saved
beside them and shown instead. The files keep theirs, so nothing is lost.", and after it "Saved cover.jpg. This album's cover is stored inside its music files. This one is shown instead; the
files keep theirs." It's off until the release's cover has shown, so you never save one you haven't seen - and while
an Apply runs, or the folder is still being read again after one. If its answer never comes, it's said as an Apply's
is (below).

**Tags** is the album's files as deadwax reads them from the disk when it opens ("Reading the files…"), in running
order - a heading for each disc on a set ("Disc 1", "Disc 2"). Each row is a tick, the track's number (its disc first
on a set: "2-04"), its title - with its artist under it when it isn't the album's - its length, and a ›. Tap the row to
tick it; its › opens the track's page. VoiceOver reads each row as one ("Track 3, Shoot to Thrill", its length, and
whether it's ticked): double-tap to tick it, and **See a File's Every Tag…** is among its actions. At the foot,
**Select All** (**Deselect All** once every track is ticked) and **Edit 3 Tracks…** - **Edit All Tracks…** with none
ticked - which opens Edit tags for them, off while something is being written; at the largest text sizes the two sit
one over the other. Choosing other tracks while Edit tags holds changes you haven't applied asks "Discard changes?"
first.

**A track's page** is everything in its file, as the web app's track view shows it: its title (or its file's name, with
"No title tag - this is the file's name."), where it sits ("Track 3, disc 2 of 2 · 4:07 · FLAC"), **Edit This
Track…**, then what the file holds under **Tags**, **Audio**, **MusicBrainz** and **File** - only the fields it has,
a default dimmed with why under it ("No disc number on the file - it reads as disc 1"). **Pictures in This File** is
each picture inside it - its kind ("Front cover"), its size once it has loaded ("500 × 500 · 61 KB · JPEG"); tap one
to see it full screen - or "None - a player shows the album's cover for this song, or its CD art if the song has a disc
number." Last, **All Tags in This File (24)**: every tag under its own name, and the file's name; you can select them.

**Edit Tags** is the web app's tag editor: **Title**, **Artist** and **Track**; **Album**, **Album artist**, **Disc**
and **Disc title**; **Year** and **Original year**; **Genre** and **Composer** - each showing what the tracks say, or
"Several values" where they disagree ("Differs between tracks - left alone, each keeps its own"); tapping into one
and out again changes nothing - only typing does. Type over a field and only that field is written, to every track
chosen; **Undo** under it puts back what the files say, and emptying a
field removes the tag ("Will be removed"). A track or disc number has to be a number ("3" or "3/12"), a year a year
or a date ("2022" or "2022-07-29"): anything else is said under the field in amber, and nothing is asked until it's
put right. **What Would Change** is worked out by deadwax a moment after you stop typing: each file that would change,
each tag with what it says now and what it would say ("removed" for a tag taken away) - or "Nothing to change - every
track already says that." **Apply** writes them, as the web app's does: "Saved 12 files." No file is renamed and the
folder stays where it is - Release moves an album's folder to where its tags say it belongs. Then the files are read
again - until they have been, Edit tags shows "Saved 12 files." and "Reading the files…" rather than the fields, which
would still say what the files said before (if they can't be read, it says why, with **Look Again**) - and the album
page under the sheet shows the album as it is now. A big album takes longer to write - a file is sometimes written out
whole - so the phone waits two minutes and more by how much the files hold. An Apply whose answer never comes is said
as Release's is (below), and the files read again before Apply comes back on.

**Artwork** is the web app's Artwork tab, its Gets on the page rather than at its foot. **Cover**: the folder's
cover - tap it to see it full screen - and where it is ("A cover is saved beside the tracks.", "The cover is inside
the files, with none beside them.", or "No cover is saved with the album."). With none, and the album matched to a
release, **Get Cover** saves the release's front from the Cover Art Archive beside the tracks - "Getting the Cover…"
while it does - and once the folder has been read again the cover shows, here and on the album page. When the Archive
has none for that release it says so ("The Cover Art Archive has no front cover for that release.") and the button
becomes **Look Again**. With a cover and a release's cover to compare it with, **Compare Covers…** opens them side by
side (Compare covers, below). With no release, "To get a cover, first match the album to a release in the Release
tab." with **Go to Release**, which shows the Release tab. **CD Art**: the pictures of the disc beside the tracks,
each round, with its name, and "What players show for a song with a disc number." under them - tap one to see it full
screen - or an empty disc and "No picture of the disc beside the tracks." With the album matched to a release and no
CD art deadwax saved itself (a `disc` picture), **Get CD Art** saves a picture of each disc - the Cover Art Archive's,
else fanart.tv's when deadwax has its key - and after it "deadwax never replaces CD art it saved.": a second Get is
never offered.

**Lyrics** is the web app's Lyrics tab: "8 of 12 tracks have lyrics saved beside them, as a .lrc.", then **Get
Lyrics** while any track has none, beside "Nothing saved is replaced." It asks LRCLIB for each track without a .lrc -
never replacing one that's there - "Getting Lyrics…" while it does, and then says what it came to ("Saved lyrics for 3
tracks (2 synced), 8 already had them, 1 not on LRCLIB."), the button now "Lyrics · 11 of 12" to ask again. With every
track done, "Every track has lyrics." Lyrics saved show on Now Playing once Navidrome has scanned the folder. Under
it, where to re-time synced lyrics - Lyrics in [Server settings](#server-settings), whose **Re-Time Saved Lyrics**
moves them to a new lead.

**The Gets are writes**, like Apply: one at a time, never while Release or Edit tags applies (and those are dimmed
while a Get runs), and off until the folder has been read again after any of them. Each says what went wrong under
its button, with **Try Again**. A Get can take minutes when LRCLIB or the Cover Art Archive is slow, and the phone
waits as long as that album could take at worst: for lyrics at least ten minutes, more for each track without them
(23 for twelve), and for CD art at least seven, more for each disc. If its answer never comes, it's said as an
Apply's is (below): the folder is read again, so whatever deadwax saved meanwhile shows.

**Delete** is the web app's Delete tab: it removes the album's folder from deadwax's library, with everything in
it, for good. Each time it shows, deadwax reads the folder as it is now ("Checking what's in there…"). Under **Delete
this album?**: **Tracks**, how many and how big ("12 · 412 MB"); then, in amber, how many other files go with them
("and 2 other files:") over their names, since one might be the only copy ("rip.log, album.cue" - the first twelve
named, ", …" after them; pictures and each track's own .lrc aren't counted); with logins on, **In a library** ("Yours
only", "Nobody's", "Yours, ana's and bo's"); and **Folder**, its path. Under them,
whose libraries it's in, in amber: "In ana and bo's libraries: deleting it takes it out, and they'll see it was
removed by an admin.", "In your library: deleting it takes it out.", or "Nobody has it in their library." When deadwax
couldn't read who has it, it says so - never "nobody". If the folder can't be read, "Couldn't read that folder." and
why, with **Look Again**. Then, in red, "This deletes the folder and everything in it, permanently. There is no
undo.", and **Delete Permanently** red at the page's foot, off until all that has been read - and, when the library
couldn't be read again after a write, says so ("Couldn't read the library.", with **Look Again**) rather than staying
dimmed with no reason. Tap it and the phone asks once more - "Delete Dummy?", "There is no undo." - **Delete** in red,
or **Cancel**, the one a stray tap lands on. The question is about that folder as it was just read: if the page moves
to another folder while it's up (the library read again found the album moved), it goes away, and if what's in the
folder has changed meanwhile, nothing is deleted. "Deleting…"; then the sheet closes (VoiceOver says "Deleted
Portishead/Dummy (1994).") and the Library asks for its albums again, now and once Navidrome has scanned. When that
folder was all the album had, its page goes back as well; an album in several folders keeps its page, which shows the
rest once Navidrome has scanned. Songs of it downloaded to the phone still play from there, its page saying "This
album isn't in the collection any more - the songs on this phone still play." Deleting is a write, as an Apply is:
never beside one, or a Get, and off until the folder has been read again after one; nothing on the sheet can close it
while it runs. If its answer never comes - or comes as a server error - it says "deadwax may have finished this -
looking again" and reads the library again: the folder gone, it went, and the sheet closes; still there, "Couldn't
delete it." under the button, and what's in it read again. A refusal says why, as deadwax put it ("That folder is not
there any more.").

**Typed work isn't lost by a swipe.** With something typed or chosen and not applied, the sheet can't be swiped away,
and Close asks "Discard changes?" - **Discard**, or **Keep Editing**.

**An Apply that waits can take minutes** - up to five on the timer in deadwax's settings, or until Navidrome has
scanned - and the phone waits up to eight. Locked, it keeps waiting only as long as iOS lets an app run in the
background (often under a minute); deadwax carries on either way. If the answer never comes (the phone locked too
long, WireGuard dropped) - or comes as a server error, from deadwax or from a reverse proxy in front of it giving up on
the wait - the sheet says "deadwax may have finished this - looking again", reads the folder again and works What Apply
does out afresh: never the same Apply again on the old answer. Only a refusal (deadwax saying no before it wrote
anything) keeps What Apply does as it was. If the library can't be read then, the sheet says "Couldn't read the
library." with **Look Again** - on every page waiting for it, Delete's too - and nothing can be applied until it
has been read. Only one write runs at a time: while
Release applies or saves a cover, Edit tags' Apply, the Gets and Delete permanently are dimmed, and the other way round
- and after any of them, the others' previews are worked out again once the folder has been read.

**When Navidrome gives the album a new id** - an applied release can - the album page under the sheet becomes the
album's page as Navidrome has it now, on every tab it was open in, and VoiceOver says "The album page now shows the
album as Navidrome has it after the change."

**While deadwax can't be reached**, Edit album says "Managing needs deadwax. This opens once it's back." and asks
nothing, opening by itself once deadwax is back. If deadwax goes out of reach with it open, every page keeps what it
showed under an amber line - "deadwax is out of reach - this is how it was, and nothing here can change until it's
back." - and Apply, the cover and the marks are off; what you typed is kept. Once deadwax is back, the folder and What
Apply does are asked again before Apply comes back on, and a search that didn't work (or the release's tracklist that
never came) is asked for again. Nothing of it is kept on the phone.

**Errors** that deadwax put into words are shown as it said them, as the web app's editor shows them ("The Cover Art
Archive has no front cover for that release."); anything else in the app's own words, what failed added in brackets
for whoever runs deadwax. "This page needs a permission an admin hasn't given you - ask one if you need it." means an
admin took Edit albums (or Look after the library) away since the app last asked: pull down on Settings and it asks
again.

VoiceOver reads each folder and pressing row as one ("Third, Portishead, Portishead/Third (2008)"), a pressing's with
Current and its track count, and the header as a heading. Every word grows with the text size.

## Playlists

**The Library's Playlists page** lists your playlists as Navidrome keeps them - the same ones the web app,
Amperfy and Navidrome show you. With logins on they're read as you, so someone else's private
playlist never shows; with logins off (and for the break-glass `deadwax` sign-in), they're those of
the Navidrome account deadwax uses:

- **Yours**: the playlists you made, each with how many songs and how long ("12 songs · 48 min"), and
  "· Shared" at the end when it's shared with everyone.
- **Shared with You**: other people's playlists they've shared, with whose they are ("Sam · 12 songs ·
  48 min").
- **From Files (3)**, folded: playlists Navidrome made from files in the music folders ("From a file ·
  12 songs"). Tap the row to open it out; it stays open until the app is closed, or deadwax goes out of reach and comes back.

Each group is in Navidrome's order, by name, and shows only when it has playlists. The list is asked
for each time the page comes into view, and when you come back to the app on it; ••• > Refresh asks now
(a pull down [plays a random album](#a-random-album-from-the-pull), as on Albums). **Find** (the magnifying glass)
keeps the playlists whose name holds every word you type, in any order, From files opened while it
finds; with none, "No playlists match “…”." If deadwax can't be asked, it says "Couldn't list your
playlists." and why - over the list as it was, or with **Try Again** when there's no list to show.
With none at all: "No playlists yet.", how to make one, and **New Playlist**. **Tap a playlist** to
open its page. Nothing plays from the list itself.

**New Playlist…** is at the end of the Playlists page's line, under the Library's buttons (it was the **+** at
the top, then the Library's •••'s), offered while deadwax can be reached: type its name (up
to 200 letters) and **Create**. It's made in Navidrome, as you, empty, and its page opens - add songs to it
with **Add to a Playlist…**. If it can't be made, the sheet stays open and says why. **Create** and **Cancel** sit
side by side - one over the other at the largest text sizes.

**A playlist's page** is laid out as an album's:

- **At the top**: its cover (Navidrome's four-cover mosaic), its name, whose it is ("Yours", "Yours ·
  Shared with everyone", "Sam's · Shared with you", or "From a file in the music folders"), why it
  can't be changed here when it can't ("Only Sam can change this playlist."), its description, and how
  many songs and how long ("12 songs, 48 min").
- **Play** plays it from its first song. **Shuffle** plays it in a random order, with Shuffle on. **Tap
  a song** to play the playlist from it.
- **Pull down** at the top of the page, as on an [album's page](#an-albums-page): let go at the purple disc and the
  playlist plays just as **Shuffle** plays it - offline, only its songs on the phone, or "Nothing on this phone to
  shuffle". It shows nothing while the playlist is loading, couldn't be loaded, has gone or is empty, and while
  **Edit** is open. A pull doesn't refresh the page any more: it's asked for as it shows, as before, and ••• >
  **Refresh** (at the end of the top •••'s menu) asks now.
- **The songs**, each with its artist and album under its title (no cover of its own since the new look); the song
  playing has its title in purple, with moving bars before it. A song that's in the playlist twice is there twice. **Swipe a
  song right** to add it to the queue (see [Adding to the queue](#adding-to-the-queue)). Under the songs: how
  many and how long.
- **•••** at the end of a song's row has **Add to Queue** and **Add to a Playlist…** for that song, and
  **Download** (or **Remove Download**, or **Download Again**) for it alone; the **•••** at the top has Add
  to Queue and Add to a playlist… for the whole playlist, and **Download** for the playlist as one (see
  [Downloading a playlist](#downloading-a-playlist)), headed with how far it has got. **Edit** sits before the
  •••, for a playlist you may change.
- When Navidrome counts songs it isn't listing just now: "2 songs in this playlist aren't in the
  library just now - deleted, or being moved."
- A playlist deleted elsewhere says "This playlist isn't on Navidrome any more - deleted in another
  app, maybe." An empty one says "Nothing in this playlist yet. Add songs from a song's or an album's
  ••• menu - Add to a playlist - or from Now Playing's ••• while a song plays." Either one's **•••** at the top
  still has **Remove Download** while a download of it is on the phone.
- The page shows at once when you go back to it, or open one of the last few again, and is asked for
  again as it shows, and when you come back to the app with it open. If that fails it stays as it was, under "Couldn't update this playlist - showing it
  as it was."; with nothing to show: "Couldn't open this playlist." and why, with **Try Again**.

**Playing a playlist**, each song plays as itself, with its own album: the mini player, Now Playing and
the lock screen show its album's cover, **Go to Album** opens its own album, and Info > About names its
album and year and gives its number alone - "Track 5", not "Track 5 of 12", since the app has only the
playlist's songs of that album. With Normalization on **Automatic**, each song is levelled on its own,
as the web app levels a playlist (Info says "Song volume matching, ..."): a playlist isn't an album.
**By Song**, **By Album** and **Off** do what they always do.

### Add to a playlist

**Add to a Playlist…** is in every song's and every album's **•••** - an album's page, a playlist's
page, and each of their songs - in an album's menu when you touch and hold it in the Library, on an artist's page or
in Search, and in Now Playing's **•••** for the song playing. (On the Mac a right-click has it as a submenu of your
playlists - see [the Mac app](#the-mac-app).) It opens your
playlists under what you're adding ("Dummy · 11 songs", "Roads · Portishead"), the one changed last
at the top - only the ones you can change: never one shared with you, or one Navidrome made from a
file. **Tap one**: it closes, and the app says what happened ("Added 11 songs to Late night").

When some of them are in it already, nothing is added yet, and it asks:

- "These 11 songs are all in Late night already." - **Add Them Again**, or **Cancel**.
- "3 of these 11 songs are in Late night already." - **Add Them All**, or **Skip those 3** (which adds
  the other 8: "Added 8 songs to Late night - 3 were in it already").
- "Roads is in Late night already." - **Add It Again**, or **Cancel**.

**Cancel** goes back to your playlists. **New Playlist…** at the top makes one with them: a name, then
**Create** ("Made Late night with Roads"). One tap adds once: the playlists wait ("Adding…") until
Navidrome has answered. Close it while an add is on its way and the add carries on, and the app still
says how it went - open it again meanwhile, from anywhere, and it's still "Adding…", the playlists
waiting. If it couldn't be added, it says why over your playlists.

### Edit and Delete

**Edit**, at the top of a playlist of yours, changes it. It isn't there for one shared with you, or
one from a file, or one of more than 2,000 songs - the page says why instead - and it can be tapped
once the page has been brought up to date. In Edit:

- **Name** (a playlist needs one: "A playlist needs a name.", and Done waits; up to 200 letters),
  **Description** (up to 1,000), and **Shared with everyone**: everyone with an account on this
  Navidrome can find it and play it - in deadwax, Navidrome and their other apps. Only you can change
  it. A name or description made longer in another app is kept as it is: it can be shortened here,
  not lengthened.
- **The songs**: drag one by its handle to move it, and tap its red minus to take it out - one tap,
  as in the Queue. With VoiceOver, each song has Move up, Move down and Remove. Edit only takes songs
  out and reorders them; add them with Add to a playlist.
- **Cancel** leaves it as it was (asking "Discard your changes?" first, if you'd changed anything).
  **Done** saves it ("Saving…"), and the page then shows it as Navidrome has it. Nothing is saved
  until Done.
- If it changed in another app since you tapped Edit - a song added in Amperfy, say - Done saves
  nothing: "This playlist changed in another app while you were editing it - here it is now. Your
  changes weren't saved." Tap Edit and make them again. If Done is refused for any other reason, Edit
  stays open with why, and **Done** tries again.
- Tapping the tab you're on goes back only as far as the playlist while Edit is open: Cancel or Done
  leaves Edit.
- When Navidrome counts songs it isn't listing just now: "2 songs that aren't in the library just now
  will be dropped if you change the songs."

**Delete Playlist** is at the bottom of Edit. It asks first: "Delete "Late night"? It goes from
Navidrome for good - from Amperfy and every other app too, and for everyone it's shared with. The
songs stay in the library." - **Delete Playlist**, or **Keep It**. There's no undo. Deleted, the page
closes and the app says "Deleted Late night". If it had gone already - deleted in another app - the
page closes all the same, saying so.

### Downloading a playlist

**Download** a playlist with **Download** in the ••• at the top right of its page (on the Mac, the
toolbar's **Download**). Its songs come as an album's do - each the very file deadwax has - and the
whole playlist is planned at once: it waits for room under the storage limit, or for space on the
phone, as one, never half of it. A song of it already on its way - one you were downloading yourself,
say - carries on, and the rest wait together. The playlist itself is kept on the phone, so it opens
and plays with no connection. While its songs come, the page says how far it
has got ("Downloading - 4 of 12 songs"); once they're all here, "This playlist is downloaded - it plays
with no connection." The •••'s Download part says what it's doing, with **Remove Download** - and **Download
Again** for songs that didn't come.

- **It keeps in step.** Change it anywhere - add a song in the web app or Amperfy - and the phone
  follows. The app looks when it opens, when you come back to it, when deadwax is back, every 15
  minutes while it runs, and whenever you open the playlist. A song added comes. A song taken out goes
  from the phone only once two looks ten minutes apart agree it has gone, so a moment when Navidrome is
  busy never deletes anything - taken out with **Edit** on this phone, it goes at once (only the songs
  you took out: one Navidrome isn't showing just then, while its file is moved, stays). Deleted here,
  the download goes with it; deleted in another app, it goes once two looks ten minutes apart can't
  find it.
- **What stays.** A song you downloaded yourself, with its album, with your library, or with another
  downloaded playlist stays when the playlist's download goes, or when the song leaves the playlist.
  While a downloaded playlist keeps a song, the song's **•••** has no Remove Download - it says
  "Downloaded with Late night" instead; remove the playlist's download. Your library never removes a
  playlist's songs.
- **Where.** The Library's **Downloaded** (under On this phone) has **Downloaded Playlists**, with how
  many - a list of them that opens with no connection too. In Settings > Downloads, **Downloading** has a
  row for each one with songs to come ("3 of 12 songs to go", or what they wait for), and
  **Downloaded** lists each one first, with its songs here and their size. Tap one to open it; swipe it
  to **Remove** its download. **Remove All Downloads** takes them too, and says so: the playlists
  themselves stay in Navidrome.
- **Its picture.** A playlist's mosaic isn't downloaded with it: with no connection it shows only if
  the phone still has it from before.
- **Smart playlists can't be downloaded.** Navidrome works a smart playlist out again each time, so
  there's no arrow on its page and nothing to download in its •••; the page says "Smart playlists are
  worked out again each time, so this one plays only while deadwax can be reached." Playlists made from
  an .m3u file download as any other. One you downloaded before deadwax could tell it was smart stays
  on the phone as it was - nothing added, nothing taken - and says so; **Remove Download** takes it off
  as any playlist's. (deadwax tells the phone which playlists are smart from its 2.1.x on; before that,
  none is treated as smart.)

### Playlists offline

**Offline**, a downloaded playlist opens and plays the songs of it on the phone. Any other playlist
with a song on the phone opens if its page is one of the last eight you opened since the app started:
the songs not on the phone are dimmed, and Play and Shuffle play the ones that are. The others are
dimmed in the list and open nothing. With no list in hand, Playlists lists your downloaded ones ("Your
downloaded playlists - the rest show once deadwax is back."), or says "Your playlists show here once
deadwax is back." with none. While deadwax can't be reached the Albums page is Downloaded, with
Downloaded playlists at its top.

Nothing is made or changed while deadwax can't be reached: Add to a playlist… isn't in the ••• menus
or Now Playing's, and **+** and **Edit** are dimmed. Nothing is kept to send later - a playlist can be
changed from any app, and a change sent later could land on one that has changed since.

## Artists

**The Artists page** is a page of the Library. With logins on it's **Your Artists**: the artists of
the albums in your library, each with how many of your albums are theirs ("2 albums"), as the web app's
Library > Artists has them - and how many songs, once your albums have come ("2 albums · 21 songs"). **All**, at
the Library's top, makes it every artist in the collection, each with how many albums the collection has of theirs
("12 albums · 140 songs in the collection"). With logins off, and
for the break-glass `deadwax` sign-in, the page is **Artists**, the whole collection's.

- **A row** is the artist's round picture (Navidrome's, as the web app shows it), their name and their
  count, with an arrow at its end. **Tap it** to open their page. Nothing plays from the list but the pull.
- **The order** (on the page's line): **Name** (the first time) or **Most Albums**. Name sorts by
  deadwax's own spelling of a name - "The" at the start, accents and case set aside - under letter headers,
  with names that don't start with a letter under # at the end. Most albums has no headers. This phone
  remembers the order.
- **Find** (the magnifying glass) keeps the artists whose name holds every word you type, in any order and
  anywhere in a word. The count then says "3 of 120 artists".
- **The index** down the right edge for Name, once a list has 50 artists or more, as the albums' is.

The list is asked for each time the page comes into view, and with ••• > Refresh; until it comes, what was
last listed shows. If deadwax can't be asked, the list stays as it was, under "Couldn't update this list -
showing it as it was." An empty Your artists says "No artists in your library yet.", with **See All
Music**. A pull plays a random album, as on the other pages.

**An artist's page**: their round picture beside their name, with who they are on MusicBrainz under it ("Group ·
Sydney · since 1973") once deadwax has asked - its place kept, blank until it comes, so Play doesn't move as it lands;
**Play** and **Shuffle** side by side; a strip of **Studio Only** and **Everything** (below); and **Albums**, its count
at the heading's end ("16 · 6 yours") - their albums in the
collection, newest first (undated ones last), each on a thin line with its cover, its title, and a line like "1994 ·
in your library" ("in the collection" for the rest; with logins off every one says "in your library"). **Tap an
album** to open its page.

- **Play** plays every album of theirs, in the page's order, each as an album - from the first song of the
  newest. **Shuffle** plays every song of them once, in a random order. With Normalization on, Play levels
  each album as a whole and Shuffle each song on its own, as the web app does.
- As the page opens it fetches every album's songs, four albums at a time, so the music starts the moment
  you tap. Until they're in, the line under the buttons says "Getting the songs of the 3 albums you have…"
  ("in the collection" with a library of your own), and Play and Shuffle are dimmed. Then "Plays the 3
  albums you have". An album that wouldn't come is left out - "Plays 2 of the 3 albums you have - the rest
  didn't load" - with **Try Again** under it.
- **Their albums you don't have** come in among yours a moment later, from MusicBrainz, as the web app's
  artist page lists them: newest first, each once, with its cover, its title and a line like "2008 · Live
  album · not in your library", and **Get** at its end - tap it, or the row: the album you don't have's page, as
  from Search. (Get is only for someone who can get albums - with logins on, an admin gives **Get albums**; anyone
  else's row has the arrow, and opens the same page.) One the library holds that Navidrome lists under another artist
  says "in your library", has no Get, and opens your album. **Studio Only**, on the strip over the albums (under Play,
  or under Top Songs when they're there), is chosen until you tap **Everything**; then their
  live albums, compilations and the rest join the list. It's kept for each artist, and shared with that
  artist's page in Search. Your own albums don't change: the same rows, ticks and lines, and **Play** and
  **Shuffle** still play only what you have. Under the list: "Loading their albums…" while they come,
  "Showing their first 500 albums." for an artist with more, or - if MusicBrainz couldn't list them -
  "Their other albums can't be shown right now - try again in a few minutes." and **Try Again**.
- deadwax finds the artist on MusicBrainz by Navidrome's MusicBrainz id for them, or else by the
  MusicBrainz tags in their albums' folders. For an artist it can't find, or while deadwax can't be
  reached, the page lists only your albums and says nothing about the rest.
- An artist deadwax no longer has says "This artist isn't here any more - their albums may have been moved
  or deleted."
- **The top row**: at the right the **•••** - **Pin** or **Unpin**, and **Which artist is this?** for someone who may
  ([Managing an artist](#managing-an-artist)) - then the **pin** ([Pins](#pins)): bare glyphs, no circle behind
  them. Pinned, the artist is at the top of the Library's Artists. For an artist gone from the collection the pin
  is dimmed.
- Not on the phone yet: the description. Their pictures and the names their albums are filed
  under are [managed from the page](#managing-an-artist).

**From Last.fm** (with `LASTFM_API_KEY` set on deadwax - see [configuration](configuration.md) - and **deadwax
2.1.41 or later**): under the name, how many people listen to them on Last.fm ("2.3M listeners"), and **Top Songs**
between Play and Albums - their five most played songs on Last.fm, of all time, with **See All** at the heading's end
for all ten. Under them, **From Last.fm** opens their page on last.fm in the browser, beside the app.

- **A song you have** shows its cover and "{album} · {year}" ("Currents · 2015"), of the earliest of your albums it is
  on - so the studio take, not a later live album's. Tap it: it plays, with the other top songs you have after it in
  the Queue, in Last.fm's order. Its **•••** (on the Mac, a right-click) is a song's, as on an album's page, and a swipe
  right adds it to the queue.
- **A song you don't have** says "Not in your library". Tap it: it spins while MusicBrainz is asked for the song
  (by its title without a "- 2015 Remaster" or a "(feat. …)", as it's matched), then the album you don't have opens,
  the song marked in its tracklist. If none is found the row says "Couldn't find its album on MusicBrainz." - and
  "MusicBrainz isn't answering - try again in a few minutes." while MusicBrainz is away - until you leave the page.
- **A song that may be on an album whose songs didn't load** (the line under Play says "the rest didn't load") is
  never called "Not in your library": it's dimmed, with no line under its title, and does nothing until Try Again
  brings that album's songs.
- Last.fm's "Let It Happen - 2015 Remaster" and "Lost in Yesterday (feat. X)" are your "Let It Happen" and "Lost in
  Yesterday"; a remix, an edit, a demo or a live take Last.fm names as one is a song of its own.
- Until the songs of your albums are in, the rows show their titles and do nothing. The first time an artist is
  opened, what's below Play waits a moment (0.8 s at most) for Last.fm, so nothing jumps; an answer later than that
  puts Top Songs under the albums instead, for as long as the page is open. Last.fm's answer is kept while the app
  runs, so an artist opened again draws it at once (one deadwax could only partly get, or not at all, is asked for
  again when the artist is opened a minute or more later). Pulling the page down asks Last.fm again. Once the
  listeners line has its place under the name it keeps it, blank if need be, for as long as the page is open - if
  deadwax then says Last.fm is off, or can't be reached - so Play never moves.
- An artist Last.fm doesn't know has no Top Songs and no listeners line - nothing empty.
- With no key on deadwax, or a key Last.fm refuses, the page has none of it. Whoever runs deadwax sees a line at the
  page's foot saying so - "Top songs, similar artists and radio come from Last.fm - add a Last.fm API key in Server
  settings to see them." or "Last.fm refused deadwax's API key - check LASTFM_API_KEY in Server settings. It's the API
  key, not the shared secret." - with **Server Settings**, which opens its Connections, where `LASTFM_API_KEY` is.
  Nobody else sees a line.
- **Offline**, an artist whose Last.fm answer the app has from this time it's been open keeps their Top Songs, a song
  not on this phone dimmed (it plays nothing, and one you don't have opens nothing). A song that may be on one of
  their albums the phone hasn't the songs of (one not downloaded, on a page opened since deadwax went away) is
  dimmed with no line under it, never "Not in your library". Any other artist has nothing of Last.fm's, and no gap.

**Similar Artists, and the albums by Most played** (with the key, and **deadwax 2.1.43 or later** - on 2.1.41 and
2.1.42 neither is there, and nothing is drawn in their place):

- **Similar Artists**, under the albums (after a late Top Songs; on the Mac at the page's foot, after Your most
  played): up to 12 of the artists Last.fm calls similar, in its order, as round pictures in one row - a finger
  scrolls it sideways, and on the Mac two fingers on a trackpad do. Past four, **See All** at the heading's end opens
  them as a grid on a page titled Similar Artists (on the Mac, how a mouse reaches every one). **From Last.fm** under
  the row opens their page on last.fm.
- **An artist you have** shows their picture and their name, and opens their page. **One you don't** shows the person
  glyph, their name and "Not in your library", and opens their MusicBrainz page, where Get is. One is yours when
  Last.fm's MusicBrainz id for them is your artist's, or else - only where Last.fm or your artist has no MusicBrainz
  id - when exactly one of your artists has their name (case, accents, a bracketed aside and a leading "The" aside).
  Two ids that differ are two artists, whatever their names; two of yours who share a name ("Low" and "LOW") are no
  match, so neither is guessed at; two of yours with the same id, the first in your library. Someone Last.fm has no MusicBrainz id for, and who isn't yours, has nowhere to open and isn't
  shown; nor is the artist themselves, or anyone twice.
- Until the app has your artists (it asks for them if it hasn't, and waits 1.5 s at most from that ask) the row's
  place is held, blank, so nothing moves under it as the pictures come. If it can't get them, everyone is shown as one you don't have.
- **Offline**, an artist you don't have is dimmed and does nothing (VoiceOver adds "Opens once deadwax is back"); one
  of yours opens their page from what the app has. A picture is never wider than the page, at any text size.
- VoiceOver reads a picture as one button - "Pond", "GUM, Not in your library". There's no **•••** on one, and on the
  Mac no right-click.
- **The albums' order**: at the Albums heading's end, **Sort albums** - on the phone a ↑↓ button, on the Mac a pop-up
  showing the order - with **Newest First** (the page's order, as before) and **Most Played**: the albums Last.fm has
  plays for first, most first, each line led by them ("4.1M plays · 2015 · in your library" - at the
  accessibility text sizes (Larger Accessibility Sizes) the line takes two lines, so the plays are never the part cut off; on the Mac at the end of
  In your library, kept whole), then the ties and the rest newest first. Studio only and Everything still decide which albums
  are listed; Most played only orders them. On the Mac the Albums' headings sort them too (see **Sorting from the
  headings** under [The Mac app](#the-mac-app)): Year, Newest First is Newest First, and any other order a heading gives is the
  Mac's alone - the pop-up's last item, under a line - leaving the choice above as it was. Where Last.fm counts listeners rather than plays for an artist's albums,
  the line says listeners ("1.2M listeners").
- An album's plays are Last.fm's for that release (by its MusicBrainz id), or else for an album of its title (as the
  similar artists' names are compared). Two of Last.fm's albums that are one row ("Currents" and "Currents (B-Sides)")
  give it the larger, never the two added up.
- **The choice is kept on the device**: quit and reopen, and it's still Most played. Choosing either item keeps it,
  even the one already ticked - so with a visit left newest first while Most played is kept, choosing Newest first
  keeps that. The menu offers Most played only once Last.fm's answer has albums with plays, and always while the
  albums are in Most played order; until then its place at the heading's end is kept, blank. A later answer missing a
  part (its albums, say) never takes away the part already shown.
- **Nothing moves under your finger**: the order is set once, as the albums are first drawn. If Last.fm answers after
  that (later than its 0.8 s wait, the first time an artist is opened), the albums stay newest first for that visit,
  and the menu says so; choose Most played, or pull the page down, and they're ordered then (on a pull, the albums
  stay as they are until the new answer comes).

**About**, at the top of the page - on the phone under Play and Shuffle, above Top Songs and the albums; on the Mac in
the band, under their name (an album's page has one too: on the phone above its songs, on the Mac beside the cover):
what deadwax says of them - with a Last.fm key (and **deadwax 2.1.42 or later**) Last.fm's words first, else
Wikipedia's (by their MusicBrainz id), else Navidrome's - under Wikidata's one line saying what they are, in a quieter
grey. No key is needed: without one it's Wikipedia's words or Navidrome's.

- The words show **three lines** (four until 2 Dec, when About came to the top - so it never pushes the songs off the
  first screen; the Mac's side panel's Selected artist shows three too); **More** under them shows them all and
  **Less** three again. More is there only when the words run past three lines. On the phone's album page About is
  shorter still: two lines, no heading, and Wikidata's line only once you tap **More** (so More is there whenever
  there's a line to show). When there's only Wikidata's line - no words under it - that line is About, with no
  **More** - except where the Mac's album page folds About to its one row, which is always "About" and **More…**,
  the line in what **More…** opens.
- **What's under it moves at most once, smoothly - never a jump.** An About the app already has for the page is
  drawn at once, in its place. The first time a page is opened, the room it usually takes - its heading, the line,
  three lines and the link (on the phone's album page, two lines and the link) - is kept empty until the answer comes,
  and the words fade in there. Words that turn out shorter or longer than that room - no Wikidata line, fewer lines,
  no link - move what's under them once, eased. With nothing to say, the room closes, once and gently (at once with
  Reduce Motion), and the app remembers it while it runs, so the next visit keeps no room. If asking fails, or
  deadwax can't be reached, the room closes the same way; it's asked again when the page is opened a minute or more
  later, with deadwax back.
- Beside it, the link: **More on Last.fm** (Last.fm's words, or Navidrome's - which Navidrome may have from Last.fm
  or from Deezer - so it says only where it goes) or **From Wikipedia**, opening that page in Safari - on the Mac,
  your browser - beside the app. Only a page on last.fm, or on en.wikipedia.org, is linked to; any other address
  deadwax gives is left out, and the words stay - Wikipedia's still with **From Wikipedia** under them, as plain
  words (Wikipedia asks to be credited), Last.fm's or Navidrome's with nothing.
- With no words and no one line, there's **no About at all** - nothing empty, and no words for a failure.
- It's asked once the page knows who they are: an artist by their MusicBrainz id (their page's, or the one you chose
  with [Which artist is this?](#managing-an-artist)), once MusicBrainz has been asked about them, and Navidrome's id; an
  album by its release group and Navidrome's id. A page opened again draws what it was answered at once - the answers
  are kept while the app runs (one deadwax could only partly get, or not at all, a minute) - and only the answer to
  the page you're on is ever drawn.
- **Offline**, an About the app already has for the page is drawn; any other page has none.
- VoiceOver reads **About** as a heading (the rotor's Headings stop there, as at Top Songs and Similar Artists),
  then the words as one - Wikidata's line, then every word, and "From Wikipedia" when it's plain words - with
  **More** (or **Less**) and the link among its actions. On the phone's album page, which draws no heading, the
  words are the heading: VoiceOver says "About", then the words the same way, then "heading".

**Offline**, the Artists page lists what it last listed, an artist with nothing on this phone dimmed (it
opens nothing). With no list in hand it lists the artists of the albums on the phone, under "Only the
artists of downloaded albums show until deadwax is back." - each named as most of their albums here name
them, so an album they made with someone else ("Portishead & Tricky") doesn't rename them. An artist's page that's one of the last 20 you
opened since the app started shows their albums as it last had them - any other, the ones on the phone -
with the albums not on the phone dimmed, and Play and Shuffle playing only the songs here ("Only
downloaded albums play until deadwax is back.").

### Managing an artist

For someone who can **Edit albums** or **Look after the library** (everyone while logins are off; with
them on, Navidrome's admins and whoever an admin gave those), an artist's page offers what the web app's
artist page offers them - only while deadwax can be reached, and only what that person may do. On the phone
**Artist Images…** and **Move Albums…** are on the strip over the albums, after Studio only and Everything, and
**Which artist is this?** is in the **•••** at the top right (a bare •••, no circle round it); on the Mac all
three are at the end of the page's
toolbar (in its **•••** in a narrow window):

- **Artist Images…** (Edit albums), once the library files albums under their name. It's dimmed for a
  moment as the page opens, while deadwax says which folder is theirs.
- **Which artist is this?** (Edit albums), while nothing says who they are on MusicBrainz - neither
  Navidrome nor their albums' MusicBrainz tags - and after you've chosen, to choose again.
- **Move Albums to Ye…** (Look after the library), when the library files some of their albums under a
  name that isn't the one MusicBrainz has for them now ("Kanye West", with MusicBrainz calling them Ye).

They act on the names the library's folders go by, as the web app's do, which may not be the name the
page shows. Each opens a sheet, and each needs deadwax: opened while it can't be reached, a sheet says
"Managing needs deadwax. This opens once it's back." and starts by itself once it is; if deadwax goes
away while one is open, what it shows stays under "deadwax is out of reach - this is how it was, and
nothing here can change until it's back.", with Save or Move dimmed until it's back and has been asked
again.

**Artist Images** looks for pictures ("Looking for pictures of Ye…"), then says whose they are -
"Showing Ye (rapper)" - with **Not them?**, which searches MusicBrainz for another artist ("as Kanye
West" beside one an old name of theirs matched); tap one for their pictures instead. When MusicBrainz
can't say who they are, the search is open from the start, under what went wrong. Next come the
sources it couldn't ask - with no fanart.tv or TheAudioDB key in deadwax's [Server settings](#server-settings) (under
Connections), "Banners, logos and backgrounds come from fanart.tv and TheAudioDB, and both need a
key…" - and then a section for each slot: **Square Image**, **Banner**, **Background**, **Logo**,
**Wide Image** and **Clear Art**, each with the file already in their folder ("artist.jpg on disk") or
"none found for this" beside its name.

- The best picture of each slot is chosen to start with, and shown large with its name and its source,
  as the web app names them ("fanart.tv Thumb (3) · fanarttv", the 3 its likes on fanart.tv); a slot
  with nothing chosen shows what's in their folder ("Banner on disk").
- **Use Another Picture (7)** - the 7 counting the pictures found for the other slots, as the web app
  counts them - opens every picture the slot can take, its own first, then the rest, so a photo can be
  the background, as a grid. Tap one to choose it; tap the chosen one again to leave that slot alone, so
  it isn't written. A slot with pictures of its own but none of another kind shows **Pictures for This
  Slot (2)** instead.
- If deadwax goes away and comes back, or you look again, your choices are kept - except one it no
  longer finds, which is dropped and said ("The picture you chose for the banner isn't offered any
  more, so it won't be saved - choose another.").
- **Replace pictures that are already there** (off to start) says whether a slot with a file in it is
  written over. **In Their Folder Now** shows the pictures already there, with their file names.
- **Save** writes the chosen pictures into their folder, then says what it wrote ("Saved artist.jpg,
  banner.jpg."), or why nothing needed writing. Saving a square image makes it the page's picture.
- Every picture is passed on by deadwax (2.1.32 or later), which fetches it from Wikimedia Commons,
  TheAudioDB or fanart.tv: the phone never asks those sites itself. A picture deadwax couldn't get is
  shown as its name and where it's from, with "deadwax couldn't get that picture just now." - never as
  a blank. Pictures load as they scroll into view, a few at a time.
- When their albums aren't in one folder the sheet says why, and nothing more: "Their albums are filed
  under 2 names - move them under Ye first, so their pictures have one folder", or that they have no
  folder of their own.

**Which artist is this?** says what choosing does, then searches MusicBrainz for the page's name, and
lists every artist going by it, each with what tells them apart ("as Kanye West · rapper · Person").
Search again with other words if they aren't there. Tap one: the sheet closes and the page is theirs
for this visit - their albums you don't have, and their pictures in Artist images - saying "You chose
who this is, for this visit." under their name. Nothing is written; applying an album's release in
[Edit album](#edit-album) writes who it's by into its files, for good.

**Move Albums to Ye** works out the moves for every name that isn't theirs now ("Working out the
moves…"), then says what happens - "Each album moves into **Ye/** keeping its own folder name, and its
album artist tag becomes Ye…" - and lists **Albums That Move**, each with its folder, where it goes
("→ Ye/Donda (2021)") and how many tracks and how many are retagged ("12 tracks, 12 retagged"), and
**Albums That Stay**, each with why (a collaboration, a folder of that name already there, a track
deadwax can't read). **Move 2 Albums** moves them ("Moving…"), then says what happened - "Moved 2
albums into Ye/. Their pictures came too: artist.jpg. Kanye West/ was left empty and removed." - with
anything that didn't move in amber, and **Done**. The page asks deadwax and Navidrome again at once, and
again once Navidrome has had time to scan. The page of an old name every album of which moved then
says the artist isn't here any more (the web app's page follows them to their new name; the phone's
doesn't yet) - open them from the Artists page.

While Save or Move runs, the sheet can't be closed. If the phone locks or loses deadwax before the
answer comes, the sheet says "deadwax may have finished this - looking again", with what it knows
moved, and looks again before offering Save or Move once more - it never sends the same thing twice
unseen. For a move, looking again works out how far it got: "deadwax had finished: 2 albums from Kanye
West moved into Ye/." (then **Done**), or "deadwax had moved 1 of the 2 albums under Kanye West - the
rest are below, to move again." with **Move** offered for the rest. Move needs to know how big each
name's albums are, to know how long to wait: if deadwax can't say just then, nothing moves and the
sheet says "Couldn't read their folders just now, so nothing was moved - try again." If someone else
signs in on the phone while albums are moving, the rest aren't moved ("Stopped before the rest -
someone else signed in."). With a picture chosen or taken back, or Replace changed, and not saved, a swipe doesn't close
Artist images, and Close asks first.

## Songs

**Songs** is every song in the collection, as the web app's Library > Songs has it: in Navidrome's order,
100 at a time, the next 100 fetched as you scroll near the end of them. With logins off, and for the
break-glass `deadwax` sign-in, it's the Library's fourth page. With logins on, Navidrome can't list the songs
of your library alone, so they're the collection's: a page of **All**, beside its Albums and Artists, rather than
a page among your own albums and artists.

- **A row** is the song's cover, its title, and its artist and album ("Portishead · Dummy"). **Tap it** to
  open its album's page, and play it from there - nothing plays from the list but the pull and Shuffle. Its
  **•••** is the song's own menu, as on an album's page: Add to Queue, Add to a playlist…, and Download. **Swipe
  it right** to add it to the queue (see [Adding to the queue](#adding-to-the-queue)) - on the Library's Songs
  page too, where a swipe right that starts on a song adds it rather than turning back a page: start it at the
  very left edge of the screen (or tap the page's button) to go to the page before. A swipe left still turns the page.
  The swipe needs iOS 18; on iOS 17 the ••• adds.
- **Find** (the magnifying glass, or All songs' own field), asks Navidrome for the songs that match what you type -
  by title, artist or album, as Navidrome's own search matches them - a moment after you stop typing. The
  songs come 100 at a time, so the phone can't look through the ones it hasn't fetched; Find here is
  Navidrome's search, not the other pages' filter. Nothing found says "No songs match “…”."
- **The count**, "12480 songs" on the page's line (at the top of All songs), shows once every song has been
  fetched, as the web app's does.
- **All songs' Shuffle**, at its top: every song of the collection once, in an order deadwax makes, played
  as the Library's Shuffle plays your library (see [Shuffling your library](#shuffling-your-library)) -
  its first songs fetched as All songs opens, so it plays the moment you tap. Until then it reads "Getting
  Ready…", dimmed; if deadwax couldn't get them ready, it stays dimmed with why under it ("Couldn't get your
  songs ready to shuffle"), and tries again the next time All songs opens. The Library's own Shuffle still
  shuffles only your library. On the Songs page (logins off) the ••• Shuffle shuffles the collection, and the pull
  plays a random album, as on the other pages.
- The songs are fetched the first time Songs opens, and kept while the app runs, with your place in them.
  ••• > Refresh (the Songs page) or a pull (All songs) fetches them again from the top. If the next 100
  can't be fetched, the songs so far stay, with why and **Try Again** under them; if a refresh can't be,
  "Couldn't update this list - showing it as it was." With no songs at all: "No songs yet."
- **Offline**, the songs already fetched stay, the ones not on this phone dimmed (they open nothing), and no
  more are fetched until deadwax is back - then the next 100 come, if you had got near the end. With none
  fetched yet: "Songs show here once deadwax is back."

## Search

**Search** is the tab between Library and Requests. Its field is always there at the top, under the page's title -
tap it to type -
with "Search your library and albums you don't have yet." under it while it's empty ("Search your
library, the collection, and albums nobody has yet." with a library of your own). It searches what
deadwax has, as the web app's Search does, and the artists, albums and songs you don't have yet from
MusicBrainz - and an album you don't have is got from its page (see [Getting an album](#getting-an-album)).

A fifth of a second after you stop typing - or at once when you press **Search** on the keyboard - it
asks Navidrome, and shows **one list**, the web app's:

- **Top Results**: the three best matches of any kind, as the web app picks them - the album or artist
  your words name first ("dummy portishead" and "portishead dummy" both lead with Dummy), then what fits
  best, an album you don't have among them when it fits best.
- Then **Artists** (the first 2), **Albums** and **Songs** (3 each), each with **See All**. With a library
  of your own, the rows of your library come first in each, and each row says whose it is: "in your
  library", or "in the collection" for one of an album you haven't added.
- **Albums you don't have** come after yours in Albums: up to 3 of them, each with its cover, its kind
  when it isn't a plain album ("EP", "Live", "Compilation"), its artist and year ("Portishead · 2008").
  They're asked for once you've stopped typing for longer (seven tenths of a second, three letters or more)
  or pressed Search. An album a folder of yours may already be - its name matches, but it has no
  MusicBrainz ids - says "maybe in your library". The albums you already have aren't listed again.
- **Artists you don't have** come after yours in Artists, each with what tells them apart ("Bristol trip
  hop group · Group · GB", and "as Kanye West" for one found by a name they also go by). An artist of yours
  MusicBrainz finds is drawn once, as yours - never twice.
  Words read as an album by an artist you have ("dummy portishead") ask for no other artists.
- **Songs you don't have** come after yours in Songs, each take of a song by one artist as one row, its
  line naming the album it's on ("Massive Attack · Mezzanine"). A song you have isn't listed again. Words
  that are an artist's name alone find no songs you don't have: the Songs chip then says "Type a song's
  title with the artist (“roads portishead”) to find songs you don't have yet."
- Words that name an artist you have, alone ("portishead"), find **their studio albums and EPs**, with
  "Studio albums and EPs - See all for everything they made." under them; **See All** finds everything.
- Under three letters, "Type a little more, or press Search, to find albums you don't have yet." - press
  Search to ask anyway.
- **The chips** under the field - **All**, **Artists**, **Albums**, **Songs** - show one kind in full: up
  to 50 artists or albums, or 100 songs, with **More from Your Library** ("More from the Collection")
  when there are more. **Albums** lists the albums you don't have after yours. **All** puts the list
  back as it was. A chip asks again for that kind (it doesn't hide rows of the list you had), and the one in
  use is always shown.

**How it looks.** On the phone the list is flat on the black page, as the Library is: the chips are words on a thin
line, the one in use white over a short purple line; **Top Results** and each section's name is a heading, its **See
All** in purple at its end; each row is 60 points tall with a thin line under it - its cover (round for an artist),
its title and line - and ends in what a tap on it does: a small grey **▶** for a song that plays, **Get** in purple
for an album you don't have, and **›** for a page. On the Mac (see [The Mac app](#the-mac-app)) it is one table under
a toolbar: "Results for “portishead”", the four kinds (folded into one pop-up named for the kind in use where the
toolbar is narrow), and **Search Soulseek by Hand…** (with Get albums), which opens Requests with the cursor in its
toolbar's Artist field. The table's columns are **Name**, **Kind**, **Artist**, **Year** and **In Your Library**, then
each row's buttons - **Play** (a song whose album is in), **Open** (one of yours) or **Get** (an album you don't have:
its page, where Get the album is); Top results and each section are a heading row. In a narrow window, or beside the side panel, the year, then the kind,
then the artist make room: with the columns as they come, nothing then scrolls sideways. The lines between the
headings drag and every column but Name and the buttons hides, as on Albums - kept on this Mac, so a column you widen
makes the next give way sooner (see **Columns** in [The Mac app](#the-mac-app)) - but the headings don't sort: the
results stay ranked. A column you widen stays that wide, so a narrower window may then scroll sideways: In Your
Library widened to 330 in a window 880 wide makes the table scroll a little beside the side panel at 1280. If you
widen Name while the table is scrolling sideways, it stays that wide too. On a wider window that can leave less room,
so the year, then the kind, then the artist may give way sooner. Drag the line beside Name again, or choose **Reset
Columns**, to let it go. Click a row to select it, double-click it (or press Return) for its first button, ↑ ↓ Home
and End to move; a right-click is its •••. A row lights faintly under the pointer. The status bar counts what's shown, and how much of it is in your
library.

**The list is drawn once for the words, and nothing moves under your finger.** Your library answers in a
fraction of a second and MusicBrainz in a second or more, so the list comes in steps, as the web app's
does: Top results first (with a place kept for a pick still to come), "Searching…" where the sections will
go, then the sections once the albums are in - or a second and a half on, with "Searching…" in Albums'
place, the albums landing there when they come (or, if something you could tap is already under them,
behind **Show 2 More Albums**). If your library is slow, the list is drawn without it after a second and a
half, "Searching your library…" at its top, then **Show 5 from Your Library** to draw it in. Each of those
places is one line of one height whatever it holds - "Searching…", a Show button, why there's nothing, or
what went wrong with **Try Again** at its end - so nothing below it moves when it changes, at any text size.
Typing on keeps the list where it is until the new words' list is in. Clearing the field brings the hint
back.

**What's saved.** deadwax keeps every answer MusicBrainz has given it, for anyone's search, and searches them
too. For words MusicBrainz is asked for (three letters or more, or Search pressed), what it has saved of the
artists, albums and songs you don't have is drawn with your library, at its moment, before MusicBrainz has
answered - so an album found before can lead Top results at once. The list waits at most four tenths of a
second for it; slower than that, it's left out for those words, and MusicBrainz's answer comes as it would
without it. Until deadwax knows which albums your library holds (the first look after the deadwax container
starts can take a while on a sleeping disk), saved albums wait - saved artists and songs don't - and
MusicBrainz's albums come as ever. MusicBrainz's answer adds only what isn't there already, and nothing drawn moves; VoiceOver says "Found earlier: 1 album." as
the list is drawn, then "More found: 2 albums." (or "Nothing more found."). If MusicBrainz can't be asked, what's
saved stays, and where MusicBrainz's rows would be: "Showing earlier results - searching for more isn't working
right now." (or "…try again in a moment for more."), with **Try Again**.

**Words searched before.** The phone keeps the last 24 answers MusicBrainz gave it, each for an hour from when it
came (as long as deadwax keeps one in memory), and words searched again - typed again, gone back to, or a chip
chosen - are drawn from them whole as your library answers, nothing asked of MusicBrainz. After the hour the words
are asked again. They're kept for whoever signs in next, as MusicBrainz's data is nobody's.

**More from MusicBrainz.** A chip's view - Artists, Albums or Songs - ends, once MusicBrainz has answered and
has more, with **More Artists**, **More Albums** or **More Songs**: the next page of the same search, added below
the rows already there, nothing above them moving. It says "Loading…" while it asks, and "Try Again" if it
couldn't, with why above it. Each chip's More is its own: asking More Songs leaves More Albums asking. Typing new
words lets any More still asking go - its page never lands under them. A page that brings nothing new says so - "The next 3 albums found are all in your
library already." ("…in the collection already." with a library of your own), "No new songs - 2 more albums
for the songs above.", or "No more results." - and VoiceOver says what came ("11 more albums found"). A thousand
results in, it stops: "That's all for this search - add a word to narrow it." In a chip's view what's saved leads
MusicBrainz's rows, and rows that come after something was drawn go below it. New words let a More still asking
go.

- **A song**: tap it to play it, with its album's songs after it in the Queue. The phone fetches the albums
  of the first songs found as the list comes in, so a song with the small **▶** at its end plays the moment you tap
  (on the Mac, its **Play**).
  One without (its album not fetched yet) opens its album's page instead. Its **•••** is the song's own
  menu: Add to Queue, Add to a playlist… and Download. **Swipe it right** to add it to the queue (see [Adding
  to the queue](#adding-to-the-queue)) - on iOS 18 and later; on iOS 17 the ••• adds. A song you don't have
  (MusicBrainz's) has no ••• and no swipe.
- **An album** opens its page; **an artist**, theirs. Back takes you to the list as you left it.
- **An album you don't have** opens its page: its cover, its title and artist, "2008 · Album · not in your
  library", then **Get the Album** (the purple button) and **Pressing** with the chosen pressing's name and a ▾ - tap
  it for every pressing MusicBrainz knows, the usual one ticked, each
  with its format, year, country and label, how it compares with the usual tracklist ("+1 bonus track: …"), and
  "In your library" for one you have; an album of more than 30 pressings has a filter ("JP, CD, a label or
  catalogue no."). Under it, in small grey type, the chosen pressing's facts (its catalogue number and barcode) and
  how many pressings there are ("7 pressings"), then its
  **Tracklist**, headed with how many songs and how long ("11 songs · 49 min"): what it is against the usual one ("The
  usual tracklist, shared by 9 of 10 pressings", or "This pressing adds 3 tracks"), each track marked where it differs
  (**Bonus**, **Other version**, **Renamed**), and **Not on This Pressing** for what it leaves out. The artist is a
  link when one artist of your library is theirs. **Get the Album** gets the pressing chosen - see
  [Getting an album](#getting-an-album). The **pin** at the top right pins the album by the pressing chosen
  ([Pins](#pins)), as the web app does: until deadwax has that pressing its pin reads "Not ready to play yet", and
  once it's in the collection the pin opens it. On the Mac the page has a toolbar - **Get the Album**, **Pressing**
  and its pop-up, "7 pressings", **Open Artist**, **Pin** - the cover and facts beside each other, and the tracklist
  a table: **#**, **Title**, **Against the Usual Tracklist** ("the same", or what's different) and **Length**; the status bar says
  "11 songs · 49 min" and the pressing.
- **A song you don't have** opens under itself the albums it's on, the studio album first, each with its
  kind and year ("Live album · Bootleg · 2008") and "in your library" for one you have it on; compilations,
  live albums and soundtracks are folded behind **On 4 Compilations and Live Albums** - tap it to show them.
  Tap an album: its page opens with a pressing that has the song chosen, the song's track tinted, and
  brought into view if it's further down (only if you haven't scrolled the page yourself). One of yours
  opens your album's page. In Top results a song you don't have opens the album its line names.
- **An artist you don't have** opens their page: their name, who they are ("Group · Bristol · since
  1991"), and **Albums** - their albums from MusicBrainz, newest first, each with its cover and "1994 · in
  your library · 2 pressings" or "2008 · Live album · not in your library", the one you have ticked.
  **Studio Only** (on until you turn it off, kept for each artist) leaves out live albums, compilations and
  the like; off, it lists everything. Tap an album: the album you don't have's page, or yours. An artist with
  over 500 says "Showing their first 500 albums."; if MusicBrainz couldn't list them, "Their other albums
  can't be shown right now - try again in a few minutes." and **Try Again**. Their description and links
  come later. On an album you don't have's page the artist is a link to theirs when they aren't in your
  library.
- **An album of yours MusicBrainz finds** that Navidrome's search didn't list is drawn among yours, "in
  your library", and opens your album's page. Finding that page can take a moment (the row shows it's
  working); open something else, or go to another tab, meanwhile and it doesn't open over what you went to.
- Nothing found says "No results for “…”." and "Check the spelling or try a new search." (a chip's:
  "No albums for “…”."). If Navidrome couldn't be asked, why, and **Try Again**. If MusicBrainz couldn't be,
  "Searching for more isn't working right now - try again in a few minutes." (or "Too many searches just now -
  try again in a moment.") and **Try Again**, your library's rows still there. If deadwax can't reach
  Navidrome at all, the Library's words for it ("Can't reach Navidrome", or "Your music isn't available right
  now") stand above the list, with Try Again once Navidrome is set up; albums you don't have are still found.
- **Covers** of albums you don't have come from the Cover Art Archive, through deadwax: they need deadwax
  2.1.24 or later (`:experimental` for now), and show as an empty square on an older one - see
  [the troubleshooting page](troubleshooting.md#the-iphone-app-shows-no-cover-for-an-album-you-dont-have).
  A cover that couldn't load while deadwax was out of reach loads as soon as it's back.
- **Offline**, a list already drawn for the words stays, without the albums you don't have, the songs not
  on this phone dimmed (a tap does nothing) and the ones on it playing; albums and artists with nothing here
  dimmed. New words say "Search works once deadwax is back." - never an empty list - and are searched once
  it is, your library's rows in the list with the rest. The artists, albums and songs you don't have - what's
  saved of them, and More, with them - leave the list while deadwax is away and come back with it; nothing is
  asked of MusicBrainz meanwhile, nor taken from the answers kept. An album you
  don't have's page keeps what it has shown; one that hasn't loaded its pressings says "This album's
  pressings load once deadwax is back." and loads them when it is. An artist you don't have's page says
  "Their albums show once deadwax is back." where their albums go, and lists them once it is.
- **VoiceOver** reads a row as one: its title, its line, and for a song "plays it from its album" or "opens
  its album" - for a song you don't have, "Shows the albums it's on." (or "Hides…" once open). The list is
  announced as it comes in ("In your library: 1 artist, 2 albums, 11 songs.", then "Also found: 2 artists, 3
  albums, 4 songs."), and a chip as it's chosen ("Showing albums."). A chip's view says what it drew as it
  comes in: "In your library: 2 albums.", then "Found earlier: 1 album. More found: 3 albums." (each once for
  the words). On an album opened from a song, its track reads "…, the song you searched for".

## Getting an album

On an album you don't have's page (see [Search](#search)), once its pressings are in, **Get the Album** stands under
the album's line, above **Pressing**: the page's one purple button, for the pressing chosen under it (the Mac's is at
the start of its toolbar). To get another pressing, choose it first. Without **Get albums** (with logins on, an admin gives it) there's no button, and in its place
"Getting albums is off for you - ask an admin."

For an album MusicBrainz doesn't have, or one you'd rather find by name, **Search Soulseek…** at the top of
[Requests](#requests) searches by the artist and album you type, and opens the same Choose a source page.

**The line under it** says what deadwax already has of that pressing before you tap anything, in the web app's
words (see [Downloading](downloading.md#when-you-already-have-it)). deadwax looks without searching Soulseek: as the
pressing is chosen, as a download is filed, and each time the page comes back into view - from another tab, from the
background, or as the sheet below closes - so a Get or a cancel in Requests shows on it when you come back. While it
looks again, the line keeps what it said until the new answer comes, and another pressing's answer never stands for
the one chosen.

- **"Already in your library"**, its folder, and "10 of 10 tracks · FLAC".
- **"Already downloading"**: "From mellotron · 3 of 11 files", and "To get it from another source, cancel it in
  Requests first." - or **"Already downloaded"** while it's being added to your library.
- With logins on, **"Already downloading for someone else"**: who from, the copy ("FLAC 16/44.1") and how far it's
  got - and a line when that copy may be below your quality floor. **"In the collection, not in your library"** for
  a pressing someone else has.
- Notes under it: part of the pressing already here, and what a download would do about that ("Getting it adds only
  the tracks that folder doesn't have yet."); a download of part of it running; another pressing you have.

When deadwax has none of it, there's no line.

**Join This Download**, under "Already downloading for someone else" (with Get albums): one download, everyone who
asked waiting for it, rather than a second copy fetched. Tap it: "Joining…", then "Joined - it's in your Requests.",
and the line asks deadwax again and says it's yours ("Already downloading"); the download is in your Requests. If it
has finished, stopped or been cleared since the line was drawn, deadwax says so under the button ("That download
has been cleared from the list since - get it again.") and the button stays, to try again. Without Get albums
there's no Join, and the line says nothing of joining. A join can wait for another Get of the same album to reach
its source, so the phone waits up to a minute; if no answer comes, the join may still have gone through, so the
line asks deadwax again, and Requests looks again. If you're on it, the line says so; if not, "deadwax didn't
answer in time, so you may have joined it anyway. If it isn't in your Requests soon, join it again." Joining twice
does no harm.

**Add to My Library**, under "In the collection, not in your library" (with logins on): the pressing someone else
has, put in your library rather than downloaded again. Tap it: "Adding…", then "Added to your library.", and the
line asks deadwax again: "Already in your library". Your albums in the Library show it the next time you look, and
Search marks it as yours. A refusal is said under the button, as for Join. deadwax puts it in your library, then
stars it in Navidrome for you before it answers, which takes longer while Navidrome is slow; the phone waits up to
a minute. If no answer comes, the line asks again, and if it isn't yours yet: "deadwax didn't answer in time, so it
may have been added anyway. If it isn't in your library soon, add it again." Adding twice does no harm.

**Choose a Source.** Tap Get the album and a sheet opens, **Choose a Source**, the album and pressing under its title
("Dummy · CD · 1994 · GB · Go! Beat"), **Close** at its left. On the Mac it opens in the side panel instead, as its
**Sources** tab, beside the album's page: the page stays where it is while you choose, the chips and sort as you left
them if you look at another tab and back, and the tab goes - its search stopped - when you leave the album's page
(back, another page or another sidebar row), as the sheet does when it closes. The tab has no bar: the album and
pressing are at the panel's top left, **Search Again** at its right (lit while its words are open), and there's no
Close - Escape, or a click on the open **Sources** tab, puts the panel away, which stops the search and ends the Get as
Close did (with the cursor in the words, Escape is the field's and the panel stays; with words changed and not yet
searched, neither does anything, so they aren't thrown away). deadwax searches Soulseek for that pressing - "Looking for “Dummy” by
Portishead…" and "This takes a few seconds." while it does - and each folder found is a card, as in the web app's
sheet (see [Downloading](downloading.md#choosing-a-source)):

- **The score** ("92%" - green from 75, amber under it), the folder's name and who it's from, and **Get**. The best
  match through the chips has the one purple Get (on the Mac its card is edged in purple too), wherever the sort puts
  it.
- **Speed** first - green when it's what you got from that person before ("what you got from them"), else their usual
  speed, or "no speed reported yet" (it has no bar under it any more). Then **Tracks** ("11 of 11", amber with some
  missing), **Quality** ("FLAC 16/44.1", "MP3 VBR 245k"), **Size** and **Starts** ("now", "after 3 others"), and in
  amber what's missing: up to three named ('Missing “Roads”'), the rest counted ('Missing “Mysterons”, “Sour Times”,
  “Strangers” and 7 more').
- **Tap the missing line** where it ends in "and 7 more" - it has a small arrow at its right - to see every track that
  source is missing: the line reads "Missing 10 tracks", the arrow turns up, and under it each track is listed with
  its number, in the album's order, its title on one line. When any of them is on a disc after the first, they're
  under **Disc 1**, **Disc 2** and so on. The number is the track's place on its own disc, as the album page shows it
  once you have it, so a second disc's tracks start again at 1. Tap the line again to close it. The card grows to hold
  the list, and the sources scroll as ever. It opens apart from **Why It's a 92% Match** - both can be open at once -
  and a new search starts every card closed. A line that names every
  missing track (one to three) has no arrow: there's nothing more to show. Tapping the line never gets anything;
  only **Get** does. On the Mac, click it. Every track is listed with **deadwax 2.1.64 or later**; an older deadwax
  names only the first five, so the list shows those five, then "and 5 more" in grey.
- **Tap the score** for **Why It's a 92% Match**: the edition words in the folder's name (DELUXE, REMASTER…), then
  the score's six parts, each with its percentage and what it measures - **Track names**, **Track count**, **Track
  lengths**, **Edition**, **Format** and **Availability**. Tap the score again to fold it away.
- **The chips** - **Lossless**, **24-bit**, **Starts Now** and **Complete Albums Only** (and **320 kbps** with that
  quality floor), on the phone words on a thin line, the ones on white over a purple line - narrow the list, and
  **Sort** (its pop-up, with how many folders were found at the right: "14 found") orders it: **Best Match**, **Highest Quality**, **Largest First**
  or **Smallest First**. The chips start as your **quality floor**, the sort at Best match, and the search is scored
  by your **Format**, both chosen in [Settings](#settings) > Getting Albums (or the web app's Settings) and kept for
  you on deadwax.
- **Search Again** - at the right of "Choose a Source" at the top, and under the cards - opens the words searched in
  a field: the top one's above the chips, the other's just under it. Change them and tap **Search**. Changed words
  are searched exactly as typed; unchanged, it searches as Get did. At larger text sizes the top one is a magnifying
  glass, so the title isn't cut short.

Under the cards, what was searched: 'Searched for “Portishead Dummy” · 41 sources, 4 match your filters'. Otherwise:

- **Nothing found**: 'Nothing found for “Portishead Dummy”.', the words there to change, with Search.
- With your Format **Lossless Only** and no lossless copy found: 'Nothing lossless found for “Portishead Dummy”.'
  and why - your Format leaves the rest out, and "You can change it in Settings, under Getting albums."
- **None through the chips**: "41 sources found - none match your filters." and **Clear Filters**.
- **Already in your library**, or **already downloading**: the line from the page, in the cards' place. deadwax
  searched nothing.
- **Soulseek couldn't be searched**: why - slskd's own sentence where it gave one ("slskd is not connected to the
  Soulseek network, so it cannot search"), otherwise "Downloads aren't working right now." - with **Try Again**.

**Pick the Best Source for Me** (Settings > Getting Albums' When I tap Get): Get the album opens the sheet and searches
as ever, and as the answer comes, the best match through the chips as they are then (your quality floor's, unless
you've tapped one) at 75% or more is got for you, as a card's Get would be: the sheet closes onto Requests, the
download there. Never for a pressing you have or that's on its way, nor one deadwax can't judge (a pressing
MusicBrainz lists no tracks for: there's nothing to check the sources against). When nothing qualifies, the sources
show, with why above them: "No close match that passes your filters - choose a source yourself.", or "You already
have part of it - choose a source yourself." (VoiceOver says it with the outcome). **Try Again** picks too;
**Search** never does. If deadwax goes out of reach just as the sources come in, nothing is got for you: the
sources show, with "deadwax went out of reach as the sources came in - choose a source yourself once it's back.",
and nothing is picked later by itself.

**In the sheet**, the line's **Join This Download** joins and closes the sheet onto Requests, as a Get does. **Add
to My Library** adds the pressing, and the box says "Already in your library" with "Added to your library." under
it. If deadwax doesn't answer either in time, the sheet asks deadwax whether it went through: a join that did
closes the sheet onto Requests, and an add that did says it's in your library, as if the answer had come.

**A card's Get** closes the sheet and shows Requests, the download already there from your tap, under Waiting,
"starting…", until deadwax and slskd take it. If deadwax refuses it (someone got it meanwhile, say), it moves to
Needs attention, "didn't start", with why ("It's already downloading.", "It's already in your library."). The Get
also hands deadwax the next sources in the list as you had it, for **Another Source** if this one fails. **Close**,
or the sheet swiped down, stops the search, in slskd too, as soon as you let go of the swipe: a pick whose sources
come in while the sheet slides away isn't got. A swipe pulled back leaves the search running. Get the album again
searches afresh.

deadwax waits as long as it takes for the person sharing the album to be reached, and the phone waits up to five
minutes for its answer. If none comes, the row isn't marked as failed - the download may well have started. It
stays "starting…" while Requests looks for it, and is replaced by the download as soon as it shows. Only after ten
minutes with nothing found does it move to Needs attention, "no answer", with "deadwax didn't answer in time, so
this may have started anyway. If it doesn't appear here soon, get it again." **Clear Done** takes it away.

**Offline**, there's no Get the album, and "Getting albums works once deadwax is back." stands in the line's place
(with Get albums). In a sheet already open, the same words stand at its top (VoiceOver says them as it happens).
What it found stays, dimmed, and its **Get**, **Join This Download**, **Add to My Library**, **Try Again** and
**Search** are off until deadwax is back - a Get then would close onto a Requests that can't show it. Once deadwax is
back they're on again, and Search again is at the top and under the cards if you want a fresh search. A search still under way when
deadwax went out of reach carries on waiting for its answer. If the phone gives up on it first, the sheet says why,
then runs the same search again by itself once deadwax is back: after a Search with your own words, those words
again with the chips as you left them, and never picking a source for you.

**VoiceOver** reads the line as one, and says what it now says as it changes. The sheet says each outcome as it lands
("Looking for “Dummy” by Portishead…", then "12 sources."). The score reads "92% match", collapsed or expanded; the
missing line that opens reads as it's written, collapsed or expanded, and "Shows every missing track" while it's
closed; once open each track reads "Track 3, Another Brick in the Wall, Part 1", each disc's name a heading. A card's
Get names its folder and who it's from ("Get Dummy [FLAC] from mellotron"), as one person often shares the same album
twice. At the largest text sizes a card's facts go two by two, then one over another, each on up to three lines rather
than cut short, and a missing track's title takes up to three lines too.

## Requests

The **Requests** tab, between Search and Settings, lists every download you asked for - on this phone (see [Getting an
album](#getting-an-album)), in the web app, or on another phone - under the web app's four headings, in the web
app's words. A heading shows only when it has something under it. Each download is a card with no grey face - its
cover, its words and its meter on the page, a thin line under it - and its ✕, and a Done row's ▶, are bare purple
glyphs.

**Search Soulseek…**, the first row - above the headings, and there with nothing requested yet - gets an album by
its name rather than by MusicBrainz's pressing: one MusicBrainz doesn't have, or one you'd rather find by name. It's
there only with **Get albums** (with logins on, an admin gives it), and dimmed while deadwax can't be reached. Tap
it: **Search Soulseek**, with **Artist** (the cursor in it) and **Album**. Return in Artist goes to Album, and Return
in Album searches, as **Search** under them does once both have words. Offline, the form says "Getting albums works
once deadwax is back." and Search is off.

Search opens **Choose a Source** - the page an album's Get the album opens (see [Getting an
album](#getting-an-album)) - for "Your own search · filed by its own tags": "Looking for “OK Computer” by
Radiohead…", then the folders people share, ranked first by how closely each folder's name is the artist and album
you typed, then by format and availability. A card's score shows **Folder name** first and no track parts - there's
no tracklist to check against, so its tracks read "12 files". There's no **Complete Albums Only**, and **Pick the
Best Source for Me** picks nothing here: you choose. **Search Again** works as it does there; **Back** returns to
your two fields as you left them. **Get** on a card closes it all, and the download is in Requests at once as "OK
Computer · manual search". It's filed by the files' own tags, never into a pressing you've matched (see
[Organizing](organizing.md#filed-by-its-own-tags)), and its Done row says so: "Filed by its own tags. Edit album >
Release can match it to a pressing." - or, without **Edit albums**, "Filed by its own tags, not matched to a
pressing." Once it's filed, the row is titled as the tags name the album - "OK Computer OKNOTOK 1997 2017 · manual
search", say, whatever you typed - and, as any Done row, a tap opens the album and ▶ plays it from its first song
(with **deadwax 2.1.40 or later**; before that, find it in the Library). **It needs deadwax 2.1.38 or later**: on an
older server the cards' Gets are off and the page says "This needs a newer deadwax - ask whoever runs it." (whoever
runs deadwax reads "This needs deadwax 2.1.38 or later on the server."). On the Mac, Tab and Shift-Tab move between
the two fields, and Escape closes the form while both are empty.

- **Downloading**: the pressing's cover, the album and its edition ("Mezzanine · 1998 CD"), the artist and who
  it's coming from ("Massive Attack · from mellotron", with "2nd try" once it's on another source), its quality and
  size, who it came from before, the bar, and "6 of 10 files · 1.8 MB/s · 6 min left" - the speed measured on the
  phone over the last second or more, never slskd's average since the start, and the time left at that speed. That
  line wraps to a second line rather than being cut. While it's being filed: "adding to your library…".
- **Waiting**: its place in the peer's queue ("4th in their queue"), or "starting" - in amber with "2 failed" when
  the peer has already refused some of its files - then its quality and size and who it came from before, as a
  download's card has them. No bar and no time left.
- **Needs Attention**: why it stopped, in red ("Tell whoever runs deadwax." after it where only they can put it
  right; whoever runs deadwax reads the error's own words, folded under it, instead), and the two ways on:
  **Another Source · 2 Left** (solid on the first such card only) and **Same Source Again**. While one runs
  both wait, the one you tapped saying "Trying Another Source…" or "Trying Again…"; if it couldn't start, why, in
  red under the reason ("No other source would send it."). Without **Get albums** (with logins on, an admin
  gives it) neither is there, and the card says "Getting albums is off for you - ask an admin." Between the
  reason and the buttons, the source **Another Source** would move it to, as deadwax describes it (see below).
- **Done**: how it ended and how long ago ("In your library · 12 minutes ago", "You already had it", or in amber
  "In your library - 2 files couldn't be added"). A download whose album is in your library opens the album's page
  when you tap it, on the Requests tab; one this download filed has **▶**, which plays the album from its first
  song. The first five Done albums are looked for ahead - Navidrome given 10 seconds to scan what was just filed -
  so ▶ plays the moment you tap it; one not found yet opens its page instead. An album that can't be opened says
  why under its row: "Not ready to play yet - it may still be scanning.", "Can't find this album to open it - it
  may have moved, or isn't matched to a pressing.", or the music server's own trouble ("Can't open this album
  right now - the music server can't be reached. Try again in a minute."). Open something else, or go to another
  tab, while it looks, and it doesn't open over what you went to.

**What a row says of its source, and of what happened** (with deadwax 2.1.59 or later - with an older one each row
reads as it did before). On a card still downloading, waiting or needing attention - a Done row is as it was:

- **Its quality and size**, under who it's coming from, in the readout face: "FLAC 16/44.1 · 318 MB" - either alone
  where deadwax knows only one, and no line with neither.
- **Who it came from before**, oldest first: "Earlier: glassbeads, blueberry_jam". A source whose copy was refused
  as damaged says why - "glassbeads (damaged: extra data after the end of 3 of 11 songs)" - unless the message on
  the same card is about that source already, when its name stands alone; and a line that would only name the
  message's own source isn't shown. "2nd try" stays in the line above.
- **The time left** on a download, last on the line under the bar: "under a minute left", "6 min left", "1 hr 20
  min left" - what is still to come at the speed the line shows, in whole minutes rounded up. Nothing while there's
  no speed yet, while deadwax doesn't know the download's size (an older deadwax), while it's being filed or while
  it's being cancelled - nor once some of its files have failed ("2 failed" in the line), since those never come and
  the count would never reach its end.
- **What happened**, under the cover and the words, across the card, in grey: deadwax's own message, as it sends it
  - "The copy from glassbeads was damaged (extra data after the end of 3 of 11 songs). Now coming from sofaking, as
  good a match: same quality, songs and edition." (see [When a download arrives
  damaged](downloading.md#when-a-download-arrives-damaged)). On a card needing attention whose message is why it
  stopped, or begins with it ("… and there is no other source.", "…, and the sources asked next wouldn't send it;
  asking the next."), the red line is the message, once. The one message not shown on the card is the one saying
  slskd couldn't be reached to ask the next source - that's for whoever runs deadwax, in the event log; the red line
  says the damage ("The copy from … was damaged (…)."), the next source is under it as on any card offering
  **Another Source**, and deadwax asks again by itself.
- **The next source**, on a card needing attention, between the reason and the buttons - only where **Another
  Source** is offered, so only with **Get albums**: deadwax's own words for it, "Next: sofaking · MP3 320 · 91%" and
  under it, in grey, how it compares - "A weaker match: MP3 320, was FLAC 16/44.1 · match 91%, was 100% …" or "Same
  quality, songs and edition as glassbeads." - with no colour for better or worse.

VoiceOver hears all of it with the card, in the order it's drawn.

**On the Mac**, the table keeps its columns. A download's **Progress** has its time left after its files ("3 of 11 ·
6 min left" - cut short first where the column is narrow, whole when you hold the pointer over it). Under a row's
cells, as part of the row - one selection, one stripe - a note, from the album's name to the end of the Speed column
(or of the last column before the buttons, with Speed hidden), wrapped whole: deadwax's message in grey, and on a row
needing attention the next source ("Next: sofaking · MP3 320 · 91% - A weaker match: …"). A message that is why it
stopped, or begins with it, is the note, in red, and Progress says nothing for that row. A row with neither is as tall
as before. Select a downloading, waiting or refused row and a line above the status bar reads "Dummy · Portishead ·
from glassbeads · FLAC 16/44.1 · 318 MB · 2nd try · Earlier: blueberry_jam" - nothing with no row selected, or a Done
one. Each row's quality and size are in its help (hold the pointer over the album) and in what VoiceOver hears of it.

With logins on, a row says who else is waiting for it: "Someone else asked for it too" - and, for an admin, who
("Asked by you and ethan", or "Nobody is waiting for this any more").

**The ✕** on a downloading or waiting card cancels it. With **Confirm before cancelling** on (Settings > Getting
albums - on unless you turn it off, and kept on this phone, not your account) it asks first, in the card: "Cancel
this download? You'll lose your place in their queue." with **Keep It** and **Cancel Download**. A second tap on
the ✕ closes the question, and one card asks at a time. With logins on, a download someone else is waiting for
too asks "Leave this download? Someone else asked for it too, so it carries on for them." with **Leave It**: only
your request goes, and its ✕ reads "Leave …" to VoiceOver. An admin cancelling one that ethan asked for as well is
asked "Cancel this download for everyone? ethan asked for it too." with **Cancel for Everyone**. The card dims at once,
"cancelling…", until deadwax agrees. Nothing can be cancelled once it's being filed.

**Clear Done**, at the top, takes every finished, failed and cancelled download off your list at once (with logins
off, deadwax forgets them). It's dimmed with nothing to clear.

**The badge** on the tab counts what's on its way - downloading, waiting, and anything being tried again - with
none at 0, as the web app's does. VoiceOver reads the tab as "Requests, 2 arriving".

**How often it asks.** Twice a second while Requests is what you're looking at (not a page opened from it, and not
with Now Playing over it); otherwise once a second while an album is being filed, every 5 seconds while anything is
on its way, and not at all when nothing is - nor with the app in the background, music playing or not, nor while
deadwax can't be reached. Coming back to the app, or deadwax coming back, asks once at once. An album filed
meanwhile shows as yours in Search at once.

**When it can't ask.** If deadwax answers with an error: "Can't update your requests right now", what went wrong,
and "It keeps asking while this tab is open; what's below is from the last answer." If deadwax can't keep track of
downloads (its database can't be written): "Downloads aren't being kept track of" - whoever runs deadwax reads
"… Check DB_PATH." Until deadwax first answers, a spinner - never "Nothing requested yet". **Offline**: "Requests
show once deadwax is back." - nothing of the last answer shown as if it were current, no badge, Clear done dimmed.
Once deadwax is back the list is drawn again at once and asked afresh.

**VoiceOver** hears what changes while Requests shows - "Dummy: downloading" as a download moves on, a retry's
refusal, "trying again…", "cancelling…", "Homogenic: left - it carries on for whoever else asked" - and stays
where it was in the list.

## Playing

**The mini player**, the top of the tab bar while something is playing, 60 points tall: the cover flush at its left
edge, the song and its artist, and play/pause - a bare glyph, no circle round it - with room past it so a thumb finds
it. It is solid, black as the tabs under it are, with a thin line along its top and nothing of the page showing
through. There's no next button; instead:

- **The line along its top** is how far in the song is. To seek, put your finger on the mini player's top edge,
  on the line or just under it, and drag sideways: the line thickens, with the time under your finger over it
  ("1:23 / 4:56"), and the song goes there when you let go. Only a sideways drag that starts on the mini player
  seeks. A tap there is the tap of whatever is under it: the cover or the song opens Now Playing, play/pause plays
  or pauses. A drag up there opens Now Playing, and a drag that starts on the page just above the mini player is the
  page's, so a scroll or a tap there never touches the song.
- **Swipe the song's title** left for the next song, right for the song before - however far into this song you
  are, which Now Playing's previous button doesn't do. The title slides away and the new one comes in from the
  other side. A short swipe springs back, and so does one past the first or the last song, or one still held as
  the song changes by itself.
- **Tap the title or the cover**, or drag up on them, for Now Playing. Now Playing opens as you let go, without
  following your finger. A drag down does nothing.

VoiceOver reads it as "Now playing: Roads, Portishead - open", with **Next song** and **Previous song** as its
actions (swipe up or down to hear them): the only way to skip from the mini player without the swipe. The line
reads "Position in the song", "0:12 of 5:00", in 10-second steps. It grows with the text size as far as the tab
bar does.

**Now Playing**: along the top, **Close** at the left and **Turntable** and **•••** at the right, each a purple word
or glyph on the page with no box round it; the cover, as wide as the screen less a margin either side (a little
smaller while paused); the song's title, and under it "artist — album" in purple (tap it to go to the album - a song
that names no album has it in grey, and it goes nowhere), with the whole width to themselves. Under them:

- **The scrubber**, a squared-off bar sunk into the page that thickens under your finger: tap a place to go there, or
  drag and let go. The clocks under it, in small typewriter figures, say how far in the song is and how much is left.
  Between them, in the same figures a shade dimmer, where the song is in what you queued and its format - "3 of 11 ·
  FLAC 16/44.1", as the Mac's player bar says it; a song added with Play Next has no place, so the format alone, and
  with neither known there's nothing there. Where the three don't fit across - the largest text sizes, or a long count
  like "1,612 of 2,100" - it takes a line of its own under the clocks, centred. VoiceOver reads the scrubber as
  "Position in the song", in 5-second steps, and then the line between the clocks as one: "3 of 11, FLAC, 16-bit,
  44.1 kHz".
- **Shuffle, previous, play/pause, next, Repeat.** Previous goes back to the song before in a song's
  first 3 seconds; after that, or on the first song, it starts the song again. Repeat goes from off to
  **Repeat All** to **Repeat One** and back to off, and this phone remembers it.
- **Five buttons along the bottom**, each an icon over its name: **Queue**, **Lyrics**, the output, **Info** and
  **EQ**. **Lyrics** (the speech bubble) shows the song's lyrics in the cover's place, and again puts the cover back
  (see [Lyrics](#lyrics)). The output is AirPlay's button - a tap anywhere on it, its name too, opens AirPlay's list -
  with the name of where the music is playing under it, the name the EQ gives it ("iPhone Speaker", or what you
  renamed it); VoiceOver reads it as AirPlay, playing to that name. **Queue**, **Info** and **EQ** open one sheet over
  Now Playing on their page: **‹ Now Playing** at its top puts it away, and under that a strip - **Queue**, **Info**,
  **EQ** - moves between its three pages without closing it. There is no Lyrics in the sheet: they take the cover's
  place. VoiceOver reads the EQ button with the output's setting ("EQ, Bass Boost"), and the Queue with what's on
  ("Queue - Shuffle on").
- **•••**, at the top right beside **Turntable**, has **Info**, **Add to a Playlist…** for the song playing (while
  deadwax can be reached), **Go to Album**, **Start Radio** (with a Last.fm key on deadwax, while it can be reached -
  see [Radio and Autoplay](#radio-and-autoplay)), **Download** (or Remove Download) for the song playing and **Download the
  Queue** - every song still to play that isn't on the phone, when that's two or more. Go to album closes Now Playing
  and opens the album's page on the tab you're on. What a download item did is said for a moment at the top of Now
  Playing ("Downloading: Roads", "Downloading 23 songs from the Queue"), between **Close** and the buttons opposite
  it, never over them - or, at the larger text sizes, where a word of it wouldn't fit between them, across the screen
  just under them, over the top of the cover.
- **The speed**, when it isn't 1x: a purple `1.25x` just above the bottom row, over the gap between the output and
  Info, clear of every button - tap it to go back to 1x. At the largest text sizes it isn't drawn; the **•••** menu's first line says it instead ("Speed
  1.25x - Back to Normal Speed"), and does the same. The speed is set on [the turntable](#the-speed).
- **Turntable**, at the top right beside the •••, shows Now Playing as [a turntable](#the-turntable) instead; there
  it says **Cover**, and puts the cover back.
- **Close** at the top left, or a swipe down from the top of Now Playing, closes it. The top stops growing at the
  largest standard text size; past it, touch and hold one of its buttons to see it large.

**Tap the cover** to see it full screen, on black, as large as Navidrome has it: the cover Now Playing shows comes at
once, and the full-size picture takes its place as it arrives. Pinch to zoom (as far as 3 times for an ordinary cover,
further for a large one, up to 8), double-tap to zoom in where you tapped and again to zoom back out, and drag to look
around while zoomed - it stops at the cover's edges. To close it, swipe down when it isn't zoomed, or tap **✕** at the
top right. Only a tap opens it: a drag down on the cover is Now Playing's from its first few points, and closes it as
before. With Lyrics or the turntable showing, there's no cover to tap. A cover opens once it shows: the grey square of
one still loading, or that couldn't load, opens nothing, and an album with no art of its own opens Navidrome's
placeholder, as Now Playing shows it. The full size is asked of deadwax only while it can be reached, and a file
larger than 30 MB isn't fetched whole - the cover stays at Now Playing's sharpness; offline, a downloaded album's cover
opens at Now Playing's size. Once open, it stays up until you close it, whatever the music does behind it (the next
song, Lyrics taking the cover's place). The music isn't touched by any of it.

With VoiceOver, Now Playing's cover reads "Cover of Dummy - show full screen" (a double-tap on one that hasn't loaded
says so). Full screen, the picture reads "Cover of Dummy, by Portishead" and says how far it's zoomed: swipe up or down
to zoom, scroll with three fingers to look around while zoomed, and the escape gesture (a two-finger Z) or **Close**
closes it.

### The turntable

Now Playing has a second look, as the web app's does: the song on a record turning on a turntable.
**The button at the top right** - **Turntable** on the cover, **Cover** on the turntable - switches
between the two for as long as Now Playing stays open. Which one it opens as is **Now Playing opens
as** in [Settings](#settings) > Playback: **Cover**, the default, or **Turntable**. The button never changes
that: close Now Playing and open it again, and it's back to what Settings says. With lyrics showing, the
button turns them off and shows the other look; **Lyrics** shows them in the record's place, and
turning them off brings the record back.

On the turntable, the record takes the cover's place, as big as fits. The title and "artist — album"
move to the middle, and the time line ("2:31 of 7:05") takes the scrubber's place in the same row, so
nothing below it moves: the buttons and the row under them stay as they are. The two looks crossfade
(at once with Reduce Motion on).

- **The record's face is the album's CD art**: the `disc.jpg` (or `.png`) that the web app's **Get CD
  art** saves beside the tracks, or a disc's own (`disc2.jpg` for a song on disc 2). With none, it's a
  black record with the album's cover as its label. The app asks deadwax for it, so an album with no
  MusicBrainz release in its tags gets the plain record, as on the web. A disc with none is asked again
  the next time Now Playing opens; the app keeps the last eight it has shown, so CD art you replace
  shows once that disc has dropped out of those eight, or the app has started again.
- **It turns at 33⅓ rpm** while the song plays: a turn every 1.8 seconds. Press play and it spins up
  over about 0.4 seconds; pause and it slows to a stop. It doesn't turn while Now Playing is closed,
  the phone is locked or the app is in the background, and with **Reduce Motion** on it doesn't turn
  by itself at all.
- **The arm** moves in from the edge towards the middle as the song plays. **Drag it** to go anywhere
  in the song - its middle end is the song's end. While you hold it, the time line says **Needle up**
  and where letting go will go; the song jumps there as you let go.
- **Tap the record** to pause or play. **Play/pause** under it does the same on the turntable, and a
  pause from either winds the record down (see **Pause winds the record down** in [Settings](#settings) > Playback). If
  the song changes while your finger is on the record - it reaches its end under a resting finger,
  say - lifting your finger does nothing to the new song: it plays on, or stays paused, just as the
  change left it, and the record follows it.
- **Turn the record** to move through the song, a turn being 1.8 seconds of it, backwards too. Take
  hold of it while it plays and the song pauses under your finger; turn it and you hear it, faster or
  slower as your hand goes, backwards when you turn it back, and nothing while your finger rests. The
  time line says **Scrubbing**. Let go and the record carries on at your hand's speed: if the song was
  playing, the motor brings the record back up to speed and the song carries on from there, taking
  over from the record's sound; if it was paused, the record coasts to a stop and the song stays
  paused where it stopped - play starts from there. Tap play while a paused record coasts and the song
  starts from where the record has got to.
- **The sound is about an eighth of a second behind your hand** (0.12 s, by design: late enough
  that the touches on either side of each moment have arrived, so the pitch stays steady), and then
  whatever the output itself adds - Bluetooth earbuds add a good deal more. Debug's **Delay behind
  the hand** says what iOS reports of it.
- **Where the record's sound comes from**: a stretch of about 40 seconds of the song round where the
  record is, made on the phone from the song's download, or from the copy the app keeps of a song it
  has played - so it costs no data. A song still coming in has its stretches from deadwax instead
  (small FLAC files, cut from the same copy the phone plays), while the turntable shows and the song
  plays, and as you take hold of the record. Offline, a song that isn't all on the phone yet turns
  silently.
- **FLAC songs only**, as on the web: an MP3 or anything else turns silently, and the first time you
  turn one, a line over the foot of the turntable says **The record makes sound for FLAC songs only -
  this one moves silently.** It stays until the song changes. **Over AirPlay** the record is silent
  too (its sound would come about two seconds late), and the line says **The record makes no sound
  over AirPlay - turning it still moves through the song.** Silent or not, turning it still moves
  through the song.
- **A call or Siri** stops the record's sound, and a record you were holding is let go without the
  song starting into the call. Going Home while it coasts stops its sound at once; come back and the
  song is where the record was going.
- **With Reduce Motion on**, a flick lands where its momentum says at once rather than coasting, and
  a pause doesn't wind down. Turning the record still has its sound.
- **VoiceOver**: after **Cover** (the look button), the record is a button that says what a tap does ("The
  record: a tap pauses the song"), and the arm is "Tonearm: position in the song", read as "2:31 of
  7:05": swipe up or down to move 5 seconds.
- **Closing**: on the turntable, only a swipe down from the top row (or **Close**) closes Now
  Playing - a drag on the record or the arm never does. A record coasting back to speed as you close
  it still hands the song back where it was going.

#### The speed

**The fader** stands at the turntable's right, beside the record, as a record deck's pitch fader does:
slide its knob **up to go faster** and down to go slower, from 0.25x at the bottom to 2x at the top,
1x two thirds of the way up (at the mark, which is green while the speed is exactly 1x). Each octave
is the same distance: 0.25x, 0.5x, 1x and 2x are evenly spaced. As on the web, it's a record deck's
speed, not a time-stretch: the pitch moves with it, and the record turns at it - 50 rpm at 1.5x. A turn
of the hand is still 1.8 seconds of the song.

- **Dragging** starts once your finger has moved a little, from the speed it's at, so a touch never
  makes it jump. The speed follows your finger as you go. Coming back near the mark it snaps to exactly
  1x, with **one small tick** under your thumb, and a drag let go there stays at exactly 1x.
- **The readout** at the turntable's bottom right corner says the speed - `1.00x`, `1.25x` - in purple
  while it isn't 1x. **Tap it** to go straight back to 1x. It stays above a line laid over the
  turntable's foot. At the largest text sizes its words stop growing at what its corner can hold; a
  long press shows them large.
- **The cover** says the speed too, just above the bottom row between the output and Info (see
  [Playing](#playing)). The mini
  player doesn't show it.
- **At 1x the song is played exactly as it is**, sample for sample, as it was before the fader existed.
  Leaving 1x, and letting go of the fader at 1x (or tapping back to it), each make a very short gap - a
  few milliseconds - as the song moves into and out of the speed's path. Passing through 1x in the middle
  of a drag doesn't.
- **It stays where you left it**, on this phone, for every song, until you change it - opening the app
  again included.
- **The lock screen's clock runs at the speed**, and how far in the song is stays in the song's own
  time. **Plays** count the song heard, whatever the speed: at 2x a song counts in half the time.
- **One finger at a time**: while you hold the record or the arm, the fader takes no touch, and the
  other way round. The fader's touch area stops short of the record, so the record keeps every touch
  on itself.
- **VoiceOver**: after the arm, the fader - "Speed", read as "normal speed" or "1.25 times"; swipe up
  or down to change it by a hundredth (from 1x, up is 1.01x). Then the readout: "Speed 1.25x: back to
  normal speed", a double-tap going back to 1x - at 1x it says "Speed: normal" and is dimmed. The chip
  on the cover reads "1.25x, 1.25 times the song's speed: back to normal speed".

### Adding to the queue

**Add to Queue** puts a song - or a whole album or playlist - after the songs you've already added that are
waiting straight after the song playing, still ahead of the rest of the album, playlist or shuffle that's
playing. So with nothing added yet, the first song you add plays next, the second after it, and so on, in
the order you added them; once they've played, the next one you add plays next again. A line above the mini
player says so ("Added to Queue: Roads") for 5 seconds, and VoiceOver reads it. With nothing playing, it
just plays.

Two times the order isn't that simple (the web app's Play Last works the same way after going back):

- **After going back.** Previous, or a song tapped in the Queue's history, leaves the songs you'd added where
  they were - after the song you went back from. A song you add now goes straight after the one playing,
  ahead of them. Say you play an album of six to song 5, add **a** then **b**, and press Previous: song 4
  plays, then 5, a, b, 6. Add **c** now and it plays next: c, 5, a, b, 6.
- **In a song's last two or three seconds.** By then the next song is already lined up to follow without a
  gap, so a song you add waits for it and goes in as it starts: it plays after that next song, not straight
  after the one that was ending. If the next song was one you'd added, the order comes out as usual.

It's the one way to add songs on the phone (since app 0.13 (13)'s build of 16 Nov): every **•••** has
**Add to Queue** where it had Play Next and Play Last - a song's, and the one at the top of an album's or a
playlist's page for all of it. The web app keeps **Play Next** and **Play Last**; the phone's Add to Queue
is the web app's Play Last.

**Swipe a song right** to add it, as Apple Music's rows swipe: on an album's page, a playlist's, the
Library's Songs and All songs, and Search's songs. **On iOS 17**, the Library's Songs and All songs and
Search's songs have no swipe (it needs iOS 18): their **•••** and VoiceOver's Add to Queue still add the
song. Album and playlist pages swipe on iOS 17 too.

- **A full swipe** adds the song as you let go, with a short tap you can feel. On an album's and a
  playlist's page the swipe is iOS's own, as in Mail: how far is "full" is iOS's. On the Library's Songs and
  All songs and in Search it's past half the row, with a light tick as you pass it.
- **A shorter swipe** leaves one purple button, **Add to Queue**, standing beside the row: tap it to add the
  song. Tap the row, swipe it back, or touch anywhere else - scroll, another row or its •••, the search
  field, the Library's pages - and it closes, the purple shrinking back with the row. With **Reduce Motion**
  on, the row on the Library's Songs and All songs and in Search opens and closes at once, without sliding.
- It does just what the song's **•••** > Add to Queue does, and it's on every song row whose ••• has Add to
  Queue: while deadwax can't be reached, only on the songs on the phone (as the ••• offers it). The
  Queue's own rows, the Library's grids and a song you don't have (Search's MusicBrainz songs) have no swipe.
- **VoiceOver**: on the song itself (not its •••), the actions (swipe up or down) include **Add to Queue**.
- A swipe that starts at the very left edge of the screen still goes back, on a page you opened - and on the
  Library's Songs page, turns back to the page before (a swipe right that starts on a song adds it there).

### Queue

**Queue** along the bottom of Now Playing opens what plays after the song playing - and, above it, what you've
already played - in Now Playing's sheet, its first page (the strip at its top moves to Info and the EQ; **‹ Now
Playing** puts it away). The web app calls it Up Next:

- **Every row has its song's cover** (2 Dec), at its left - what you've played, the song playing, Playing Next, the
  album's or list's songs and Autoplay's, in Edit too - with the title over the artist and album in grey, and the
  length at the right. Under "Next from …" a row's grey line is the artist alone, as the heading has named the album.
  Every row is the same height, the song playing's too, with more room than before. **The covers come sooner** (2
  Dec): whenever the queue or the song playing changes, the covers of the song playing and of the next 24 songs are
  fetched ahead, two at a time and never in the way of what's on screen, so by the time you open the Queue they're
  mostly there; further down, covers come in as their rows scroll into view. They're the size the Library's and
  Songs' rows use - songs that share a cover share one fetch, and a cover the queue has already shown is there at
  once. A cover the app already has bigger - the song playing's from Now Playing, a song you've just played - shows
  at once while the row's own comes, and so does a bigger one still on its way (the mini player's, say) if it
  arrives first. While one comes, and for a song with none, its place is the empty square. Nothing is fetched ahead
  while deadwax can't be reached; once it's back, the covers the queue needs then are fetched ahead again, and so
  they are when you sign in again. Offline, a row shows a downloaded album's cover from the
  phone, or one the phone kept from showing it in the queue before - else the empty square. VoiceOver says nothing
  for a cover. At the larger text sizes a row
  grows with its words; the cover keeps its size. On the Mac each row of the side panel's Queue has its cover too, 40
  points tall (Row Size's Large makes it 52 - see [The Mac app](#the-mac-app)), its title over the artist and album
  (the artist alone under "Next from …"), then the length; the song playing's row is as it was.
- **What you've played**, above the song playing (app 0.8, as the web app's Up Next since deadwax
  2.1.15): one list, the newest nearest the song playing, with no headings, dates or times - scroll up
  and it keeps going, back through every song you've started, on the phone and in the web app. The Queue
  opens at the song playing, even with only a song or two left after it; scroll up for the rest.
  Nearest the song playing is what has played since you started the album, list or shuffle - songs a
  tap skipped past included, where they are on the album; above that, everything you played before it,
  in the order you played it. A song Repeat One played again, or that you started again, is one row;
  Repeat All's earlier times round are there as they played. A song you skipped after a second is there
  like any other. As you scroll near the top the next older songs come, a spinner over the top of the
  list while they do (VoiceOver: "Loading earlier songs") - and nothing you're looking at moves when
  they land. If they can't come, the top of the list says "Couldn't load the songs you played before.",
  with **Try Again**. **Tap any of them to go back to it** (as the web app does since deadwax 2.1.18):
  it plays now, from its start, and everything played after it moves back down into the Queue, in the
  order you see it - the songs between, the song that was playing (from its start, when it comes round),
  then Playing Next and the rest of the album or list, as they were. The song you tapped is where your
  finger was. Nothing is lost or reshuffled: songs you added (Add to Queue) that were still waiting keep
  their place, after the song that was playing; with Shuffle on, what comes back keeps the order it
  played in (turned on afterwards, Shuffle shuffles it with the rest - a later time round of Repeat
  All's on its own, after this one's - and off, the album or list carries on in its own order); with
  Repeat One each song's repeats come back with it, and otherwise each plays once. Tap a song from
  before this album or list and everything played since it comes back too, skips included, however
  many - shown as songs to come, not above. Each joins what you've played again as it plays (deadwax's
  record of what you played is never changed). Previous from a song you went back to plays the one above
  it (from one from before the album or list, the song again). VoiceOver calls each row "play again",
  says "Playing" and its title once it starts, and moves to the song that plays next. It reads the songs
  as one list with no heading, then the song playing's title as a heading. With a deadwax before 2.1.18,
  which refuses the Queue's account of a queue you went back in, the app saves that queue as just its
  songs, the one playing and the second (it used to try again every 30 seconds and keep nothing):
  [picked up](#picking-up-where-you-left-off) it comes back as that plain list, every song in order,
  without Playing Next or the Shuffle chip.
  What goes in it, and where it's kept: [What you've played](#what-youve-played).
- **The song playing**, where the Queue opens - on the phone the first row, lit as the selected row - and
  with Repeat One on, "Repeat one: this song plays again until you skip it." On the Mac, **Shuffle** and **Repeat**
  are under it, the same settings as on Now Playing; on the phone they're along the Queue's foot (below).
- **Playing Next**: the songs you've added, in the order they'll play, with **Clear** to take them all
  out (on the phone Clear is at the top). It's there only when you've added some.
- **The rest of the album or list this time round**, headed "From Mezzanine" for one album's songs - on the
  phone "Next from Mezzanine" - each row with its cover, its title and its artist, as the heading has said the
  album - or "Still to Play" for several albums', up to 100 of them, then "And 380 more songs." Under it, what
  comes after: "Then Mezzanine again from the top." with Repeat All ("Then Mezzanine again, in a new
  order." with Shuffle on too), or "Nothing after this song." at the last song with Repeat off.
- **Tap a song** (on the Mac, double-click it - a click selects it, below) to play it now, even from a pause.
  Nothing is taken out: tap a song further down the
  album and the songs between stay where they are, behind it - playing song 5, tap song 8, and Previous
  plays 7, then 6, as on the album - and Playing Next stays next, after it. Tap one in Playing Next and
  the songs added above it are behind it the same way. The Queue puts the song playing back at the top
  whenever it changes - a tap, a song ending, Next or Previous - and when Edit starts or ends; Shuffle,
  Repeat, Clear and Edit's changes leave the list where you've scrolled it.
- **After Previous**, a song you'd added that was still waiting stays where it was - after the song you
  went back from - so the Queue lists it there, in the album's group, rather than under Playing Next;
  **Clear** takes only the songs under Playing Next.
- **On the phone, the top and the foot**: at the top, beside **‹ Now Playing**, **History** - which scrolls up to
  what you've played - **Clear** and **Edit**; from the text size after the standard one, History and Clear are in a
  **•••** beside Edit. Along the foot, **Shuffle** and **Repeat**, lit while on, and the time left: "8 songs · 33 min
  left" - the songs after the one playing, and how long they take with the rest of this one, at the speed it's
  playing. What you've played never counts. Under a minute it says "under 1 min left", and nothing at all once
  nothing is left. It says "over 33 min left" when a song's length isn't known or there are more songs than are
  listed (and just the songs, "8 songs", when what's known is under a minute); with Repeat One on, just "8 songs";
  with Repeat All on, it counts what's listed - the rest of this time through, not every time after it. Where the
  three don't fit on one line, the time left goes under the two. On the Mac the time left is at the left of the
  foot of the panel's Queue tab.
- **Edit**, on the phone, gives each row a handle to drag it by and a red minus button that takes it out at once,
  one tap a song. A song moves within its own group (Playing Next, or the album's), and each change is
  made as you make it. What you've played isn't shown while you edit. **Done** ends Edit. Outside Edit, a row can't be swiped away, so a song isn't
  lost by accident. Inside Edit iOS has no swipe-to-delete, so the minus takes a song out with one
  tap - and there's no undo, so a quick double tap takes out the song that moves up under your finger
  too. With VoiceOver, each row's actions have Move up, Move down and Remove; with Voice Control, say
  "Show grid" to reach a minus.
- **On the Mac there's no Edit** (since 3 Dec): the side panel's Queue works like the Mac's other lists. **A click
  selects a song - it doesn't play it** - lighting its row in the lists' purple, and gives the Queue the keyboard;
  **a double-click or Return plays it** (one you've played, goes back to it, as a tap does on the phone), once. ↑
  and ↓ move the selection a row at a time, past the song playing, which is never selected; Home and End (or ⌘↑ and
  ⌘↓) go to the top and the bottom; with nothing selected, ↓ picks the first song to come and ↑ the last you've
  played. **Delete** (⌫, or ⌦) takes the selected song out at once, with no question - as Edit's minus does - and
  selects the next song (the new last one, at the end), so Delete again takes the next. Delete works only with the
  pointer over the Queue's list: with it anywhere else - over the albums, the player bar - Delete takes nothing out. A
  **right-click** on a song to come has one item, **Remove**, which does the same. Drag a song to come up or down to
  move it within its group, with no handle. What you've played and the song playing can't be moved or taken out:
  Delete leaves them, and they have no right-click. The keys are the Queue's only after a click in it - Space and
  the player's keys work as everywhere - and Escape puts the panel away. While deadwax can't be reached, a dimmed song
  can still be selected, moved and taken out, but doesn't play. With VoiceOver each song to come keeps Move up, Move
  down and Remove among its actions, and a song that can't play offline is read as dimmed.
- It closes by itself once nothing is queued.
- **Downloads**: a song asked for shows the same mark as on its album's page, at the end of its line -
  grey filled for on the phone, dotted while waiting, a ring while it downloads, amber when it didn't
  (VoiceOver reads it after the song: "Roads, play now, Downloaded"). The Queue has no download button
  of its own: Now Playing's **•••** > **Download the Queue** is it. While deadwax can't be reached, songs
  not on the phone are dimmed and a tap on one does nothing; in Edit you can still move or take them
  out. The song playing is never dimmed.

**Shuffle**, turned on while a song plays, keeps that song going and shuffles every song of the album
or list you haven't heard this time round. Turned off, the album's own order carries on from the song
playing. Either way the song playing goes on, untouched, and songs you added keep their order, ahead of
the rest.

### Radio and Autoplay

With a Last.fm key on deadwax (`LASTFM_API_KEY`) and **deadwax 2.1.44 or later**, songs of your library that Last.fm
calls similar can carry on from a song, or from the end of whatever you're playing. Without the key neither is
there.

- **Start Radio**, in a song's **•••** - on an album's page, a playlist's, the Library's Songs, Search's songs and an
  artist's Top Songs (on the Mac, the song's right-click) - and in Now Playing's **•••** for the song playing: the song
  plays at once, from its start, as a new queue, and deadwax is asked for songs like it. **From Now Playing that means
  the song playing starts again from the beginning**, and what was queued after it is replaced by the radio. Ten of
  the songs it finds in your library follow it in the Queue, as the list's own, in deadwax's order (another artist
  next wherever one is left); as the radio nears its end - when two songs are left after the one playing, so on its
  third-to-last song - ten more come, up to a hundred in all. None is a song already in the queue (the same song, or one of the same title and artist - a "2011 Remaster"
  of it too), what you've played in it included, nor the song you started from. If Last.fm knows nothing like it
  in your library, "No similar songs in your library." shows and the song plays alone; if deadwax couldn't get them
  just then, "Couldn't start the radio just now." - and it's asked again 30 seconds later (at once when the next song
  starts), three times in all. Start Radio isn't in the menus while deadwax can't be reached, nor for a song of an
  album deadwax no longer has; an album's or a playlist's own ••• (all of its songs) has none.
- **Autoplay**, along the Queue's foot after **Repeat** (on the Mac, the Queue panel's chip after Repeat's, and
  **Controls > Autoplay**, ticked while it's on - the same setting): **off** until you turn it on, and kept on this
  phone or Mac alone. While it's on, a queue nearing its end - two songs left after the one playing, so on the
  album's third-to-last song - gets ten songs like its last one, under a heading of their own, **Autoplay**, after
  the album's or list's ("From Currents"); the album ends and they play on, and ten more come as they near their
  end. It never starts the music by itself. Turned off, the Autoplay songs still to come go out of the Queue and the
  album stops at its end, its heading and Repeat All's "Then … again" line naming the album again, and Repeat All
  then repeats the album alone - one that has already played stays where it is in the queue. Turned off in a song's
  last moments, it's done as the next song begins. A radio's songs stay. On the Mac, where the Queue panel's three
  chips don't fit on one line, Autoplay's goes on a line of its own under Shuffle and Repeat. VoiceOver reads it as
  selected while it's on, with the hint "Keeps playing similar songs from your library when the queue ends."
- Neither adds anything while **Repeat** All or One is on, nor during the Library's **Shuffle** (which goes on by
  itself). Turning Repeat on doesn't take Autoplay's songs out: they're queued songs by then. While the queue has a
  radio, or songs Autoplay added, **Shuffle** can't be turned on - it's dimmed in the Queue, on Now Playing, on the
  Mac's player bar and in Controls, as during the Library's Shuffle: shuffling would mix them into the album. If
  Shuffle was already on, you can still turn it off.
- While deadwax can't be reached, a radio or Autoplay adds only songs on this phone, and asks for nothing new; the
  ones it passed over for not being on the phone come once deadwax is back.
- Their songs are the queue's like any other: tap one, or in **Edit** move one (among the songs under its heading) or
  take one out - one taken out isn't added back. They're queued at the level **Normalization** gives a playlist's
  songs, and played, counted and kept in what you've played as any song is. The radio itself isn't kept: a new queue
  ends it, and after the app is opened again its songs are plain songs of the list - Autoplay, if it's on, carries on
  from the end as for any queue. The web app picks the queue up as one longer list.

### Lyrics

**Lyrics**, second in Now Playing's bottom row, shows the song's lyrics in the cover's place, as
Apple Music does: the title, the scrubber and the buttons stay where they are. The speech bubble is
filled and purple while lyrics are on. Tap it again for the cover. Lyrics stay on from song to song,
and each time you open Now Playing, until you tap **Lyrics** again or quit the app.

- **Synced lyrics** (most of what deadwax saves): the line being sung is white, the rest dimmer, and
  it's kept about a third of the way down, the lyrics moving up as each line comes. In a long break,
  or an intro of four seconds or more, three dots light one by one until the next line.
- **Scroll** to read ahead or back: the lyrics stay where you put them, the line being sung still
  lighting up. About four seconds after they come to rest they go back to the line being sung, while
  the song plays. Paused, they stay put until you press play. Scrolling them never closes Now
  Playing; a swipe down from the top row, Close's, does.
- **Tap a line** to play the song from there, from a pause too.
- **Lyrics saved without timings** show whole, under "These lyrics aren't synced to the song.", every
  line white, and don't move by themselves. Their verses run together, as Navidrome reads them.
- **A song with none** (an instrumental, or none found yet): **Lyrics** is dimmed and does nothing.
  With lyrics on, a song with none shows its cover, **Lyrics** still lit, and the next song with
  lyrics shows them again.
- **"Couldn't load the lyrics."**, with **Try Again**, when deadwax couldn't get them just then
  ("Can't connect to deadwax." when the phone can't reach it). "This song isn't here any more - it
  may have been moved or deleted." means Navidrome no longer has the song the queue names: play it
  again from its album.
- The background goes darker under lyrics, so the dimmer lines can be read over any cover.

A song's lyrics are asked for as it starts, whether Now Playing is open or not, so **Lyrics** is right
the moment you open it - never while the phone is locked - and, while lyrics show, the next song's a
little before it starts. They're the lyrics deadwax saved beside each song ([the library
guide](library.md#lyrics) has how), read through Navidrome, as the web app shows them.

**Downloaded songs keep their lyrics**, so they show offline too. A song downloaded before app 0.4
gets its lyrics the next time the app opens with deadwax in reach. Lyrics changed on deadwax (**Get
Lyrics**, or re-timed) reach a downloaded song the next time it plays with deadwax in reach. Offline,
for a song with none kept, **Lyrics** is dimmed: "Lyrics - not on this phone". Removing a download
removes its lyrics.

**With VoiceOver**, each line says its words, its time ("1:23", and "now" on the line being sung) and
"Plays from here."; a double tap plays from it. The rotor's Actions have "Go to the line being sung".
While VoiceOver is on a line the lyrics don't scroll away from it. **Larger Text** makes the lines
bigger, wrapping. **Increase Contrast** makes the dim lines brighter and the background darker;
**Reduce Motion** makes the lyrics jump to each line rather than scroll; **Reduce Transparency**
takes away their soft top and bottom edges. Nothing about lyrics is on the lock screen.

### Info

**Info** (Now Playing's bottom row, or its **•••**) opens in Now Playing's sheet, on its Info page, and has an
**About** tab (on the Mac, the side panel's Info tab - see [The Mac app](#the-mac-app)). Since 2 Dec's build (still
0.13) it reads in this order on the phone and the Mac alike - the ways on near the top, then a group for each kind of
fact. On the phone each group's heading is white and larger than the rows under it, with more room above it. On the
phone:

- **The song's row** at the top: its cover, title and artist, and its album and year ("Wilco (The Album) · 2009").
  An admin's **About** and **Debug** under it.
- **Go to Album** and **Go to Artist**: each puts Now Playing away and opens the page.
- **Credits**: who played on the song, from MusicBrainz. The heading says whose they are: "Credits · On This Song"
  when MusicBrainz credits the song itself, "Credits · On the Album" when it only credits the whole album, and "The
  Band in 1980" when it credits nobody but knows who was in the band the year the album came out ("The Band's
  Members" when it doesn't say when each of them was in it). Each person is a row - their name, and what they did
  ("lead vocals", "bass guitar", "drums · left 1978") - and tapping one opens their MusicBrainz artist page. Then
  **Written by** (or **Music by** and **Words by**) and **Produced by**, a line each. Under them a line saying where
  they're from - "From MusicBrainz", or "MusicBrainz lists these for the whole album, not song by song.", or for the
  band "... These were the band's members that year; others may have played." ("MusicBrainz has no credits for this
  album, and doesn't say when each member was in the band. Everyone listed has been a member at some time; not all of
  them will have played on this." under "The Band's Members") - and **N More Credits** ("4 more credits"), which shows
  the rest of the production where it is: engineers, mix, mastering. When MusicBrainz has none: "MusicBrainz has no
  credits for this album yet." and **Add Them on MusicBrainz**, which opens the release's page on musicbrainz.org in
  Safari, beside the app. For an album that isn't matched to a release: "This album isn't matched to a release, so its
  credits can't be looked up." - and, for someone who may edit albums (**Edit albums**; **Look after the library**
  alone isn't enough), **Choose a Release in Edit Album**, which opens Edit album; once a release is chosen and
  Navidrome has scanned the album, Info looks its credits up afresh. While they're on their way the group says
  "Loading credits", and the rest of Info is already there; if MusicBrainz didn't answer in time, "Credits couldn't be
  looked up just now." and they're asked again the next time Info opens. Credits once shown are kept until the app is
  closed, so going back to a song shows them at once - also while deadwax can't be reached. Out of reach, a song whose
  credits weren't seen has no Credits group at all - not even "Loading credits" for a moment. A long list of what
  someone did takes at most a little over half the row, wrapping onto more lines, so the name beside it always shows.
- **The Song**: **Track** ("4 of 10"), **Disc**, **Length**, **Played** - "19 times · today", the day ("yesterday",
  "3 days ago", "12 Nov") only when Navidrome says when it last played, and no Played row for a song never played -
  and **Written by**, from the song's composer tag, only when Credits doesn't name the writers itself: once
  MusicBrainz's answer has a Written by (or Music by and Words by) line, the writers are said there alone. While the
  credits are loading, couldn't be looked up, or can't be reached, Written by stays here.
- **The Album**: **Released**, **Label**, **Songs**, with logins on **This pressing** - which pressing it is - and
  then **Album Info**, which opens [everything known about the album](#album-info) inside Info - its Back goes back to
  Info. From a playlist, it's the whole album's, not only the playlist's songs of it.
- **Sound** (below): **Format**, **Size** - the file's size and bit rate, "24 MB · 921 kbps", when Navidrome gives
  them - **Plays from**, **Normalization**, **Gapless**, and the **EQ** while it's on.
- **On the Server**, for an admin: **Folder**, the album's folder on the server (it was The album's last row until 2
  Dec).

On the Mac, the same groups in the same order, each a box:

- **The song's row** at the top: its cover, title and artist, and its album and year. (Until 2 Dec a line of its
  format and size sat under them; those are Sound's rows now.) An admin's **About** and **Debug** under it.
- **Go to Album** and **Go to Artist**, a row of buttons.
- **Credits**, with nothing folded away: who played on it under **On This Song** (or **On the Album**, or **The Band
  in 1980**) - click a name for their MusicBrainz artist page - then **Written By**, then **Production**: each job
  (Producer, Engineer, Mix, Mastering and the rest) with its people, and **Recorded** ("April to May 1980") when
  MusicBrainz dates the players' credits. The same lines under it, and the same ways on, as the phone's.
- **The Song**, **The Album** - with **Album Info** a small button under its rows (it was beside Go to artist until 2
  Dec) - **Sound** and, for an admin, **On the Server**, with the phone's rows.

Info's headings stand out on the Mac: each box's title is white and bold, larger than the grey titles of the Mac's
other boxes (an album page's Properties, Edit album's), and inside Credits each head - On this song, Written by,
Production - is white and bold over a thin line (none over the box's first). The names and values under them are a
shade softer than the headings. Everything the side panel's Info shows looks the same: Album info opened from The
album's button, and the Album info of an album selected in a list, have their boxes' titles white and bold and their
values that softer shade. An artist selected in a list has no box titles to make white: its Info is the artist's
picture, name, Go to artist and About, as before. An album page's own Album info (its **•••**, or a right-click) keeps
the grey titles.

**Info for any song**: on an album page, a song's **•••** has **Song Info** (VoiceOver has it among the row's actions),
which opens Info for that song rather than the one playing - on the phone in a sheet of its own (**Done** closes it),
on the Mac in the side panel, with the song's row selected. On the Mac, the side panel's Info follows the song row
selected on an album page ("Selected Song" at its top) and goes back to the song playing when no row is. It's that
song's About and Credits; its Sound is its **Format**, **Size** where Navidrome gives it, and **Plays from** - Gapless,
Normalization and the EQ are how a song is played once it's queued - and it has no Go to album (the album is the page
you're on) and no Debug tab. Selecting the song
that's playing shows its Info as playing - "Playing" at its top, with its Debug tab, Gapless, Normalization and the EQ.
Starting the album from its page - double-clicking a song, Return on one, or **Play** or **Shuffle** in the toolbar -
lets go of the selected song, so Info goes back to the song playing; a single click still selects a song to look at.

On both:

- **Sound**: the file's **Format** ("FLAC 16-bit 44.1 kHz"), its **Size**, **Plays from**: "This phone - checked" (or
  "checked by size", or "not checked yet") for a song downloaded to the phone, "Streamed from deadwax" for one that
  isn't; **Normalization**: what was done to this song's level, and from what. For example "Album volume matching,
  3.6 dB quieter", "Song volume matching, 2.1 dB louder - as loud as it can go without distorting", "Measuring the
  album… (3 of 10 songs)", "Off for this song - only FLAC songs are adjusted", or "Off" when Normalization is off;
  **Gapless** (always On: the app joins every song end to end); and **EQ**, only while the EQ is on: what it's set
  to, on which output, and its preamp - "Bass Boost on James's AirPods Pro, preamp -6.1 dB".
- **One typeface in a row of facts** (since 2 Dec): every value is in the same face as the words around it - a
  number, a length, a size or a format no longer switches to the fixed-width readout face - and only a folder's path
  (On the server's Folder) stays fixed-width. The same holds in [Album info](#album-info) and the Mac album page's
  Properties, and since the build after, in the rest of the app's lists of facts: Settings' **About** (deadwax's
  Version and the App's) and the About row's version on Settings' first page, this device's **Downloads** (the
  Downloads row's size, and on the Mac the This Mac box's Downloads and Free space), Edit Album's **Delete** (on the
  iPhone its **Tracks** row; on the Mac the count and "and 2 other files:" at the top of its grey box) and a track's
  every tag (its numbers - #, Disc, the dates, BPM, Length, Bitrate, Sample rate, Bit depth, Size - and its codes and
  ids: Catalog #, Barcode, ISRC and the MusicBrainz ids). Still fixed-width there: a folder or file path (Delete's
  Folder), a file's name (a track's File name, and the other files' names under Delete, on both), deadwax's address
  (on This Phone, in the Mac's This Mac box and on the sign-in screen) and the EQ's **Preamp**, which ticks as you
  drag a band. The readout face stays
  where numbers stand alone or line up: the clocks under the scrubber and in the player bar, a track list's lengths and
  plays, the Queue's lengths, the Mac's status bar and the event log.

An admin also has a **Debug** tab, its groups headed as About's are: the file, what was sent to the phone and how
it's being played (**Sent as**, **On This Phone** - the downloaded copy's check, and for a FLAC its fingerprint, bits,
rate and channels -, **Normalization** in numbers like "Album, -3.60 dB · the album at -14.4 LUFS",
**Gapless**, **Output**, **Conversion**, **Lane**, **Buffered ahead**, **Last start** and **EQ** -
"Filtering: 4 filters at 48 kHz, preamp -6.1 dB", "Off: every sample passed through untouched" or
"Changing: crossfading to the new curve"), and every field Navidrome sent about the song and its
album.

## Settings

**Settings** is the web app's **Settings** too (the phone called the tab You until the build after app 0.13's Manage -
still 0.13 (13) - and the web app until deadwax 2.1.35). Its first screen is a short list, as the iPhone's own
Settings is: each row opens a page of its own, and **Back**, or a swipe in from the left edge, comes back. Tap
**Settings** in the tab bar on one of its pages and it goes back to the first screen; tap it again there, and it goes
to the top.

- **At the top**, a card: your initial in a circle, who you're signed in as - or "No sign-in needed" with logins off -
  the address deadwax is at, **Admin** for an admin and **Sign Out** (with logins on; it is Account's). Under it, in
  amber, "Some things an admin let you do are off for now - sign out and in again to get them back." when deadwax
  says so. VoiceOver reads the card as one heading, Sign out among its actions.
- **Getting Albums**, **Playback** and **Downloads**, each opening its page - Downloads with what's on this phone at its
  right ("2.1 GB"). Under the three, only while something is happening: "Downloading - 6 songs to go", what it's
  waiting for, or, in amber, "2 songs didn't download".
- **Manage**, for someone who may look after deadwax - an admin, everyone with logins off, or someone an admin gave
  a permission to: the tools you may use, each a page of the app's own (see [Manage](#manage)).
- **Account**, with logins on.
- **This Phone**, with the name or IP deadwax is at on its right ("192.168.1.20", "bearded-dragon").
- **About**, with the app's own version on its right, **0.13 (13)**.

The first screen asks deadwax who you are the first time it shows, and again when you pull it down: Manage, Account
and About follow what it last said.

**Each choice is one row with a menu.** A row says the setting's name, and what's chosen at its right. Tap it and a
menu of the choices opens, the chosen one ticked; tap another to choose it. What a choice does is said under the row -
for Normalization and Download over, what the chosen one does, first. VoiceOver reads the row's name and what's chosen
("Normalization, Automatic"), and Normalization and Download over add what the chosen one does; a double tap opens the
menu. A switch (Confirm before cancelling, Pause winds the record down) is still a switch - the purple one, which
VoiceOver reads as a switch, on or off.

Every page is flat since the build after the phone went flat (still 0.13): its rows on thin lines, its notes under them
in grey, nothing in a grey box. On the Mac, Settings is one page of boxes instead - the same rows, see [The Mac
app](#the-mac-app).

### Getting albums

The web app's three, each a menu:

- **When I tap Get**: **Show Me the Sources** (the default) or **Pick the Best Source for Me**.
- **Quality floor**: **Any** (the default), **320 kbps**, **Lossless** or **24-bit**.
- **Format**: **Any**, **Prefer Lossless** (the default) or **Lossless Only**.

Under them, the web app's note: "“Show me the sources” lets you choose each download yourself. “Pick the best
source for me” downloads the best match that meets your quality floor, and shows you the sources instead when
nothing matches well, or when you already have the album or are getting it." - and how the floor and the Format
are used (see [Getting an album](#getting-an-album)). They're your account's, kept on deadwax, so a choice on the
phone is the web app's too, and the other way round: the page asks deadwax for them each time it opens, on a pull
down and when deadwax can be reached again, so one changed in the web app shows here. A choice shows at once and is
saved behind it. Until deadwax has first answered, the three rows show nothing chosen and can't be tapped; while it
can't be reached, they show what was chosen but can't be tapped, and "Getting albums works once deadwax is back."
says why. A choice deadwax doesn't keep goes back, with "Not saved." and why under the three (VoiceOver says it).
With deadwax's database unwritable, "deadwax can't keep these: its database isn't writable." - and "Tell whoever
runs deadwax." for anyone but an admin.

Then **Confirm before cancelling**, a switch, on by default - "The ✕ on a download in Requests asks first. Kept on
this device." Off, the ✕ on a card in [Requests](#requests) cancels at once. It's this phone's, not your account's,
as it is each browser's in the web app. On the Mac it's a checkbox, and its note names the Mac's own buttons: "Cancel
on a download in Requests asks first, and so does Leave. Kept on this Mac."

### Playback

- **Gapless**: On. "Albums play straight through, with no gap between songs." It isn't a setting:
  the app always plays this way.
- **Now Playing opens as**, a menu: **Cover** (the default) or **Turntable** - what Now Playing shows each
  time it opens. "What you see first when you open Now Playing. The button at its top right switches
  between the two while it's open." See [The turntable](#the-turntable).
- **Pause winds the record down**, a switch: on by default. On the turntable, a pause - a tap on the record,
  or play/pause while it shows - slows the music to a stop over about a second, as a real record deck
  does, and the song stays paused where the sound stopped. Off, the sound stops at once (the record
  still spins down). Pausing from the cover, the lock screen or the mini player always stops at once.
  Both are kept on this phone.
- **Normalization**, a menu: brings songs to an even loudness, the way the web app's does. Four choices, and under
  the row what the chosen one does:

  | choice | what it does |
  | --- | --- |
  | **Automatic** (the default) | An album you play keeps one level for the whole album, so its quiet songs stay quiet beside its loud ones. Anything else - a playlist, a shuffle, a song you add with Add to Queue - is levelled song by song. |
  | **By Song** | Every song brought to the same loudness, even the quiet and loud songs of one album. |
  | **By Album** | Every song at its album's level, even when it plays on its own or in a playlist. |
  | **Off** | No levelling: every song plays exactly as the file is, bit for bit. |

  Only FLAC songs are levelled; other files play as they are. The level is held under each song's
  peak, so nothing is made louder than it can go without distorting. The first time an album is
  levelled, deadwax measures it, so its first song can take a few seconds to start. It waits 20
  seconds at most, then plays the song as it is that time, and Info says "Not this time - the
  album was still being measured" ("the song was" for a song levelled on its own). One song
  running into the next never waits. The choice is kept on this phone, and takes effect from the
  next thing you play.
- **EQ**: the output playing now under it ("iPhone speaker", "James's AirPods Pro") and its setting
  at the right ("Off", "Bass Boost", "Custom"). It opens the [EQ](#eq) for that output. Each output
  keeps its own EQ, and it's kept on this phone.

### Downloads, Account, This phone and About

- **Downloads** is [Settings > Downloads](#settings--downloads).
- **Account**, with logins on: **Change Password**, then **Sign Out**. Change password opens a page of its own
  ([Change password](#change-password)) - your Navidrome password changed from the phone. It isn't there for the
  emergency `deadwax` sign-in, which has no Navidrome password to change. **Sign Out** ends this phone's session and
  stops what's playing. With anything downloaded, it adds that your downloads stay on this phone for when you sign in
  again. If deadwax can't be reached, it says "Couldn't reach deadwax, so you're still signed in - try again."
- **This Phone**: deadwax's address, **Change Address**, and **Debug**, for an admin (with logins
  off, everyone is one).
- **About**: deadwax's version, whether logins are on (for an admin), and the app's own version,
  **0.13 (13)**. If deadwax didn't answer when it was last asked who you are, why is said under them, and deadwax's
  version stays the one it last gave ("Not known" only if it has never answered); pull the page down to ask again.

Account and About ask deadwax again when you pull them down, as the first screen does.

### Manage

Settings > **Manage** is deadwax's tools for looking after it, as many of them as you may use. They came into the app
one build at a time (Phase 8), and every one is a page of the app's own - none opens Safari. Top to bottom, each only
for someone who may use it:

| row | who has it | opens |
| --- | --- | --- |
| **Edit an Album** | Edit albums or Look after the library | **Choose the Folder**, in the app: every album folder deadwax's library has, with a search at the top - tap one and [Edit album](#edit-album) opens for it. It's the way to a folder Navidrome doesn't list. An album's top **•••** has **Edit Album** too ([An album's page](#an-albums-page)). |
| **Needs a Look** | Look after the library | [**Needs a Look**](#needs-a-look), in the app: the albums that need fixing and the new downloads nobody has looked at, worked through one after another in Edit album. How many albums it lists is at the row's right. |
| **Library Care** | Look after the library or Edit albums | [**Library Care**](#library-care), in the app: Rescan (Look after the library's), and covers, CD art and lyrics fetched for every album without (Edit albums') - and, with logins on, In nobody's library. |
| **People** | an admin, with logins on | [**People**](#people), in the app: unlocked with your own Navidrome password, every Navidrome account - each with its permissions, Reset password…, Make admin and Remove… - Add a person, and the names deadwax keeps things for with no account. |
| **Server Settings** | Settings and the log | [**Server Settings**](#server-settings), in the app: whether deadwax reaches MusicBrainz, slskd and Navidrome, and every setting of the server's, a group to a page, saved together. |
| **Event Log** | Settings and the log | [**Event Log**](#event-log), in the app: what deadwax has said since it started - the last 500 lines - newest first, each new line as deadwax logs it. |

An admin has every row. With logins off everyone does, but People: there's nobody to manage. Someone with none of
these permissions has no Manage at all ([Sharing deadwax](sharing.md#admins-permissions-and-everyone-else) has what each
one gives). The rows follow what deadwax last said of you: Settings asks again the first time it shows and on a pull
down. If an admin took a permission away since, the page it opens says "This page needs a permission an admin hasn't
given you - ask one if you need it." - and People, its own words: "Only an admin can open People - it comes with
being a Navidrome admin."

Nothing is said under the rows. Every row opens while deadwax can't be reached: each page says it needs deadwax, and
reads what it shows once it's back. All of them open as whoever is signed in to the app.

VoiceOver reads each row as one that opens a page, Needs a look with its count ("Needs a look, 3 albums"). The rows
grow with the text size.

An artist's pictures and names are managed from [the artist's page](#managing-an-artist), as in the web app. The web
app's **Connections**, in its Settings, is at the top of [Server settings](#server-settings) on the phone.

**Nothing in the app takes you to the web app.** Every managing tool - Manage's rows, an album's **Edit Album**, an
artist's **Artist Images…**, **Which artist is this?** and **Move albums to …**, Account's **Change Password** and the
Library's **Set Up Navidrome** - is a page or a sheet of the app's own. (Until the build after People, the app still
had the pieces of its old way out to the web app in Safari, unused; that build took them out, and deadwax's own tests
now refuse a new one.) The app has three links out, and none of them is to deadwax:

| link | where | opens |
| --- | --- | --- |
| **This Pressing on MusicBrainz**, **Every Pressing on MusicBrainz** | [Album info](#album-info) | the release's and the release group's pages on musicbrainz.org |
| **AutoEq on GitHub** | the foot of a correction's page in the [EQ](#autoeq-a-correction-for-your-headphones) | AutoEq's project on GitHub |
| **Sharing deadwax** | [People](#people), only if logins are turned off on deadwax while the app is open (People isn't in Manage with them off) | the [Sharing deadwax](sharing.md) guide, on GitHub - deadwax's tests keep it to that page |

Each opens in your browser (Safari unless you've changed it), beside the app; the music keeps playing.

### Needs a look

**Needs a Look** (Settings > Manage > Needs a Look, for someone with **Look after the library** - an admin, or
everyone while logins are off) is the web app's review queue on the phone: the albums whose tags, folder or cover need
fixing, the albums Navidrome doesn't list, and the new downloads nobody has looked at yet. It's a page pushed on
Settings, and each album on it opens [Edit album](#edit-album). On the Mac it's a page of its own, the list beside the
album's editor ([below](#needs-a-look-on-the-mac)).

**Its count** - how many albums it lists - is at the right of its row in Settings > Manage ("99+" past 99; nothing
when there are none, or before deadwax has said), never on a tab. It's asked only while Settings or Needs a look is
on screen: as either comes up, on a pull down on either, as the app comes back from the background with one of them
up, and after anything Edit album or an artist's tools write while one of them is up - an apply, a Get, a delete, a
mark, an album noted as looked at, Save, Move. It isn't asked as the app starts on another tab: opening Settings asks
it. deadwax answers it from its saved scan, without reading the disk. A count that can't be had leaves the last one.
Someone without Look after the library has no row, so no count.

**At the top**, the page's large title, and at its right **Marked fine · N** while any album has every issue marked
fine ([below](#the-strip-and-marked-fine)). Without Edit albums, "Fixing it needs Edit albums, which an admin hasn't
given you." is said over the list. When deadwax can't save to its database, an amber line warns that an album you mark
"It's Fine as It Is" will come back (check `DB_PATH`).

**The list.** "Reading the library" while deadwax reads the library (the first time on a big library, a minute or
more); if that fails, "Couldn't read the library." with **Try Again**. Then the strip (below), and a line under it,
there even when empty so nothing jumps: "Checking the library…" while it's read again, "Couldn't check the library
just now." with **Try Again** when that failed, or why some albums may not have been checked against Navidrome
("Navidrome isn't set up, so no album is checked against what it lists. …"). Each album is a card on a thin line: its
cover, its name, its artist and edition, its folder in the typewriter face, a ›, and under them what's wrong, each a
dot and its words - **New** in purple for a download nobody has looked at, then each issue in amber as Edit album
names it ("No cover art", "Not matched to MusicBrainz"…) - running onto more lines as it needs; at the accessibility
text sizes each is a line of its own. "Nothing needs a look." when nothing does. Under the cards: "An album leaves
this list once its issues are fixed or marked fine." When deadwax has no library to read (`LIBRARY_PATH` unset or missing), it
says so in the list's place. Pull down to read the library again; it's read again too each time the page shows anew,
and when deadwax comes back into reach. These words are the page's own: a read Edit album makes that fails says
"Couldn't read the library." in Edit album, and "Couldn't check the library just now." here.

<a id="the-strip-and-marked-fine"></a>**The strip** under the title picks what the list shows, as the web app's chips
do, each with how many: **All** - the number Settings' row says - **Newly Added** (when there are any), and one per
kind of issue (the most albums first); the one showing is white over a short purple line, and the strip scrolls
sideways when they don't all fit. **Marked fine · N**, at the top right, shows the albums whose every issue you marked
fine - the one way back to such an album's Edit album when Navidrome doesn't list it - each with "Marked fine" on its
card; it's bold while they show, and tapping it again goes back to All. A choice that empties goes back to All.

**Working through it.** Tap an album: Edit album opens on its folder, with ‹, where you are ("2 of 9", in the
typewriter face) and **Skip ›** in a row over its foot - over Revert and Apply, over Tags' and Delete's buttons, and at
the foot alone on Artwork and Lyrics - purple words, staying put under the keyboard with the foot. Do whatever the
album needs - apply a release, edit its tags, get its cover, mark it fine, delete it - and **Skip** becomes **Next
Album ›**; once a release has been applied, **Apply** itself becomes **Next Album** (on the last album it stays Apply),
and changing a field brings Apply back. ‹ goes back one. Each step opens that album in the same Edit album.
Underneath, the list holds still while you work: an album you fixed, marked fine or deleted keeps its card, saying
**Fixed** in green, **Marked fine** or **Deleted**, faded, followed through a rename. Stepping away from an
album - ‹, Skip, Next album, or closing Edit album - notes it as looked at, which is what stops a new download being
New (its issues stay), and the count follows. Deleting an album leaves Edit album up, saying "Deleted …", with **Next
Album** to go on. If the album you step to has gone from the library since the list was read (deleted or moved
elsewhere), the run ends and Edit album closes. Once it ends, the list stays as it was until deadwax has read the
library again, then it's worked out afresh - albums put right leave it. The steps are dimmed until everything done to
the album on screen has settled: while something is being written or marked and until the library has been read again
after it, while the library is being read, while Release or Tags waits for that read (Look again, if it failed), while
a delete that got no answer waits to be found gone or not - and while deadwax can't be reached. With something typed
and not applied, a step asks "Discard changes?" first, as Close does, and Discard steps only if the steps are still on.
Opening a picture full size (Compare covers, the cover or CD art, a track's picture) and closing it again leaves the
run as it was; only Edit album closing ends it.

**While deadwax can't be reached**, a page that hasn't read the library yet says "Managing needs deadwax. This opens
once it's back." and reads it once deadwax is back; one that has keeps its list under the amber line Edit album shows
("deadwax is out of reach - this is how it was, and nothing here can change until it's back."), its rows can't be
tapped and a pull asks nothing - and the library is read again once deadwax is back. If an
admin took Look after the library away, it says "This page needs a permission an admin hasn't given you - ask one if
you need it.", and asks nothing. When your session ends, nothing is read, noted or counted under the sign-in; sign in
again and the page reads the library again, and the count follows.

VoiceOver reads each card once - its album, artist and edition, and what's wrong with it or what became of it ("The
Slow Rush, Tame Impala, New, No cover art"), with "Open" on the one Edit album has open - the strip as tabs ("All, 12
albums", selected), and Marked fine · N as "Marked fine, 2 albums". Edit album's bar reads as "Previous album", "2 of
9" and "Skip" (with "Leave this one for now and move on") or "Next album", and each step is said: "3 of 9: The Slow
Rush". With Reduce Motion on, cards don't slide as the list changes. Every line grows with the text size.

<a id="needs-a-look-on-the-mac"></a>**On the Mac**, the sidebar's Needs a look is one page: the list at the left and
the album's editor at the right - the very editor Edit an album has, its tabs and its foot. Over the list, **Show** and
its pop-up ("Every Issue · 3 Albums", and each kind of issue with how many albums), then **Marked Fine · 2**, lit while
it shows; in a narrow window Show's word goes first, then Marked fine moves into the pop-up, then the pop-up says just
Show. The list: Album with its cover and its issues - the first one and "+2" when they don't all fit, every one under
the pointer with the folder - then Artist and Issues, how many each still has. Under it: "The count in the sidebar and
this list always agree: an album leaves once its issues are fixed or marked fine." Click an album (or reach it with
the arrow keys and let it rest a moment): its editor opens beside the list in the same run as the phone's, with ‹, "1
of 3" and **Skip ›** under its chip. Clicking another album while the run lasts steps to it, as Skip does; with
something typed it asks **Discard changes?** first (Keep editing leaves the album open selected), and so does a choice
in Show or Marked fine, which ends the run - never while an apply is still going or the folder is being read again
after it. The foot has **It's Fine as It Is** at its left on every tab - it marks fine this album's issues, no other's
- and, with two or more issues left, Release's Needs a Look box has **It's Fine** at the end of each issue's line,
which marks that one alone (it needs deadwax 2.1.70 or later: an older deadwax forgets the issues marked fine before).
Any mark, of one issue or all, also counts as looking at the album: a new download stops being New. The foot under
Release says what's most pressing, as Edit an album's does (a problem, an error, what an Apply did) - on one line,
cut short when it's long (the pointer and VoiceOver have it whole, and What Apply Does says every problem), with
**Show** only while it fits - else "After Apply, Next album takes its place." while an album follows; once a release
is applied, the purple **Apply** is **Next Album**. When the steps are dimmed because the library or your files
couldn't be read again, the editor says so over its tabs, whichever is open, with **Look Again**. The status bar says
how many albums need a look - the number beside Needs a look in the sidebar - and how many are marked fine, then
Navidrome's note. ⌘R reads the library again. **View > Previous Album** ⌘[ and **Next Album** ⌘] are ‹ and Skip ›,
and File's ⌘S is the foot's Apply (see "Edit album's keys" in [The Mac app](#the-mac-app)). Right-click an album for
**Open Album** - its page, over this one, which waits under it - **Copy Path**, and **It's Fine as It Is**, which marks
it fine without opening it. While the editor holds something typed, the window can't be closed and the page stays
under anything opened over it, as Edit an album's does.

### Library care

**Library Care** (Settings > Manage > Library Care) is the web app's Library care on the phone: **Rescan**, for
someone with **Look after the library**, and the runs that fetch **covers, CD art and lyrics** for every album
without, for someone with **Edit albums** - an admin, or everyone while logins are off, has both. It's a page pushed
on Settings. Each part shows only for whoever has it, and the line at the top names only those: "Rescan the library
after changing tags in another program, and fill in missing covers, CD art and lyrics across many albums at once -
one album at a time, and Stop ends a run after the album it's on." with both; with Rescan alone, "Rescan reads every
file of the library again - use it after changing tags in another program."; with the runs alone, "Fill in missing
covers, CD art and lyrics across many albums at once - one album at a time, and Stop ends a run after the album it's
on."

"Reading the library" while deadwax reads it; if that fails, "Couldn't read the library." with **Try Again**; when
deadwax has no library to read (`LIBRARY_PATH` unset or missing), it says so instead. Then:

- **Rescan**: the **Rescan the Library** button, with how many albums the library holds and how old the scan is
  beside it ("7 albums · 3 min ago"; VoiceOver hears the whole line, "7 albums · 87 tracks · 425 MB · Scanned 3 min
  ago in 2s", which is the Mac's Last read), and over it why it's there: "Use Rescan after editing tags in another program:
  deadwax spots a changed album by its folder's date, and editing tags in place doesn't change it. Albums added from a
  download show up without it." Rescan reads every file again - "Rescanning…" on the button, "Rescanning - reading
  every file again…" in the line above, a minute or more on a big library - and the count beside Needs a look follows
  once it's done. If it gets no answer in five minutes, it says "deadwax may have finished this - looking again" and
  reads the library to see. If reading it again fails, "Couldn't read the library just now." with **Try Again** (under the words, across
  the page, at the largest text sizes).
- **Covers, CD Art and Lyrics**: **Narrow to** (Artist, album or folder) and what the runs act on ("The runs act on
  the whole library: 8 album folders.", or "The runs act on 3 of 8 album folders: those matching "portishead"."),
  then a row each for **Covers**, **CD Art** and **Lyrics**: what its run would take, short ("14 albums without a
  cover", or "Every matched album has its cover"), and **Get · N** - N the album folders it would take, and no button
  when there are none. VoiceOver hears the whole of it: "Get covers · 14", and what it will do as the web app says it
  ("14 album folders matched to a release with no cover in the whole library. Each cover comes from the Cover Art
  Archive…"). A cover is fetched for an album matched to a release with no cover, CD art for one matched to a release
  with no disc picture from deadwax yet, lyrics for one with no lyrics at all. Under the three: "One album at a time,
  and nothing else about an album changes. The screen stays on while a run is under way and this page shows."

**A run** fetches one album at a time, each through the same step as that album's own **Get** in [Edit
album](#edit-album). While it runs, its row has a meter and where it is - "3 of 12 · Post · Björk", the third album
being the one fetched - and **Stop** (VoiceOver: "Stop after this album · 3 of 12"): tap it and it says
**Stopping…**, finishes that album and goes no further. When it ends it
says what it did, as the web app does ("Got 10 covers. 1 has none in the Cover Art Archive. 1 failed - run it again to
try it again."; lyrics are counted in tracks), VoiceOver reads it, and it stays on the page until that run starts
again. Needs a look's count follows each album a run saved something for. After a run that saved something, the page
reads the library again before offering that run again - "Checking the library…" for that moment - so its button
never comes back over the albums it has just done.

**One run at a time on the phone** (the web app runs the three at once): while one goes, the others' buttons are
dimmed, with "One run at a time - this one can start once Covers has finished." under them. The run is the app's, not
the page's: go back to Settings, or to another tab, and it carries on, its result still there when you come back. **The
screen stays on** while a run goes and Library care is in front (the note under the three says so) - and only then. **A run stops after the album it's on** when the app goes to the
background (lock the phone, or switch apps: iOS stops an app soon after), when deadwax goes out of reach, when your
session ends, or when an admin takes Edit albums away (deadwax refuses the next album - counted as failed - and the run
stops there) - and says so after its result: "Got 14 covers. Stopped at 14 of 60. It stopped as the app went to the
background - Get covers carries on." (With Edit albums gone, the runs go from the page, and only VoiceOver says it.)
Start it again and it takes only the albums still without, since it asks again which those are. When your session
ends, nothing is read under the sign-in; sign in again and Library care reads the library again. Signing out stops a
run before its next album, and the next person's Library care starts afresh.

**In Nobody's Library** (with logins on, for someone with Look after the library) is a row under the runs, in **The
Collection** with **Flagged Downloads** - each with its count, and both opening the same page of its own: how many albums nobody has in their library ("3 albums nobody has in their library", or "Every album
in the collection is in somebody's library."), the first 20 of them with their folders, then **Show All 37** (and
**Show Fewer**). Under **Flagged Downloads**, each download nobody was given because every file was already in a
folder that holds another pressing or an untagged copy - who asked for it and why - with **Add for Them** (it goes
into the libraries of those who asked) and **Dismiss**. One at a time: the buttons are dimmed while one is being done,
and while the list is read again after it. VoiceOver reads what was done ("Third · Portishead: given to ethan, sam"); if deadwax
refuses, its own words are said under the list ("That has been dealt with already."). Pull it down to read it again.

**While deadwax can't be reached**, a page that hasn't read the library yet says "Managing needs deadwax. This opens
once it's back."; one that has keeps what it showed under the amber line Edit album shows, and nothing can be started
or pressed until deadwax is back and the library has been read again. Without Look after the library and without Edit
albums - an admin took them away - it says "This page needs a permission an admin hasn't given you - ask one if you
need it." and asks nothing. VoiceOver reads each line once; with Reduce Motion on, nothing slides; every line grows
with the text size.

### Server settings

**Server Settings** (Settings > Manage > Server Settings, for someone with **Settings and the log** - an admin, or
everyone while logins are off) is the web app's Server settings on the phone, with the web app's **Connections** at its
top. It's a page pushed on Settings, and a list, top to bottom:

- **What it's for**: "How deadwax runs, as your compose file or .env sets it. A change saved here takes effect at once,
  with no restart, and is used instead of what the file says until you revert it. Your own choices - what Get does,
  the quality floor, Format and whether cancelling asks first - are in Settings, under Getting albums."
- **Connections**: MusicBrainz, slskd and Navidrome, each "Checking…" until it answers, then **Connected** (Navidrome's
  own name and version, when it gives one) in green or what is wrong in red, in a word - "Can't reach it", "Not set
  up", "Key refused", "Not running", "Not on Soulseek", "Couldn't check" - with the sentence saying why under it (the
  web app's, which you can select and copy). **Check Again** asks all three again; it's dimmed until they've been asked
  once and while deadwax can't be reached. They're asked the first time the page shows - MusicBrainz's is a real
  request to a service that limits how often it's asked, so never more - and again on Check again, after a save that
  changed one of the Connections settings, once deadwax is back after being out of reach, and once you've signed in
  again.
- **The organizing verdict**: "Organizing is active — finished downloads will be moved into the library, tagged and
  filed." in green, or "Organizing will not file anything right now." in amber with what stops it under it ("•
  SLSKD_DOWNLOAD_PATH is not set").
- **Library** (Paths, Organizing, Cover art, Lyrics), **Downloads** (Soulseek searches, When a download fails) and
  **Connections** (Connections, MusicBrainz's saved answers, Logins) - the web app's three tabs - each group a row that
  opens its own page, marked **Needs Attention** (amber: one of its settings is wrong, or Organizing while it's
  blocked) or **Unsaved** (a change of yours not saved yet). Under each section what it holds ("Paths, organizing,
  covers and lyrics").

**A group's page** has the group's note, then a section for each setting, headed by its name (`LIBRARY_PATH`): a menu
for one that takes certain values, a field for the rest, with no capitals or corrections, and the address keyboard for
an address (`NAVIDROME_URL`). A secret - a password or an API key - is a secure field that never shows what's saved:
"•••••••• (set)" in it when there is one, "not set" when not; type a new one to replace it. One deadwax won't let you
change here (`DB_PATH`, say) says **Locked**, and why. Under each: where its value came from ("Set here", "From the
container environment", "From .env"), **Unsaved** or **Needs Attention**, what it does, and what is wrong with it.
Once a setting has been set here, **Revert to the Environment (…)** brings back the compose file's value (shown in the
brackets) on the next save - "Will revert to the environment on save." until then. Change `NAVIDROME_URL` or
`SLSKD_URL` and the password or API key under it says "Type the password again to go with the new address - deadwax
won't send the saved one to an address it wasn't entered for." until you do.

**Saving is one press for every change, on every page.** Changes are kept as you go from group to group, and back to
Settings and other tabs - they stay until saved or discarded, as long as the app runs. While there are any, every
Server settings page has a bar at its foot: "2 unsaved changes", **Discard** and **Save Changes**. Save changes sends
them all at once: **Saving…** on the button, then "Saved." (VoiceOver reads it), each row's Unsaved gone, its new
value in force. If deadwax refuses, nothing at all is saved: "Not saved: SLSKD_SEARCH_TIMEOUT: expected whole seconds,
3 to 60 - 8 is the default" in red, as deadwax said it, every change still there to put right. If the save gets no
answer - the network dropped, or deadwax answered with an error of its own - the bar says "deadwax may have finished
this - looking again" while the settings are read again; what was saved is no longer Unsaved, and only what still
differs is left to save. "Saved." comes only when everything that save sent is what the settings now hold. If reading
them fails, the bar says so ("Couldn't read the settings again just now.") with **Try Again**. **Discard** while it
looks ends the look - nothing is said of how the save came out, and the settings are read again to show what's
there. Save changes is dimmed while a save is going, while one that got no answer is being looked at, and from the
moment deadwax goes out of reach until the settings have been read again after it's back. The fields can be typed in
while a save goes, as in the web app.

Two groups do more than their settings:

- **Lyrics** has **Re-Time Saved Lyrics** under `LYRICS_LEAD_MS`: it moves the timings of synced lyrics already
  saved to the lead in force, one album at a time - "Re-Timing 4 of 60 Albums · Stop After This Album" while it goes
  (tap it to stop after that album), then what it did ("Re-timed 212 tracks, 40 already at this lead."). Change the
  lead and it says "Save the new lead first." until it's saved. As with Library care's runs, **the screen stays on**
  while it runs and the page shows ("The screen stays on while it runs and this page shows."), and it stops after the
  album it's on when the app goes to the background, deadwax goes out of reach, your session ends or Edit albums is
  taken away, saying why ("It stopped as the app went to the background - running it again carries on."): running it
  again is safe, an album already at the lead is left as it is. It needs **Edit albums** too: without it, "Re-timing
  needs Edit albums, which an admin hasn't given you."
- **MusicBrainz's saved answers** says what deadwax keeps of MusicBrainz's answers ("1,234 answers in 3.2 MB saved,
  of 200 MB.", read each time the page shows), and **Clear MusicBrainz's Saved Answers** asks first ("Clear
  MusicBrainz's saved answers?" - **Clear** or **Cancel**), then clears them: "Cleared. The next answers are asked of
  MusicBrainz again." Only speed is lost. It's dimmed with nothing saved, and while a new path is unsaved ("Save the
  new path first.").

**While deadwax can't be reached**, a page that hasn't read the settings yet says "Managing needs deadwax. This opens
once it's back."; one that has keeps what it showed under the amber line Edit album shows - your changes can still be
typed, but not saved - and reads them again once deadwax is back. If the first read fails, "Couldn't read the
settings." with **Try Again**; a later one, "Couldn't read the settings again just now." over what was there. Without
Settings and the log - an admin took it away - it says "This page needs a permission an admin hasn't given you - ask
one if you need it." and asks nothing. When your session ends, nothing is asked under the sign-in; sign in again and
the settings are read again. Signing out drops any unsaved change, and the next person's Server settings starts
afresh. VoiceOver reads each row once - a group with its mark, a Connections row with its state and why; with Reduce
Motion on, nothing slides; every line grows with the text size.

#### Set up Navidrome

When deadwax hasn't been told where Navidrome is, the Library shows "Connect Navidrome", and an admin **Set Up
Navidrome**. It opens Server settings' **Connections** page as a sheet over the Library, Connections' three rows at its
top: fill in `NAVIDROME_URL`, `NAVIDROME_USER` and `NAVIDROME_PASSWORD` and **Save Changes**. The Library asks
Navidrome again as the save lands; once Navidrome answers, the sheet goes and the Library fills. If it doesn't, the
Navidrome row says why. Losing deadwax doesn't close it: the sheet stays up with the amber line, your typing kept, and
Save changes comes back once deadwax does. **Close** puts the sheet away - unsaved changes stay, for the next time it
opens or for Settings > Manage > Server Settings - and it can't be closed, or swiped away, while a save goes.

### Event log

**Event Log** (Settings > Manage > Event Log, for someone with **Settings and the log** - an admin, or everyone while
logins are off) is the web app's event log on the phone: what deadwax has said since it started - the last 500 lines it
keeps - newest first, and each new line as deadwax logs it. It's a page pushed on Settings:

- **In the bar**, where the live feed stands, in a chip: "Connecting…", "Live" in green once deadwax is sending,
  "Reconnecting…" in amber while it's gone, and "Not live" when deadwax refused it. It's never a line of the log
  itself, so a feed that drops and comes back fills nothing with failures. Beside it, **Copy** and **Clear**. At the
  largest text sizes (the slider's two top steps in Settings > Display & Brightness > Text Size, and every
  accessibility size) the chip moves under the bar, over the levels, so Back, Copy and Clear keep their room; it
  stops growing at the slider's top step, as the bars do, and VoiceOver hears the whole line ("Lost the live feed -
  reconnecting…").
- **Under the bar**, the levels: **Everything**, **Warnings** and **Errors**, each with how many lines it shows
  ("Warnings 2") - Warnings shows the errors too, Errors the errors (and CRITICAL) alone. "No warnings or errors in
  this view." when a level has none.
- **The lines**, newest at the top: each its time on the phone's clock (14:03:27), its level - ERROR (and CRITICAL) in
  red and WARNING in amber, their words the same colour; the rest plain - and which part of deadwax said it, over what
  it said, which wraps. "Reading what deadwax kept…" until the first read answers; "Nothing logged yet." when there's
  nothing.

**Copy**: a long press on a line offers **Copy**, which puts it on the clipboard as drawn - its time, level and part,
then its words, all on one line unless the words run over several - to paste into a message or an issue. VoiceOver has
Copy among a line's actions. **Copy** in the bar puts every line the level shows there, newest first ("Copied 6
lines", VoiceOver says). (The web app has no Copy: select the text there.) On the Mac the lines are a table you select
in, with Find in the log in the toolbar (see [the Mac](#the-mac-app)).

**Clear**, in the bar, empties the page on this phone (VoiceOver's hint: "Empties this view only - deadwax keeps its
lines, and new ones still come."), whichever level shows: "Cleared. New lines show here as deadwax logs them." Nothing is
cleared on deadwax - the web app's log still has every line - and what was cleared doesn't come back when you leave and
return: only what deadwax logs after it does. It's dimmed with nothing to clear.

**The feed is live only while the page shows with the app in front.** Go back to Settings, to another tab, or out of
the app, or open Now Playing over it, and it stops: nothing keeps the phone awake or runs in the background for it.
Come back and the lines deadwax kept are read again, then the feed picks up from the last line the page has - what was
logged meanwhile fills in, nothing twice. If the feed drops, the chip says "Reconnecting…" (VoiceOver: "Lost the live
feed - reconnecting…") and it's
asked for again 5 seconds later from the last line held, so nothing logged meanwhile is missed (as long as deadwax
still keeps it: its last 500). While deadwax answers with an error - restarting behind a proxy, say - it's asked again
every 5 seconds until it's back. If nothing answers at all - WireGuard off, the Wi-Fi gone - the app soon finds
deadwax out of reach (the amber line below), stops asking, and picks up once deadwax is back in reach. deadwax sends a
keepalive every 15 seconds while it has nothing to say, so a connection that goes quiet without a word is taken as
lost within 45 seconds. When deadwax has restarted, its new lines come in above the last run's.

**While deadwax can't be reached**, a page that has heard nothing yet says "Managing needs deadwax. This opens once
it's back."; one that has keeps its lines under the amber line Edit album shows, with "Reconnecting…" in the bar's
chip, and picks up once deadwax is back. If the kept lines can't be read, it says so in red -
"Couldn't load the lines deadwax kept - what happens from now still shows.", or why ("Can't connect to deadwax. Check
your connection.") - with **Try Again**, and the feed opens all the same: new lines still come in, and the next read
fills in the rest. If deadwax refuses the feed, the chip says "Not live", why is said in red ("Couldn't open the live
feed." when deadwax gave no words of its own) with Try Again, and it isn't asked for again until you tap it - or until
the page is shown again, the app comes back from the background, deadwax comes back in reach, or Now Playing is put
away. Without Settings and the log - an admin took it away - it says "This page needs a permission an admin
hasn't given you - ask one if you need it." and asks nothing. When your session ends, nothing is asked under the
sign-in; sign in again and the page picks up. Signing out, or someone else signing in, empties it. VoiceOver reads each
line once - its words, then its level, time and part - and says when the feed is lost, when it's refused (with why, in
the same breath: "Not live. Couldn't open the live feed."), and when it's live again after either, and when the kept
lines couldn't be read; when deadwax goes out of reach, the app's own banner line and its "Back online" say it instead.
With Reduce Motion on, new lines don't slide in; at the largest text sizes a line's time, level and part stack over
its words, the part wrapping rather than cut short, and **Try Again** goes under what went wrong, across the page.

### People

**People** (Settings > Manage > People, for a Navidrome admin with logins on) is the web app's People on the phone:
Navidrome's accounts, changed by deadwax in Navidrome as you. It's a page pushed on Settings, and each person a page
pushed on it. Someone who isn't one of Navidrome's admins sees "Only an admin can open People - it comes with being a
Navidrome admin." and nothing is asked. With logins off, or signed in as the emergency `deadwax`, deadwax's own words
say why People can't work here ("People needs logins on - with them off, anyone who can reach deadwax is its admin.")
- with logins off, with a link to the [Sharing deadwax](sharing.md) guide.

**Unlock People.** It opens locked: "People changes Navidrome's accounts as you, *you*. Navidrome needs your password
for that; deadwax uses it once and doesn't keep it." Type your Navidrome password in **Your Navidrome password** (the
phone's password manager knows it) and tap **Unlock** - "Unlocking…" while it asks. On a plain `http://` address the
note under it says the password crosses your network readable, as Change password's does. A wrong one is said in red
as deadwax says it - "That isn't the password you signed in to deadwax with - if you've changed it since, sign out and
in again." - the field emptied, and the cursor put back in it (not with VoiceOver on, where it would cut off what was
just read). It counts against your sign-ins, as a wrong password at the sign-in screen does.

**Unlocked**: "Unlocked on this device until it's left alone for 15 minutes. Lock ends it now." with **Lock** and
**+** (Add a person) in the bar. If Navidrome isn't the version People was checked with, an amber line says so and to
use Navidrome's own Users page if something doesn't work. Then:

- **Everyone in Navidrome**, you first: each person's name, their user name, what they are ("You", "Admin", "deadwax's
  own account", "Can't sign in to deadwax"), their deadwax sign-ins ("Signed in on 2 devices", "Last signed in 3 days
  ago", "Never signed in to deadwax"), how many albums are in their library - and, in amber, "Navidrome gives them no
  library - they'll see nothing. Choose one for them in Navidrome's Users page." for someone Navidrome gives none.
  VoiceOver reads each row once. Tap one for their page.
- **Known Only to deadwax**, when there are any: names deadwax still keeps things for that have no Navidrome account -
  deleted in Navidrome's own Users page, or a removal deadwax couldn't finish - each with what's kept ("deadwax keeps 1
  sign-in, a kept login, 3 pins.") and **Forget…**, which asks first: "Forget what deadwax keeps for *them*? Their
  library list, pins, settings and permissions go - the albums stay in the collection." **Forget** or **Keep It**.

**A person's page**: who they are, as their row has it, then **Permissions** - Get albums, Edit albums, Look after the
library, Everyone's downloads and Settings and the log, each a switch with what it opens under it, and its warning in
amber ("This includes deleting albums from disk, which can't be undone." with Look after the library on, "They can still
play, look through and add what the collection has." with Get albums off). An admin's are all on and can't be changed
("Admins can do everything."), and yours, deadwax's own account's and a reserved name's are locked with deadwax's reason
under them. **Save Permissions** sends all five - on only once one differs from what's saved - and "Saved - *they*
have them from their next tap." Under them, the changes deadwax offers for this person:

- **Reset Password…** opens a sheet: **New password** and **New password again** (the password manager's new-password
  fields), what's wrong as you type (the same rules as Change password's), the plain-http note, and **Reset Password**.
  Done, the sheet goes and their page says "Done. *They're* signed out of deadwax on 2 devices and sign in with the new
  password - their other music apps need it too."
- **Make Admin** (or **No Longer Admin**) asks first, saying what it gives - "In deadwax they'll edit and delete
  albums, … In Navidrome they become an admin too …" - or what they keep. **Make Admin** / **No Longer Admin**, or
  **Keep as It Is**. After it the app asks deadwax who you are again, so your own Manage follows.
- **Remove…** opens a sheet saying what goes - in Navidrome, for good, and in deadwax - what stays, and "There's no
  undo. If they might come back, reset their password instead." in red. Type their user name exactly in **Type their
  user name to remove them** (Return only puts the keyboard away): **Remove *them*** is on only once it matches. Done,
  their page goes and People says "Removed *them* from Navidrome and deadwax."

What deadwax won't do for someone is said under their changes, in its words: you can't reset your own password here
("That's you - change your own password in Settings → Account → Change password."), remove yourself or take your own
admin role away, nor change deadwax's own account or Navidrome's last admin.

**Add a Person** (the **+**) opens a sheet: "Makes a Navidrome account for an ordinary listener. You can make them an
admin afterwards." **User name**, **Display name (optional)**, **Password** and **Password again**, what's wrong as you
type (lowercase letters, digits, dots, underscores and hyphens; at most 32; not `local` or `deadwax`; the password
rules), the plain-http note, and **Make Account**. Made: "Made *them*. Tell them their user name, the password you
chose and deadwax's address (http://…/player/) - their other music apps sign in with the same user name and password."
with deadwax's warning in amber when it gives one, the form emptied, and **Done** to close it. (The web app's Add a
person sits on the page and has a Show passwords box; the phone's is a sheet, and has none.)

**One change at a time.** While one is out its button says so ("Making…", "Resetting…", "Changing…", "Removing…",
"Saving…", "Forgetting…"), the others are dimmed, and the page can't be left by Back or a swipe, nor by tapping Settings
again; a sheet can't be closed. A refusal is said in red, in deadwax's words, with what to do under it when deadwax
names it - "That's a lot of changes in a minute - wait … seconds and try again." after ten. If deadwax's answer never
comes, "deadwax may have finished this - looking again": People is read again to see, and nothing is sent again by
itself. After every change People is read again, and VoiceOver says what came of it once.

**Locked again.** deadwax forgets an unlock 15 minutes after it was last used, and when you Lock, sign out or your
session ends. The phone notices on its own: a little after 15 minutes left alone (time in the background counts),
the page reads People again - or as soon as you come back to it - and Unlock People comes back. If that read fails
(deadwax restarting, say), it's said in red under the list, and nothing more is asked by itself until you pull down,
come back to the app or People, or deadwax answers a change. A change refused because People locked meanwhile brings
Unlock People back at once; a sheet still up says "People locked again - close this and unlock it with your Navidrome
password. The passwords typed here are gone." What you typed in Add a person's names is kept for when it opens again;
a person's unsaved switches are kept too.

**Your password and theirs never stay on the phone**: none is saved, logged or put in an address. Each field is
emptied once it's sent or done with, when you leave People, when a sheet closes, when Now Playing comes up over it,
and when the sign-in screen comes over the app (a sheet goes with it - once a change it sent has answered, if one was
out). Going to the background leaves them, so a password pasted from another app is still there. While deadwax can't
be reached, a page that has read nothing yet says "Managing needs deadwax. This opens once it's back."; one that has
keeps what it showed under the amber line, with every change dimmed until deadwax is back and People has been read
again. Pull down to read it again at any time. With Reduce Motion on, nothing slides; at the largest text sizes
everything wraps.

### Change password

**Change Password** (Settings > Account > Change password, with logins on - for anyone who signed in with their own
Navidrome account; not the emergency `deadwax` sign-in, which has no Navidrome password) changes your Navidrome
password from the phone, as the web app's Settings > Account does. It's a page pushed on Account:

- **At the top**: "Your Navidrome password, *you* - the one you sign in to deadwax, Navidrome and Amperfy with. deadwax
  changes it in Navidrome as you, and doesn't keep it."
- **Current password**, **New password** and **New password again** - each hides what you type, and the phone's
  password manager knows the first for your current password and the other two for a new one. No capitals or
  corrections are made as you type. (The web app's third field is called Again, and it has a Show box; the phone has
  neither.)
- **Under them, what's wrong as you type**, once both new fields have something in them - the web app's rules, in its
  words: "A password is at least 8 characters.", "A password is at most 128 characters.", "A password can't have
  control characters in it.", "A password can't be the user name.", "The two passwords aren't the same.", and "That's
  the password you have now - type a new one."
- **Under the fields**: on a plain `http://` address, "This page isn't over HTTPS: a password typed here crosses your
  network readable, as everyone's sign-in does. That's fine on your own network or over a VPN; anywhere else, put HTTPS
  in front of deadwax first." Then, always: "Amperfy and any other app you use with Navidrome need the new password
  too." - before you change it, not only after.
- **Change** (the web app's Save) - only once every rule is met and deadwax is in reach. While it asks it says
  "Changing…", and the page can't be left by Back or a swipe, nor by tapping Settings again: what came of it is said
  here.

**Changed**: "Password changed. You're still signed in here." - or, when your other phones, browsers and devices were
signed in, "Password changed. Signed out of your other device - it signs in again with the new one. You're still signed
in here." (or "your other 2 devices - they sign"), in green, with any warning deadwax gave in amber under it. Every field
is emptied. deadwax signs every other sign-in of yours out and gives this phone a new one at the same moment: the app
keeps it (in the Keychain, as at sign-in) and goes on with it at once, so the music plays on and nothing asks you to
sign in. Amperfy and other apps signed in to Navidrome with the old password need the new one.

**Refused**: deadwax's own words, in red, as the web app says them - the fields kept so you can correct them - with
what to change, when deadwax names it, under it. "That isn't your current password - …": the current one is emptied,
and the cursor put back in it. Navidrome set not to let people change their own details, Navidrome not answering, or
"That's a lot of tries in a minute - wait … seconds and try again." (five tries a minute) are said the same way. A
mistyped current password counts against your sign-ins too, as a wrong one at the sign-in screen does.

**No answer**: if deadwax's answer never comes - WireGuard drops, the Wi-Fi goes, it takes over four minutes - the
page can't tell whether the change went through. It says "deadwax may have changed your password - its answer never
came. If deadwax asks you to sign in again, it did: sign in with the new password. If it doesn't, try again." and asks
deadwax at once who you are: had it gone through, this phone's old sign-in is over, and the sign-in screen comes up
with why. Nothing is ever sent again by itself. The fields are kept. If deadwax said this phone's sign-in was over
while the change was out and no new one came back, the sign-in screen says "This phone's sign-in ended while your
password was being changed - sign in again, with the new password if the change went through." (and nothing more is
said on the page under it).

**Your password never stays on the phone**: it isn't saved, logged or put in an address; only deadwax's new sign-in is
kept. The fields are emptied once it's changed, when you leave the page (going back, another tab), when Now Playing
comes up over it, and when the sign-in screen comes over the app (Change is dimmed under it). While deadwax can't be
reached, the amber line Edit album shows is at the top and Change is dimmed. VoiceOver reads each field once, and says
what came of a change once; at the largest text sizes the words wrap.

**Downloads going at that moment** were asked for under the old sign-in. One deadwax was already sending finishes as
it was; one it hadn't started answering is refused, as the old sign-in is over. The app sees that it went out under the
old one, not the one it has now, and asks for that song again under the new one - the other downloads aren't held up,
and nothing asks you to sign in (check 377). One refused in the moment before the change's own answer reaches the
phone waits for that answer - only that song; the rest carry on - and is asked for again under the new sign-in once
it comes. Had the change not gone through, it is taken as the sign-in being over, as any download's refusal is.
Saving where you are in the queue, and the event log's live feed, carry on under the new sign-in the same way.

### Debug

Debug, under Settings > This Phone for an admin, is where Phase 0's test screen lives now:

- **deadwax**: **Check** (it runs as Debug opens) says deadwax's version and whether logins are on.
- **Test Sounds**, once Check is OK: the test album's songs. Tap one to play the album from it.
  Each song's row has a download button, **Download All 10** downloads the lot, and **Remove the
  Downloads** deletes them - through the app's own downloads, so they go on in the background, wait for
  Wi-Fi unless you've said otherwise, and are checked once here. A song on the phone plays from there,
  as every downloaded song does; **Stream even when downloaded** (under Downloads, below) streams it
  instead, to hear the two side by side.
  At the end, **The record's engine beside the song** and its **Start** and **Stop** buttons. It is
  the turntable's own sound engine, the one [the turntable](#the-turntable) plays its record through.
  Here it plays a run of its own over
  whatever is playing: a chord, taken from 1 second, scratched back and forth twice and let go, over
  and over. Under the button:
  - **The record's engine**: its rate, how many blocks it has rendered, and how many times it has started.
  - **Clock**: how far the record's clock runs behind the audio's time stamps, and the largest lead
    over the last 1.5 seconds.
  - **Messages dropped**: shown only if any were.

  It stops when you leave Debug. These rows are for [the checks](#the-turntables-first-checks).
- **Hi-Res**: **Find a 24/192 FLAC** looks through the library (up to 10,000 songs) for a 24-bit
  192 kHz FLAC, or the highest rate there is, to play. This needs a Navidrome that says each song's
  sample rate (OpenSubsonic's `samplingRate`).
- **Playing**: the song, how far in, previous, play/pause and next, and a line like
  `24-bit 192 kHz FLAC file → 48 kHz output (AirPods Pro)`. The app decodes each file at its own
  rate, with nothing changed. When the output runs at another rate, the app's audio engine converts
  the song to it, as any app must: an iPhone's own outputs and AirPods run at 48 kHz or lower. Under
  it, "An edit held for the next song" when one is (see [the checks](#what-only-a-phone-can-tell)), and
  the last song that failed, in its own words.
- **Turntable**: what [the turntable](#the-turntable) is doing, mostly in the web app's own rows.
  Until the turntable has shown, and again once you've switched Now Playing back to the cover, one
  row: "Off: the turntable isn't showing". While it shows - and after you close Now Playing on it, so
  you can read them here - what it last did.
  - **Turntable sound**: "Ready: 1:10-1:50, FLAC, decoded at 48 kHz" - the stretch of the song the
    record can play - or "Off:" and why: no stretch yet, one loading, a song that isn't FLAC, AirPlay,
    the record's engine couldn't start.
  - **Window from**: "This phone's download", "The copy kept on this phone", "deadwax - the song is
    still coming in", or that the phone is offline with the song not all on it.
  - **Voice** (on its own audio thread), **Clock step** (the output's block), **Clock** (as in Test
    sounds, above), and **Data used** - what came from deadwax since the turntable showed.
  - **Turntable timing**: how long after the last let-go of a playing record the song was back.
    **Handover**: how early the song was resumed before the record's sound would end, for the start
    the app expected the audio engine to take, and how long it really took. **Position read in**: the longest the app waited on
    the audio engine for the song's place during the last handover. **Window made in**: how long the
    last stretch took to make on the phone.
  - **Limiter** (peaks held under full scale since the turntable showed), **Frames under a hand** (how
    many were drawn while a hand was on the record, and how many late), **Touches under a hand** (how
    many touch samples a second the screen gave), **Delay behind the hand** (the 0.12 s by design,
    then what iOS says the output adds), and, only when there are some, **Messages dropped**, **Not
    restarted**, **Interruptions** and **Slow starts** (presses whose sound began late because the
    record's engine was slow to start).
  - **Recording**: **Record 20 s** records the record's sound for a bug report - what it played, every
    touch and what the record's engine made of it - as the web app's Debug does, in the same kind of
    file. It begins with the record's next sound ("Waiting for the record's next sound"), so tap it,
    go to Now Playing's turntable and turn the record as you would; 20 seconds later the row says
    "20 s recorded: save the file and send it", and **Save the recording (… MB)** opens the share
    sheet (AirDrop it to the Mac, or Save to Files). A file is 15-30 MB: it carries the sound as it
    was made and the part of the song the record played, so the Mac can play it again exactly. The
    20 seconds count from the first sound, rests included: a recording whose 20 seconds end while the
    record is still finishes then. **Record 20 s Again**, under the save button, starts another (the
    saved file is deleted; the app keeps only the newest). Until the turntable has shown, the row
    says "Shows the turntable first: the recording is of its sound".
    On the Mac, `swift run --package-path ios/DeadwaxKit replay-deck-recording <file>` plays it again
    through the app's own code and says whether it made the same sound (it should, to the bit). The
    same command takes a recording from the web app's Debug, with `--song <the song's file>`.
  - **Speed**, last, whether or not the turntable has shown: "Normal (1.00x) - the song as it is,
    nothing changed", or "1.25x, the pitch moving with it". After a few seconds of playing, a note
    under it says how fast the song is really moving: "The song moved at 1.25x over the last few
    seconds of playing" (the last 8 seconds, once there are 2). A new speed starts that count again.
- **EQ**: what the [EQ](#eq) is doing. **Output** is the route as iOS gives it - each output's kind,
  name and ID, raw ("Bluetooth (A2DP) · James's AirPods Pro · 60:F8:…"), one line each - and **Key**
  the name the EQ keeps that output's setting under. Then the EQ's audio unit, which sits between the
  app's mixer and the output whether the EQ is on or not. **Unit** says what it is doing: "In the graph: passing every sample through" (off: every
  sample goes out exactly as it came in), "filtering", "crossfading" (a change is fading in, over 20
  ms), "the output is stopped" (paused), "waiting for its first block of sound" (only for a moment as
  the output starts), or "Not made" with the reason, when the phone couldn't make it - or the output
  has more than 8 channels - and the music plays on without it. **Render block** says whether iOS
  asked the unit for the part that does its work: "iOS asked for it 3 times" or so (twice as it's
  made, once each time the output starts); "iOS hasn't asked for it" means no sound can go through
  the EQ, and is worth telling me. **Curve** is what the output's EQ is made of - for Bass Boost "4
  tone bands", the curve's top (+6.0 dB) and where, and "preamp -6.1 dB (automatic)" - or "Off"; **At this rate** is the output's
  rate and how many filter sections each channel runs; **Changes** counts the crossfades, the changes
  that waited for the one before, and any made for another rate; **Started with** is what was put in
  as the output last started ("James's AirPods Pro's curve, put in 0.1 ms before the output
  started"), and **Start took** how long putting it in took - "0.016 ms, its curve made ahead" when
  it was ready, as it should be, or "its curve made then, for 44.1 kHz" at a rate the output hadn't
  started at before; **Over full scale** counts the samples the EQ pushed past the loudest a file can
  hold; **Render** is how long the EQ takes per block of sound, against how long the block lasts;
  **Kept** is what eq.json holds ("eq.json: 3 outputs, 1 preset of yours, 1.2 KB"), or the name an
  unreadable one was set aside under.
  **Muffle what plays** is a test, for the checks below: it puts a steep treble cut (a -24 dB high
  shelf at 2 kHz) through the real unit, so whatever plays sounds muffled at once, and plain again
  when you turn it off, the output's own EQ again. It turns itself off when you leave Debug (locking
  the phone doesn't), and it's off each time the app opens.
- **Engine Log**: the app's audio engine says what it does, line by line - each song's lane starting,
  joins, a buffer played, a stream that ran dry, an edit held for the next song, a failure - and Debug
  keeps its last 500 lines, the newest last. While a song plays it writes about two lines a second, so
  that's about four minutes of playing. **Copy** puts the whole log on the clipboard and **Share** sends
  it on (Mail, Messages, Files...). Once it holds 500 lines the oldest go as new ones come, so the lines
  move up while you read; Copy keeps them still. Each line starts with a time in seconds on the phone's
  clock: the gaps between lines are what count. The engine writes nothing that could sign anyone in, and
  before keeping a line the log takes out the usual forms of one anyway: a password, token or session
  given as a value (with = or :), a cookie or sign-in header, and a password in an address. The
  same lines go to the Mac's **Console** app as they happen, for longer than Debug keeps them: with the
  iPhone connected, choose it in Console's sidebar, turn on **Action > Include Info Messages**, press
  Start, and search for `subsystem:net.lizardlounge.deadwax`.
- **Downloads**: **Stream even when downloaded** (off again the next time the app opens); how many
  songs are in each state (wanted, fetching, done, failed) and their bytes; the background downloads
  iOS holds (running, waiting, and how many can carry on from where they stopped); whether deadwax can
  be reached, the phone's network (Wi-Fi, cellular, expensive, constrained) and the last check of
  deadwax; plays waiting to be sent, and songs started that deadwax hasn't taken into your play history
  yet (**Starts waiting to be sent**); how long the sound checks took; and the last 50 download events
  (a backlog of starts sent, or one deadwax refused or couldn't take, is one of them).
- **Your Library**: what [Download your library](#your-library-on-this-phone) follows - it's turned
  on and off in Settings > Downloads (this section had its own switch while that was being built). On, it
  asks deadwax for your library - the albums you've added, or with logins off every album deadwax
  holds - and reads each album's songs, four at a time, in the order they come onto the phone: the
  album you added or played most recently first (a play counts for 30 days).
  - **Following**: your library, or the collection.
  - **Albums**, and **Songs read**: of the albums listed, how many have had their songs read
    ("reading 4" while it reads).
  - **Missing**: albums the last list didn't have. One goes only when a second check, ten minutes or
    more after the first that missed it, agrees - "1 (the first 3 min ago)". An album you remove with
    **Remove from My Library** goes at once.
  - **Held back**: "No", or why the last list's missing albums weren't believed: deadwax listed none,
    more than half went at once, or the list stopped at 10,000 albums. Nothing goes then. "believing
    (Remove)" after you answered Remove to Settings > Downloads' question, "kept them" after Keep Them.
  - **Removed, to let go**: albums a check removed whose downloads haven't gone yet (usually 0).
  - **Leaving their albums**: songs a read found had left their album, waiting for the second read
    ten minutes on ("None", or "3 songs on 2 albums").
  - **Last check**: "200 · 3,010 albums" (a new list), "unchanged (304)" (the same list as last
    time - one small request), or "failed:" and why; how long it took; when.
  - **First read**: how long reading every album's songs took the first time, and the time per album.
  - Then what fits: "412 of 3,010 fit in 20 GB" at your storage limit, after everything you've
    downloaded yourself, and under it what those take and why the rest wait (over the limit, no room
    on the phone, not read yet, removed by you). When the phone is under its 2 GB, in amber, by how much:
    "500 MB under the reserve · confirming" for the first few minutes, then "· giving way".
  - **Check Now** checks at once. It also checks by itself: as it's turned on, as the app opens, when
    you come back to the app (if the last check was a minute or more ago), every 15 minutes while the
    app is open or playing, when deadwax answers again after it couldn't be reached, and straight after
    Add to or Remove from my library - and when iOS runs the app in the background for it. Each check
    is a line starting "library" in the Downloads events above.
  - **Power**: the phone's power as Only while charging reads it - "Charging", "Full, on the charger",
    "Not charging" or "Not known" (on the Mac "Plugged in" or "On battery") - and "only while charging" when
    that's on. **Albums out**: how many
    of your library's albums have downloads handed to iOS now (with Only while charging on, never more
    than one).
  - **In the background**: the last five times iOS ran the app in the background for your library,
    newest first - "Refresh · checked, 3 read, 1 album downloading, charging · 4.20 s · 2 h ago" (the
    refresh, or **Charger** for the run iOS starts when the phone is plugged in), or "ended by iOS" (on the Mac
    "ended by macOS", and "plugged in" or "on battery" where the phone says charging),
    "couldn't ask deadwax", "nothing to ask: Download your library is off". "No background runs yet"
    until iOS has run one: iOS decides when, and may not at all. A run before the phone's first unlock
    after a restart does nothing and isn't listed (the Downloads events say so).
- **Library**: how many albums each list had, whether it came new or the kept one still stood, and
  how long it took to come. On the iPhone, its **Row** line says where the Library's top row was put, in points -
  "window 62 · container 0 · down 62": how much of the screen's top the status bar and the Dynamic Island take, where
  the Library's page starts on the screen, and how far the row came down to clear them (the first less the second, or
  0) - or "Not read yet" before the Library has drawn. It changes only when one of those does, never while something
  is open over the Library (check 652). (The old **Top** line, the top as it was last measured, went on 27 Nov.)
- At the bottom, how long this install runs. In its last two days, it also says to run install.sh
  before then.

## EQ

The EQ shapes the sound on this phone, **for each output on its own**: your AirPods, wired
headphones, the iPhone's speaker, the car, an AirPlay speaker each keep their own EQ, and the phone
switches to the right one by itself whenever the output changes - AirPods connecting mid-song have
their own EQ from the first sound in them. An output the phone hasn't met before starts **Off**.

Open it from **Settings > Playback > EQ**, or from **EQ** at the right of Now Playing's bottom row, which opens
it in Now Playing's sheet, on its EQ page (**‹ Now Playing** puts the sheet away, as **Done** does on a page opened from it; the strip at its top
moves to the Queue or Info). Either way it opens on the output playing now. On the Mac it's the side panel's EQ tab
(**View > EQ** ⌥⌘E), and Settings > Playback's **EQ** row opens that tab.

**The EQ page**, top to bottom:

- **The output**: its name and "Connected now" (or "Not connected"), and the **EQ** switch. Over
  AirPlay, a note says a change is heard about 2 seconds later. On the phone the output is a button across the
  page - "Output" and its name, "· Not connected" after it for one that isn't - which opens AirPlay's list, as Now
  Playing's does - VoiceOver reads it as the output's name and whether it's connected; and the switch is **EQ on**,
  at the top of Now Playing's sheet beside the **•••** (at the largest text size the switch alone, without its
  words; from Settings, under the output's button). The page's parts are groups, as drawn: Correction, Tone,
  Preamp, Other outputs and Advanced.
- **The curve**: what you hear on that output, low notes on the left and high on the right, louder
  above the middle line and quieter below. It goes grey and flat while the EQ is off. The line under
  it says what is happening: "Off: nothing changes the sound.", "Flat: nothing changes the sound
  yet.", the preamp - "Preamp -6.1 dB, so loud songs don't clip." (below) - or, for a curve that
  only cuts (Bass Reduce, Treble Reduce), "Cuts only: nothing gets louder."
- **Correction**: **Correction**, "None" or the correction's name at the right and where it's from
  under it ("AutoEq, measured by crinacle"), which opens the correction picker - and, for Bluetooth
  and USB headphones with no correction yet, AutoEq's suggestion for them (see
  [AutoEq](#autoeq-a-correction-for-your-headphones) below). With both a correction and a tone, the
  curve is the two together, with the correction alone as a thin dashed line.
- **Tone**: **Preset**, which opens the list of presets (below), then **ten sliders**, one for each
  band from 31 Hz to 16 kHz, each from -12 to +12 dB in half-decibel steps. Touch anywhere in a
  slider's column and drag up or down: the knob goes with your finger from wherever it was (it never
  jumps to your finger), and the sound follows as you drag. There's a small tick under your thumb as
  it reaches 0. Double-tap a column to put it back to 0. Moving a slider makes the tone **Custom**,
  and then **Save as Preset…** keeps it under a name of yours.
- **Other Outputs**: every other output the phone has met, the most recent first, with the iPhone
  speaker always there, and each one's setting ("Off", "Bass Boost"). Tap one to open its own EQ
  page, which stays on that output. Touch and hold one for **Rename** and **Forget** (not the speaker); they're
  also the output's own page's (its **•••** > **Rename…**, and **Forget This Output**), and VoiceOver's actions on
  the row.
  Other outputs shows only on the page of the output that's playing. (On the Mac they're the **Output** pop-up -
  see below.)
- On the page of an output that isn't connected: "Not connected: this is what it plays when it is."
  above its curve, and **Forget This Output** at the bottom. Forgetting asks first ("Forget James's
  AirPods Pro? Its EQ is deleted. It starts Off next time it connects."), as Forget does in Other
  outputs.

The **•••** at the top has **Rename…**: give an output a name of your own; leave it empty to go back
to the name iOS gives it. The name goes in a box of its own, with **Cancel** and **Save** above it; a name
that can't be used says why under the box.

**On the Mac** the EQ tab is drawn the Mac's way, with no bar. Its first row is **Output** and the output's name -
on the page of the output that's playing, a pop-up of the other outputs the Mac has met, each with its setting, that
opens that output's own page (**‹ EQ** at its top goes back) - then **EQ on**, a checkbox, and the **•••**. Under
them: the curve in a sunken box, its line under it in M PLUS 1 Code; then the groups, each a box with its name set
into its top edge: **Correction** - the correction's name and where it's from, and **Find Your Headphones…**
(**Choose a Correction…** for an output that isn't headphones), which opens the picker, with AutoEq's suggestion and
its **Not Now** under them - and **Tone** - **Preset**, the tone's button to the presets (as wide as the tone's name,
a long one cut short), **Save as Preset…** while it's Custom, and the sliders, shorter than the phone's: each a sunken
track with a small grey cap. **Advanced** is a checkbox under them; ticked, it becomes the name set into the top edge
of a box holding the filters (untick it there), and **Preamp** follows. **Forget This Output** is at the foot of an
output's own page. There's no Other outputs list: an output's Rename and Forget are on its own page (its **•••** >
**Rename…**, and Forget This Output). Each page the EQ opens - the presets, the picker, a correction's page, a
filter's editor - has **‹** and the page it came from at its top where a bar was (**‹ EQ**, or **‹ Correction** on
a correction's page opened from the picker), and its name under it.

**While the EQ is off, everything still works, and any change turns it on**: choosing a preset or
moving a slider switches it on (VoiceOver says "EQ on"). Turning the switch off brings back the
sound exactly as it was: off, the EQ passes every sample through untouched.

**The page follows the output.** Opened from Settings or Now Playing, it changes to the output that's
playing when that changes (VoiceOver says "EQ for James's AirPods Pro") - but not while your finger
is on a slider, and not while something is open over it; it catches up when you let go or come back
to it. The presets page always stays with the output it was opened for: a preset chosen there goes
to that output even if it was disconnected meanwhile, and the top of the page says so ("James's
AirPods Pro isn't connected: changes are kept for when it is.").

**Presets.** Choosing one moves the sliders there and turns the EQ on; the page stays, so you can
listen through several. **Custom** is at the top while your own slider positions are in use, and
stays for as long as the page is open, so you can try a few presets and go back to where you were.

| preset | what it does |
| --- | --- |
| Flat | Nothing changed. |
| Bass Boost | More low end. |
| Bass Reduce | Less low end. |
| Treble Boost | More sparkle and air. |
| Treble Reduce | Softer highs, for bright recordings or headphones. |
| Vocal | Voices brought forward. |
| Loudness | For listening quietly: the lows and highs lifted, as ears hear less of them at low volume. |
| Small Speakers | For small speakers that can't play deep bass: the upper bass lifted instead. |
| Spoken Word | For podcasts and audiobooks: rumble cut, voices clearer. |

Your own presets are listed under **Your Presets**: swipe one left, or touch and hold it (on the Mac, right-click
it), for **Rename** or **Delete**, which are VoiceOver's actions on it too. A name
can be up to 40 characters, and can't be one already used, a built-in's included, whatever its
capitals or accents ("There's already a preset called "Bass Boost"."). Deleting a preset an output
uses leaves that output's sliders where they were, as Custom. Presets are shared by every output;
each output keeps which one it uses.

**The preamp.** Neighbouring bands overlap, so the curve can go a little past a slider's value:
Bass Boost's +5 dB slider makes about +6 dB of bass. So nothing ever clips, the EQ turns every song
on that output down by the curve's highest boost - "Preamp -6.1 dB" for Bass Boost - and never turns
anything up. That's why everything sounds a little quieter with a boost on: the volume buttons give
it back. A curve that only cuts needs no preamp, and the line under it says so: "Cuts only: nothing
gets louder."

**The sound.** Every change - a slider, a preset, the switch, another output - fades in over 20
milliseconds, so it never clicks. When an output starts, its EQ is in place before its first sound.

**Where it's kept.** On this phone, in the app's own storage (`eq.json`, which the phone's backup
keeps): it belongs to the phone, not to whoever is signed in, so signing out or in as someone else
keeps it, and nothing of it goes to deadwax. If the file ever can't be read, it's set aside (Debug
says under what name) and every output starts Off.

### AutoEq: a correction for your headphones

Every pair of headphones changes the sound on its way to your ears - a bump in the bass, a peak in
the treble. [AutoEq](https://github.com/jaakkopasanen/AutoEq), Jaakko Pasanen's project, works out a
**correction** for each headphone measured by oratory1990, crinacle, Rtings and its other sources: a
set of filters that evens that out, so the headphones sound neutral. The EQ plays one as the
headphones' correction, with your tone on top: Bass Boost on corrected AirPods is Bass Boost on
neutral ones. A correction is a starting point - how in-ears sit in your ears changes what you
hear - so listen, and turn it off and on to compare.

The phone never talks to GitHub: deadwax searches its own copy of AutoEq's list and fetches the
correction you pick (see [AutoEq's corrections](../README.md#autoeqs-corrections-for-the-iphone-apps-eq)
in the README for what the server does). Once you've used one, it's kept on the phone with the
output's EQ, and plays without deadwax.

**The suggestion.** On the EQ page of Bluetooth or USB headphones with no correction, deadwax is asked
once each time the app runs whether AutoEq has the headphones' name - the name iOS gives them, with
an owner's "James's " taken off: "James's AirPods Pro" asks for "AirPods Pro". What it finds shows
under the Correction row:

- **One headphone**: "AutoEq has a correction for Sennheiser HD 650", "Measured by oratory1990".
  Tap it for its page. A headphone AutoEq has measured in more than one condition - "Sennheiser HD 650
  (2020)", "(balanced)" - counts as the one headphone, and the plain one is offered.
- **Several**: "AutoEq has corrections for AirPods Pro", "16 models - pick yours" (as many as AutoEq
  has). Nothing is picked
  for you. Tap it for the picker, with "AirPods Pro" already searched and the models under
  **Suggested for James's AirPods Pro**. A name with another word in it is another model - "Apple
  AirPods Pro 2" isn't the AirPods Pro, "Beats Studio Buds +" aren't the Beats Studio Buds - so it
  is a choice even when it's the only one AutoEq has.
- **Nothing** (a speaker, a car, a name AutoEq doesn't have): no row.

It's only ever a suggestion - nothing changes until you tap **Use**. Tap **Not Now** beside it (or use
VoiceOver's action) and it doesn't come back for those headphones. It isn't shown offline, or
once the headphones have a correction.

**Picking AirPods.** iOS calls the first AirPods Pro and the AirPods Pro 2 both "AirPods Pro", so the
name can't tell which you have, and the app always lets you pick. The first generation is **Apple
AirPods Pro**. For the **Pro 2**, crinacle measured them fourteen ways - at eleven listening levels
with noise cancelling on ("Apple AirPods Pro 2 (51dB + ANC)" to "(91dB + ANC)"), and in noise
cancelling, passive and transparency modes; pick the mode you use, and with noise cancelling the
level nearest how loud you listen. "Apple Airpods Pro 2" (HypetheSonics, Harpo, Filk) and
Rtings' "Apple AirPods Pro2" are the same model, measured by others. The same goes for other
headphones that have had a second generation under one name.

**The correction picker** (Correction on the EQ page), for the output it was opened from:

- **None** (ticked when there's no correction) takes the correction away and goes back. The
  correction there is, ticked, goes back keeping it.
- **Suggested for …**, when there's a suggestion.
- **Find Your Headphones**: type a name or a model - "hd650" and "hd 650" both find the Sennheiser HD
  650. It searches as you stop typing. Each result is one headphone, with who measured it, its form
  ("crinacle · in-ear") and how many more measurements there are ("3 more measurements"). No match
  says "AutoEq has no headphones called "xyz"." - try the model alone.

**A correction's page**: the correction's curve on its own, who measured it and on what ("Measured
by crinacle, on a 711 rig (in-ear)."), its filters and the preamp AutoEq gave it ("10 filters,
preamp -6.0 dB"), then **Use for James's AirPods Pro**. Use makes it that output's correction,
turns the EQ on if it was off, and takes you back to the EQ page. Once used, the button says "Used
for James's AirPods Pro". **Other Measurements** are the same headphones measured by other sources,
each with its own page. At the foot, **AutoEq on GitHub** opens AutoEq's page in Safari (the music
keeps playing).

Like the presets, the picker and a correction's page stay with the output they were opened for: take
the AirPods out while reading and **Use for James's AirPods Pro** still puts it on the AirPods - kept
for when they're back - never on the speaker, and the top of the page says they aren't connected.

**When it can't.** Offline: "Can't connect to deadwax." and "Check your connection." with **Try
Again**; the correction you have plays on. deadwax unable to reach GitHub: "deadwax can't reach
AutoEq just now." (see [AutoEq can't be reached](troubleshooting.md#autoeq-cant-be-reached)). A
correction AutoEq no longer has: "AutoEq doesn't have that measurement any more." A deadwax older
than 2.1.7, which has no AutoEq: "Something went wrong." (an admin sees why, folded under it). If
AutoEq ever changed its files so the app can't read one: "deadwax couldn't read this correction."

**Thanks.** The corrections are AutoEq's (MIT licence, Copyright (c) 2018-2022 Jaakko Pasanen), made
from measurements by oratory1990, crinacle, Rtings, Super Review, Innerfidelity, HypetheSonics and
AutoEq's other sources - the measurements are theirs.

**VoiceOver and text sizes.** The curve is one item that says its shape ("Up to 6 decibels louder in
the bass. Preamp minus 6.1 decibels.") - and the rotor's **Audio Graphs** has **Play Audio Graph**,
which plays it as a rising and falling tone. Each slider is one adjustable item ("125 hertz, plus 3.5 decibels"): swipe up or down
to move it a decibel, and its actions include **Reset to 0**. At the largest text sizes the ten
sliders become ten rows, each with a - and + button. With Reduce Motion, the curve and the sliders
jump to a new setting rather than gliding.

**Headphone Accommodations.** iOS's own Headphone Accommodations (the iPhone's Settings > Accessibility > Audio &
Visual), on AirPods and some Beats, shapes the sound after deadwax's EQ, on every app. With a
correction on, turn it off - otherwise the two stack, and the headphones no longer sound neutral.
Spatialize Stereo works after the EQ too: whether a correction still sounds right with it on is for
your ears.

### Advanced: your own filters, the preamp, and Equalizer APO files

**Advanced**, a switch at the bottom of the EQ page, opens up what the EQ is made of: a correction's
filters to see and change, filters of your own, the preamp set by hand, and correction files to
import and export in [Equalizer APO](https://sourceforge.net/projects/equalizerapo/)'s format - the
one AutoEq's ParametricEQ.txt files are in. It's one switch for the whole phone, and turning it on or
off changes nothing you hear, only what the EQ page shows.

**The curve** grows taller, with a **handle** - a small circle - for each correction filter that's
on. Touch one (or near it) to select it: it turns white, and its numbers show above the curve
("Peak · 8903 Hz · +6.0 dB · Q 1.66"). Drag it sideways for its frequency (to the hertz under 1 kHz,
ten hertz above), up and down for its gain (a tenth of a decibel), and pinch for how wide it is. The
sound follows as you go. A touch on the curve away from the handles scrolls the page as usual.

**Correction** lists the filters under the Correction row, low notes first, as the handles run left
to right. Each says its type - "Peak", "Low Shelf", "High Shelf", "Low Pass", "High Pass", "Band
Pass", "Notch", "All Pass" - and under it its numbers: "105 Hz · +2.6 dB · Q 0.70" ("BW 1.0 oct" for a
width in octaves, "12 dB/oct" for a shelf's slope, "Left" or "Right" after it for one ear's filter).
Each has its own switch. A filter above the highest note an output plays says "Above what this
output plays, so it's left out." Tap a filter to edit it; touch and hold it for **Delete** (on the Mac,
right-click it; or **Delete Filter** in its editor, or VoiceOver's action). On the phone each filter's switch is the
purple one; on the Mac each filter is one row of a box - its checkbox, its type and its numbers in M PLUS 1 Code,
**Left** or **Right** before the width there, so a line too long for the panel loses the width and never the ear -
and "Above what this output plays…" under a row left out. Leaving the editor with a number still being typed -
**Back**, the strip, or the sheet put away - keeps it, as leaving the field does, if it's in range. Under the filters:

- **Add Filter**: a peak at 1000 Hz, 0 dB, Q 1, opened for you to edit. You can add up to 64 filters
  for each ear; past that it says "64 filters is the most you can add". (A file can bring up to 74 -
  see Exporting, below - and every one of them can be changed, switched, deleted and moved between
  the ears; no change takes an ear past 64, or past as many as it had.) Adding a filter with no
  correction yet starts "Your Own Filters"; deleting the last of them leaves the output with no
  correction.
- **Import from Files…**, **Paste** and **Export…** (below).

Changing an AutoEq correction makes it yours to change: it reads "AutoEq, measured by crinacle -
changed", and **Back to AutoEq's** - touch and hold the Correction row (on the Mac, right-click it), or in the
**•••** at the top -
puts AutoEq's back as it came. A correction from a file says so the same way once you change it -
"From HD650 ParametricEQ.txt - changed", "From the clipboard - changed" - and an export of it says so
in its comment; to have the file's back, import it again.

**A filter's editor** ("Filter 3", its place in the list): its own curve with its handle, then

- **Type**: changing it keeps the frequency, and the gain and width where the new type has them.
- **Frequency**, in hertz, with a slider from 20 Hz to 20 kHz under it. A shelf filter that a file
  gives by its corner says so: "Its corner frequency, as Equalizer APO reads this shelf - it is
  centred at 131 Hz."
- **Gain** (peaks and shelves), in dB, with - and + of a tenth of a decibel.
- **Q** - or **Width** in octaves, or **Slope** in dB an octave, as the filter was written - with - and +;
  a width or a slope has **Use Q Instead**, which turns it into the Q that plays the same. A filter
  with no width shows its type's own ("0.71") greyed in the field. A shelf written `LS` or `HS` with
  no width keeps its place when you give it one, and is exported as `LSC` or `HSC` - by its centre,
  as it plays - since Equalizer APO reads an `LS` with a Q by its corner.
- **Ear** (only when the correction has filters for one ear): Both, Left or Right.
- **On**, and **Delete Filter**.

Type a number and tap Done on the keyboard (or move to another field) to use it; a decimal comma or
point both work. A number out of range stays in the field in red, with what's allowed under it -
"Between 1 and 22000 Hz.", "Between -30 and 30 dB.", "Between 0.01 and 100." (a Q), "Between 0.01
and 10." (a width), "Above 0 dB an octave." (a slope), "Too steep for this gain - at most 19.6 dB
an octave.", or "Too gentle to make a filter." (a slope so near 0 it makes none) - and nothing changes
until it's in range. The editor stays with the output it was
opened for, as the presets page does.

**Preamp**, after Tone: **Automatic**, on by default, is deadwax's own (above) and shows what it is
("-6.4 dB"). Turn it off to set it yourself, in tenths of a decibel from -30 to +12 dB, for every
song on that output; it starts where Automatic was, so turning it off changes nothing you hear. If
yours takes away less than the curve's highest boost, it says "Loud songs may clip: the curve boosts
2.1 dB more than this preamp takes away." - here and under the curve.

**Importing a file.** Three ways in:

- **Import from Files…** on the EQ page, for a `.txt` file in Files or iCloud Drive.
- **Paste**, iOS's own button, for an Equalizer APO setting copied as text - iOS doesn't ask first.
- **From another app**: share a `.txt` file to deadwax - AirDrop it from your Mac, or save it from
  Safari, Mail or Files and choose **deadwax** among the apps. The app opens with the file's preview
  over whatever was showing - over Now Playing, in its sheet on the EQ page: the sheet moves there from the Queue or
  Info, and with a cover full screen that closes first. deadwax gets a copy, and deletes it once read.

Each shows a **preview** first: where it's from ("From "HD650 ParametricEQ.txt"" or "From the
clipboard"), **For** - which output it goes on, the one playing first (from an output's own page,
that output), and any other the phone has met - the curve of what was read, what it is ("10
filters, preamp -6.4 dB"), the preamp it will play at, what it replaces ("It replaces the correction
for James's AirPods Pro (Apple AirPods Pro, from AutoEq).") and anything **Skipped**. **Import** makes
it that output's correction and turns the EQ on; **Cancel** changes nothing. A pasted correction
reads "Pasted", "From the clipboard" under it.

**What it reads** is what Equalizer APO itself plays, read the way Equalizer APO reads it, so a file
sounds the same here as there:

- `Preamp: -6.4 dB`; `Filter 1: ON PK Fc 105 Hz Gain 2.6 dB Q 0.70` and the other filter types
  (`LSC`, `HSC`, `LS`, `HS`, `LP`, `LPQ`, `HP`, `HPQ`, `BP`, `NO`, `AP`, `PEQ`, `Modal`), with `Q`,
  `BW Oct` or a shelf's slope (`LSC 12 dB`); `OFF` filters, kept switched off; `Channel: L`, `R` or
  `all`, for filters for one ear; one `Device:` line at the top, skipped.
- `GraphicEQ:` (AutoEq's GraphicEQ.txt, Wavelet's): turned into up to 61 filters close to its curve,
  and the preview says how close - "Converted from a GraphicEQ curve: 54 filters, within 0.1 dB of it
  on average and 0.5 dB at most up to 16 kHz; above that, up to 3.8 dB." It's then filters like any
  other, its row "From Wavelet.txt, converted".
- Words and units as Equalizer APO wants them, capitals included: `Preamp`, not `preamp`; `Fc 100 Hz`,
  with the `Hz`; `Gain 6 dB`, with the `dB`. A line Equalizer APO wouldn't play is skipped, as it
  would be there, and the preview says which and why ("Line 9 isn't something Equalizer APO plays
  either (Volume: 5)."). A comma for a decimal point is fine. Lines starting `#` are comments.
- Up to 256 KB, in UTF-8 or Windows' own text; a UTF-16 file (Notepad's "Unicode") is read too, with
  a note that Equalizer APO doesn't read it.

**Refused**, the whole file - "Can't import this file" and why, with only **Done** - when it would
play differently here than in Equalizer APO: another file included (`Include:`); what deadwax can't
play (`Convolution:`, `Delay:`, `Copy:`, `Eval:`, `If:`, `Stage:`, `VSTPlugin:`,
`LoudnessCorrection:`, `IIR` filters); settings for several devices; lines ending the old Mac way;
a number out of range (a frequency over 22000 Hz, a gain or preamp over 30 dB, a number too large to
read at all); a shelf too steep for its gain, or with a slope so near 0 it makes no filter; more than 74 filters for one ear; or nothing in it to play. For whoever runs deadwax,
the line it stopped at shows under the reason.

**Exporting.** **Export…** has **The Whole Curve** - the correction and the tone together, with the
preamp as it plays, so Equalizer APO on a PC (or any app that reads its files) plays what you hear -
and **The Correction Alone**, its filters and its own preamp. Each is a file named after the output
("James's AirPods Pro EQ.txt") for the share sheet: Files, AirDrop, Mail. **Importing a whole curve
back** onto an output with a tone plays the tone twice - the file holds it already - so set that
output's tone to **Flat** first, or export the correction alone. **deadwax reads back what it
exports**: a file can hold up to 74 filters for one ear - the 64 you can add, and the tone's ten
sliders, which The Whole Curve writes as ten more filters - so a whole curve made from your own
filters, AutoEq's or a file within 64 (a converted GraphicEQ is at most 61) reads back whatever the
tone. The one export that doesn't: a whole curve that was itself imported back, exported again with a
tone on top (up to 84 for an ear) - set its tone to Flat first, as above, and it reads back.

## The lock screen and interruptions

The lock screen and Control Center show the song, its artist, album, cover and how far in it is. The
next song's cover is fetched while a song plays, so the lock screen's cover changes with the song.
Play, pause, next and previous work there, as does dragging the position, and the AirPods' presses
work too. At [a speed](#the-speed) other than 1x its clock runs at that speed. A phone call or Siri pauses the music, and it carries on when they're done. Taking an
AirPod out pauses it.

## Plays

A song is counted as played in Navidrome once you've heard half of it, or 4 minutes, whichever comes
first - of the song's own time, at any [speed](#the-speed): at 2x that comes in half the time. Songs of
30 seconds or less don't count. That's the rule the web app uses, and Last.fm's.
Navidrome passes plays on to Last.fm or ListenBrainz if it's linked to them, and is told what's
playing now. A play that can't be sent - deadwax out of reach - is kept on the phone with its time and
sent once deadwax answers again (see [The first time you open it](#the-first-time-you-open-it)).

## What you've played

Every song that starts playing on the phone goes into your play history on deadwax - the one the Queue
scrolls back through, here and in the web app (see [the Queue](#queue)). It goes in at the song's first
sound, the moment Navidrome is told "now playing", skips included:

- **Not a new song**: pausing and playing again, seeking (the arm or the record on the turntable too),
  a wait for the network, a song tried again from where it stopped, or a change of
  [speed](#the-speed). The next song, Previous, Repeat One playing a song again and a tap in the Queue
  are each a new one - though a song started again straight after itself shows as one row.
- **Picked up where you left off**: a queue put back paused in the middle of a song carries on that
  song's play - it was already in the list when it began, on whichever device began it - so it isn't
  added again. Put back at a song's start, it's a new one.
- **Offline**: a song started with deadwax out of reach shows in the Queue at once, and is kept on the
  phone (in your own downloads' store, so closing the app doesn't lose it) until deadwax answers - then
  sent, oldest first, before the [plays](#plays) waiting with it, up to 500 at a time. A week away is
  sent in one go of several batches. If deadwax answers but can't take them just then, the phone tries
  again 30 seconds on, then a minute, two, and so on up to every 10 minutes, and at the next song.
  Signed out, they wait for you to sign in again as the same person; they're never sent for anyone
  else. If the phone can't read that store ("This phone couldn't read its downloads"), the songs you
  start are held while the app is open and sent from there.
- **The newest 100** are also kept on the phone each time they come, so the Queue shows what you played
  lately with deadwax out of reach. Older ones need deadwax.
- **Kept by deadwax, for ever** - with logins on, each person's own; with logins off, one list for
  everyone who uses this deadwax. There's no Clear, here or in the web app. Removing someone in People,
  or Forget, takes theirs with the rest of what deadwax kept for them.

The Queue asks deadwax for the newest songs each time it opens, again when you come back to the app with
it open, and again when the network comes back with it open, so what you played in the web app meanwhile
shows. Offline it doesn't ask: it shows what the phone kept, with no "couldn't load" line unless you
scroll past that for older songs.

## Picking up where you left off

The app saves what you're playing in Navidrome, as the web app does: the queue (up to 2,000 songs, 50
of them before the one playing), the song, and how far in. It saves every 30 seconds while playing,
at each pause and change of song, and as the app goes to the background.

When the app opens with nothing playing, it puts back what you were last playing, paused at the
second it stopped, from whichever device saved it last: the web app, or another app on Navidrome. A
notice says where it came from ("Picked up from your Mac", "Picked up from Symfonium"; with logins
off, "Picked up from a Mac"). Nothing is fetched until you press play. It's put back with this phone's
Repeat and Normalization. The web app picks up the phone's queue the same way ("Picked up from your
iPhone", or "Picked up from an iPhone" with logins off).

A whole library's shuffle comes back however many songs in it is - its order, and its next songs
coming as before (until this build, one some 750 songs in came back as the songs fetched so far, which
then stopped). A queue you went back in comes back with every song you'd played on to still to come,
going back a second time included (until this build, going back again after changing the Queue while
the furthest song you'd got to played could come back without the songs played since).

Coming back to the app while paused, it looks again (at most every 15 seconds). With logins on, it
takes what another device saved since this phone last did. With logins off everyone shares one queue,
and a paused phone never takes somebody else's. The break-glass `deadwax` keeps no queue.

The phone also keeps the queue it last saved or picked up, in your own downloads' store on the phone:

- **Opened with deadwax out of reach** (Airplane Mode, WireGuard off, deadwax or Navidrome down), it
  puts that queue back, paused where it stopped, with no notice - so a phone opened on a plane still
  has what you were playing. Songs not on the phone are passed over as they come (see
  [Offline](#offline)).
- **A save that couldn't be sent** (no network, or the app closed before deadwax answered) is kept
  too. The next time the app opens, or you come back to it, it first asks deadwax what it has: if
  another device or app saved a queue since this phone last saved or picked one up, that one wins and
  is picked up as usual; otherwise the phone's own goes. While music plays, saves go as they always
  do. A save refused because you were signed out waits for you to sign in again as the same person;
  it's never sent for anyone else.

## The songs kept on the phone

Songs come as they are: a FLAC as FLAC, an MP3 as MP3. Only Ogg, Opus and WMA files come as MP3,
because iOS can't play them. The app starts playing as a song arrives, and fetches the next one ahead
of time.

Once a song has all arrived, it's kept on the phone, so playing it again doesn't fetch it again. Up to
2,000,000,000 bytes are kept (2 GB, as iOS's Storage screen counts), and the songs played longest ago
go first. iOS may also empty them when the phone runs short of space, and songs are then fetched
again. A song you skip past before it has arrived is let go, and its part deleted. This isn't a way
to play offline - iOS may empty it at any time - but a song kept whole when deadwax can't be reached
plays from it. To be sure of a song, download it: downloads are apart from these 2 GB, and are never
removed but by you.

## Downloads

Download an album from its page (**Download** in the top •••, or the toolbar's on the Mac), a song from its **•••**, or what's
still to play from Now Playing's **•••**. A downloaded song is the very file deadwax has - a FLAC as
FLAC, an MP3 as MP3 (Ogg, Opus and WMA come as MP3, which iOS can play) - and it's what plays from then
on, online or not, bit for bit as deadwax sent it, through the same seamless joins and the same
normalization as a stream.

- **In the background.** Downloads carry on with the app in the background and the phone locked, as
  iOS allows. Closing deadwax from the app switcher stops them until you open it again.
- **Checked once here.** Each song's size is checked against deadwax's file, and a FLAC's sound
  against the fingerprint the file carries, so a copy that arrived damaged is fetched again (three
  tries). A copy that fails the sound check three times is the file on deadwax damaged: the app
  stops downloading it until that file changes (see [Damaged downloads](#damaged-downloads-651)).
  Tags in the file - a big cover, or ID3v1 and APEv2 tags after the music - are not damage, and a
  song with them plays to its very end, joining the next seamlessly. A song plays before its check
  is done.
- **Waiting.** A download waits, and says so, for Wi-Fi (see Download over, below), for a connection,
  for deadwax, for you to sign in, for room under the storage limit, or for space on the phone, and
  starts by itself when it can. Your library's own downloads can also wait for the phone to charge
  (see [Only while charging](#your-library-on-this-phone)).
- **Removing** one album or song needs no confirmation: it can be downloaded again. **Remove All
  Downloads** asks first.
- **Per person.** Each person signed in on the phone has their own downloads. Signing out keeps
  yours, for when you sign in again; another person's are listed as "Other accounts on this phone".

### Settings > Downloads

- **Storage**: what's downloaded ("2.1 GB of 20 GB"), a bar, and "12 albums · 148 songs · 41.2 GB
  free on this phone". **Storage limit**: 5, 10, **20 GB** (the default), 50, 100 GB, or No limit.
  Lowering it below what's here removes nothing you downloaded yourself: new downloads wait for
  room, and it says so in amber. (Albums [your library](#your-library-on-this-phone) downloaded by
  itself make way, from the bottom.) The 2 GB of songs kept from streaming are apart from it. With other accounts' downloads on
  the phone, **Other accounts on this phone** has their size and **Remove** (it asks first).
- **Your Library** ("The Collection" with logins off): **Download your library**, what it's doing,
  and **Only while charging** - see [Your library on this phone](#your-library-on-this-phone).
- **Download over**, a menu, as Storage limit is: **Wi-Fi Only** (the default) or **Wi-Fi and Cellular**. Under it,
  what the chosen one does ("Downloads use Wi-Fi alone - never mobile data, a hotspot or Low Data Mode.", or
  "Downloads use mobile data too, whenever there's no Wi-Fi."), then what the phone is on now ("On mobile data now -
  downloads wait for Wi-Fi."), in amber while a download waits for it. Changing it applies at once. Both settings
  are kept on this phone.
- **Downloading**: each album on its way - "4 of 12 songs", or what it waits for, with a bar while it
  downloads. While your library is downloading, one row says so for all of it: "Your library - 38 of
  412 albums to go · 12.4 GB", or what it waits for, with a bar; a tap opens the Library's Downloaded.
  Each [downloaded playlist](#downloading-a-playlist) with songs to come has one row too: "Late night -
  3 of 12 songs to go", or what they wait for; a tap opens it.
  **Didn't Download**: each album with songs that didn't, why, and **Try Again** (**Try All Again** when
  there's more than one); swipe a row to **Remove** them - for an album your library downloaded, that
  leaves the album off the phone, as its Remove Download does, though songs of it you downloaded
  yourself stay. When songs of it are already here, it asks first - "Leave Dummy off this phone?",
  saying those go too - with **Remove Download** and Cancel. A row of songs only a downloaded playlist
  wants has no swipe: remove the playlist's download. **Downloaded**: each downloaded playlist first
  ("12 songs · 412 MB"), then every album on the phone, largest first,
  with its size and its check - **Checked** (for a file that isn't FLAC, its size is all there is
  to check), **Checked by size** (a FLAC that carries no fingerprint, or whose fingerprint couldn't be
  read), or **Checking…**. A song only a
  downloaded playlist wants is under the playlist's row, not an album's. Tap a row for its album or
  playlist; swipe it to **Remove**.
- **Remove All Downloads**, which asks first. With Download your library on, it's turned off too (the
  question says so), or your library would download it all again. Downloaded playlists go too (it says
  so); they stay in Navidrome.

### Your library on this phone

**Download your library** (Settings > Downloads, off until you turn it on - or Turn On on the Library's
card) keeps your library on the phone by itself: the albums you've added, newest first, as many as
fit in your storage limit. With logins off, and for the break-glass `deadwax` sign-in, it's **Download
the collection**: every album deadwax holds, newest first. The phone remembers the setting, for
whoever is signed in. This is app 0.9's, on the `ios` branch - not yet in a release.

- **What comes first**: the album you added or played most recently (a play counts for 30 days).
  Whole albums only, and only after everything you downloaded yourself: what you download is never
  removed to make room for your library, and it always has most of the downloads at once (your
  library has at most 20 of the 100). A new album comes onto the phone only with a little to spare
  (50 MB, or 1% of the limit if that's more), so one at the edge isn't downloaded and then removed
  again when its cover arrives; an album already here keeps its place while it fits at all.
- **What it says**: "All 212 albums fit in 20 GB.", or, in amber, "1,240 of 3,010 albums fit in 20 GB.
  Raise the limit or download fewer." With No limit, the phone's own space decides ("1,240 of 3,010
  albums fit on this phone."), always keeping 2 GB free. While it reads each new album's songs from
  deadwax it says "Reading your library - 1,240 of 3,010 albums" with a bar. Under it, "Checked 3
  minutes ago" - or "Couldn't check with deadwax - showing what was there last time."
- **When it checks**: as the app opens, when you come back to it after a minute or more, every 15
  minutes while it's open or playing, when deadwax answers again, straight after Add to or Remove from
  my library - and when you pull down on Settings > Downloads. A check that fails doesn't put off the
  next one. It downloads ten albums at a time, and the next as those arrive (one at a time with Only
  while charging on, below).
- **Keeping up with deadwax**: each album's songs are read once, then again when its album page is
  opened, and once a week (up to 20 each check), so a song deadwax re-tags under a new id is
  followed. An album that can't be read is skipped, and read after the others at the next check.
- **What it removes, and when**: only what it downloaded itself, never a song you downloaded yourself
  (or, later, one in a downloaded playlist), and never a play waiting to be sent.
  - An album you **remove from your library elsewhere** (the web app, Amperfy) goes when a second
    check, ten minutes or more after the first that missed it, agrees - so a star that flickers while
    deadwax re-tags an album costs nothing. One you remove **in the app** goes as soon as deadwax's list
    agrees.
  - **Lowering the storage limit**: the albums at the bottom make way, whole. Raise the limit and they
    come back.
  - **The phone falling under 2 GB free**, or **downloading something yourself on a full phone**: the
    albums at the bottom make way, whole - only as many as the phone needs, and only once it has been
    short for a few minutes, so one odd reading of the phone's free space never removes anything.
    Meanwhile what you downloaded waits ("the phone is full"), and starts as the room is made. A new
    album never pushes out one already here.
  - **A song that left its album** (deadwax re-tagged it, or it was replaced) goes only when a second
    read of the album, ten minutes or more after the first that missed it, agrees. A read that comes
    back empty, as one can while Navidrome rescans, changes nothing.
  - **Remove Download** on one of its albums: it goes, and stays off until you download it again.
  - **Turning it off**: everything it downloaded goes (what you downloaded yourself stays). With any of
    it on the phone, it asks first - "Remove the 412 albums downloaded with your library?", with what
    they take - with **Turn Off and Remove** and Cancel. It remembers your library, so turning it on
    again says what fits at once.
- **When deadwax's list looks wrong** - empty while the phone has albums of your library, or missing
  more than half of them at once (more than 10) - **nothing goes**. Settings > Downloads asks instead, in
  amber: "deadwax says your library is empty. Remove the 212 albums downloaded with it from this
  phone?", with **Keep Them** and **Remove**. Keep Them keeps them and puts the question away. Remove
  doesn't remove anything at once either: they go only if deadwax still says the same at a check ten
  minutes or more later. A list that stopped at deadwax's 10,000 albums is never believed. Removing
  the last album of your library in the app removes it, without the question.
- **The ten minutes are by the phone's clock**: moving the clock forward in Settings between two checks
  could make them agree early. The few minutes of "the phone is full" go by the phone's own running
  time, which Settings can't move.
- **Covers, lyrics and normalization** of the albums it downloads are kept as for any download.
- **Only while charging** (under the line of what fits, off until you turn it on, kept on this phone):
  "Your library's albums download only while the phone is charging. Albums you download yourself don't
  wait." On, with the phone unplugged, your library's albums wait, and say "Waiting for the phone to
  charge" - in an album's download menu, with "Only while charging is on - in Settings > Downloads." under
  it, and in Downloading's row for your library. Unplug it
  while the app is open or playing and what's downloading for your library stops at once, keeping
  what had come, and carries on from there when you plug it in again. With the app in the background,
  iOS downloads what it's been handed and the app can't stop it, so with Only while charging on your
  library hands iOS one album at a time (at most 20 songs at once): unplugged overnight, at most one
  album more comes down. A song that has downloaded nothing for 30 minutes doesn't hold that up: it's
  started again from where it got to, and your library goes on to the next album meanwhile. Albums you
  download yourself never wait for it.
- **In the background**: with the app closed (but not swiped away), iOS may run it now and then -
  about 15 minutes after you leave it, at the soonest - to check your library and hand over what's
  next, reading at most 20 new albums' songs each time, and stopping after 20 seconds whatever it has
  done; and, with Only while charging on and your library still downloading, once the phone is
  plugged in - even if, when you left the app, it was waiting for Wi-Fi or for deadwax rather than
  the charger. Albums below one whose songs it hasn't read yet wait until it has, so nothing is
  downloaded only to make way again. iOS decides when, possibly rarely; Background App Refresh off
  (the iPhone's Settings > General > Background App Refresh), or Low Power Mode, can stop it. It follows the same
  rules as with the app open: nothing goes that wouldn't then - the ten minutes between two checks
  hold, and the phone being short of space is never believed within a run that started the app,
  which iOS gives only seconds. Just after the phone restarts, before you first unlock it, the app
  can't read its own settings: if iOS runs it then, it does nothing. Downloads iOS starts
  while the app is in the background may wait for Wi-Fi and power by themselves. Swiping deadwax away
  in the app switcher stops all of it until you open it again.

## Offline

When the phone has no network, or deadwax doesn't answer (WireGuard off, away from home), the app
says so in an amber strip at the top of each page - "Offline - showing what's on this phone", or
"Can't reach deadwax - showing what's on this phone". Tap it for more, and, when deadwax isn't
answering, **Try Again**. It goes by itself once deadwax answers.

- **The Library's Albums page is Downloaded**, under the same buttons (Downloaded's own goes, the Albums page being
  it, and Yours | All is put away until deadwax is back - on **All**, All stays as it was, showing what's in hand,
  with Yours | All to come back by): headed Downloaded, with
  Downloaded playlists and "Only downloaded albums play until deadwax is back." at its top. It changes
  only when you're not looking at it (another tab, an album open over it, the app in the background), so
  it never moves under your finger; until then the list you were on stays, with every album not on the
  phone dimmed. ••• > **Your Albums** (or **Albums**, without a library of your own) takes you to the full
  list, dimmed but for what's here; ••• > Refresh checks whether deadwax is back; ••• > **Shuffle
  Downloads** shuffles the songs on the phone (see [Shuffling your library](#shuffling-your-library)), and a pull
  plays a random album of those downloaded ([A random album from the pull](#a-random-album-from-the-pull)).
- **The Queue** dims the songs that aren't on the phone; a tap on one does nothing (see [the Queue](#queue)).
- **An album's page** shows what's on the phone, dims the rest, and Play, Shuffle and a pull down play only
  the songs here ("Pull to shuffle the songs on this phone"). An album with nothing here says "This album isn't on
  this phone - it plays once deadwax is back."
- **Songs**: the songs already fetched stay, the ones not on the phone dimmed, and no more are fetched (see
  [Songs](#songs)).
- **Search**: a list already drawn for the words stays, what isn't on the phone dimmed; new words wait for
  deadwax: "Search works once deadwax is back." (see [Search](#search)).
- **Playlists**: one with a song on the phone, among the last eight you opened since the app started,
  opens with the songs not on the phone dimmed; the others are dimmed and open nothing. None is made or
  changed: Add to a playlist… is left out of the ••• menus, and New playlist and Edit are dimmed (see
  [Playlists offline](#playlists-offline)).
- **Playing**: a song that isn't on the phone is passed over to the next one that is ("Skipped "Roads"
  - it isn't on this phone"). With nothing left that's here, the player stops on it, paused: "Not on
  this phone - it plays once deadwax is back." Play tries it again.
- **Covers**: a downloaded album's is on the phone. Any other album's shows only if it was on screen
  a moment ago; otherwise it's an empty square until deadwax is back.
- **Opening the app** with no network: it opens at once, as last time, onto the strip and Downloaded,
  with the queue you were last playing put back, paused (see
  [Picking up where you left off](#picking-up-where-you-left-off)).
- **Lyrics**: a downloaded song's are on the phone and show as online. For a song with none kept,
  **Lyrics** is dimmed: "Lyrics - not on this phone" (see [Lyrics](#lyrics)).
- **The Queue** still shows what you've played: the newest 100 the phone kept, and every song started
  since, here at once (see [What you've played](#what-youve-played)). Scrolling further up asks deadwax
  for more, and says it couldn't.
- Plays, and the songs you started, are kept and sent later; downloads waiting carry on once the phone,
  or deadwax, is back.

## The checks

**Written while the tab was called You.** Where the checks below send you to it, they name the tab and its pages as
Settings has them now - Settings > Getting Albums, Playback, Downloads, Account and About, and Debug under Settings >
This phone - and the web app's managing pages as its desktop sidebar has them, under Manage. Read a list of ticks as a
row with a menu ([Settings](#settings)). Checks 310-319 are the new layout's own.

Phase 1 exists to answer these on the phone. Note what you see for each.

1. **Sign in and count.** Sign in with your Navidrome account. The Library shows your albums: does
   the count above them match the web app's Library? And All albums against the web app's All music?
   If you're an admin, Settings > This Phone > Debug > Library says how many each list had and how long it took to
   come: note the times.
2. **The joins.** Find the test album under All music > All albums ("start test" in Find), tap song 9
   and let it run into song 10: one unbroken tone, with no gap, click or blip. Then a live or
   continuous album you know well: is every join seamless? Then previous: in a song's first 3 seconds
   it goes to the song before, and after that it starts the song again.
3. **Normalization, Automatic.** With Normalization on Automatic (Settings > Playback), play an album. Info
   > About > Sound > Normalization says "Album volume matching, ..." with the same change for every
   song of it. While it plays, add a song from another album with **•••** > Add to Queue (Play Next until
   16 Nov): when it plays, Info says "Song volume matching, ...". (The app had no Search yet, so a song added
   stands in for a song played on its own.) Then set Normalization to Off and play the album again: Info
   says "Off". Note how long the first song of an album never measured before takes to start.
4. **Quiet and loud.** A quiet old album, then a loud new one (add it with Add to Queue): about the same
   loudness, and no distortion on the quiet one brought up. Info says how much each was changed.
5. **Up Next.** While an album plays: add a song with Add to Queue, then another, then open Up Next. Are
   they under Playing Next, in that order? Edit: drag one, take one out with its red minus button
   (one tap), Done. Clear. Shuffle on and off: the song playing goes on untouched. Repeat One plays the
   song again; Repeat All starts the album again after its last song. Then **what you've played**: play
   an album from song 5, tap song 8 in Up Next, and press Previous three times - 7, 6, 5. Scroll up: the
   songs played are there. Tap one: it plays again, the row stays under your finger, and Up Next carries on as
   it was.
6. **Picking up, both ways.** Play an album on the phone, pause it, and close the app (swipe it away).
   Open the web app on the Mac: the same queue, song and second, paused. Then play something else on
   the Mac, pause it, and open the app on the phone: it has it, paused, and says "Picked up from your
   Mac" ("Picked up from a Mac" with logins off, where everyone shares one queue).
7. **Plays.** Songs played on the phone turn up in Navidrome's recently played (and on Last.fm or
   ListenBrainz, if Navidrome is linked to them).
8. **AirPlay and AirPods.** AirPlay to a speaker from Now Playing, and back to the phone. AirPods
   connecting in the middle of a song: it carries on from the same place. Take one out: it pauses.
9. **An hour locked.** Play a long album or two, lock the phone and leave it in a pocket for an hour:
   no stop, and no stutter. The lock screen shows each song, and pause and play work there and from
   the AirPods.

### What only a phone can tell

The tests can't reach these either. Note what happens.

- **A phone call in the middle of a song.** It pauses, and after the call it carries on from the
  same place.
- **Repeat One, or a change in Up Next (move or take out a song, Add to Queue), in a song's last two or
  three seconds.** By then the next song is lined up for a seamless join, so a change to the queue is
  held and made after it: Repeat One turned on there repeats the next song, not this one. A tap on a
  row isn't held: it still plays that row at once. Try a tap there too. Does any of them sound wrong
  at the join?
- **WireGuard off in the middle of a song**, away from home. What does the mini player say, and does
  the music come back once WireGuard is on again?
- **The Library's grid flung from A to Z**, on a big library. Does it keep up? To see its memory,
  run the app from Xcode: open `ios/Deadwax.xcodeproj`, choose the iPhone and press Run, as in step 5
  of [Once](#once). Xcode's Debug navigator then shows the app's memory while you fling: note it.
  Running it this way installs a Debug build over the app (everything on the phone stays), so run
  install.sh afterwards to put the Release build back.
- **Sign out, then sign in as someone else.** Their Library, and nothing of the first person's queue.
- **Download your library on a phone with little space left.** It keeps 2 GB free by the phone's own
  measure of free space, the one iOS uses for what it would make room for. Does the iPhone's Settings > General >
  iPhone Storage agree with what Settings > Downloads says, and does anything else on the phone complain?
  When the phone dips under 2 GB, Debug says "under the reserve · confirming", then after a few minutes
  "giving way" - does only the bottom album go, and only as much as was needed?

### Phase 2's checks: downloads

1. **An album, on Wi-Fi.** Tap an album's download arrow: the ring fills, the line under the title
   counts the songs, and Settings > Downloads shows it under Downloading with a bar. Once it's here: the
   filled arrow, "Downloaded · ... MB" in its menu, and Settings > Downloads lists it with **Checked** (or
   Checking… for a moment). Does a 24-bit 192 kHz album check in reasonable time (Debug > Downloads)?
2. **Locked.** Ask for a big album, lock the phone and leave it for ten minutes: is it all here?
3. **Wi-Fi Only.** On mobile data, ask for an album: "Waiting for Wi-Fi", and Settings > Downloads' line
   in amber. Back on Wi-Fi, does it start by itself? Then Wi-Fi and cellular: does it download on
   mobile data?
4. **Airplane Mode.** Turn it on with an album downloaded: the amber strip, and the Library on
   Downloaded once you come back to it. Play the album: every join seamless, Info says "This phone -
   checked", and Normalization says what it said online. Open an album not on the phone: it says so.
5. **Skipping.** With Airplane Mode on, play a list (or Up Next) mixing downloaded and not: the songs
   not here are passed over, with the notice; at the end, it stops on the first song not here.
6. **Opening offline.** Close the app from the app switcher, turn on Airplane Mode, open it: straight
   onto the strip and Downloaded, with no wait.
7. **Back.** Turn Airplane Mode off: the strip goes ("Back online" with VoiceOver), the plays made
   offline turn up in Navidrome, and the Library is your albums the next time you come to it.
8. **WireGuard off, away from home.** The strip says "Can't reach deadwax"; **Try Again** while it's
   off, and the strip goes by itself once it's on.
9. **Force quit mid-download.** Ask for an album, close the app from the app switcher, open it again:
   Settings > Downloads says downloads stopped, and they carry on.
10. **The storage limit.** Set it to 5 GB with more than that here: the amber line, and nothing
    removed. A new album waits for room.
11. **Sign out and in.** Your downloads stay through a sign-out; signed in as someone else, they're
    "Other accounts on this phone".
12. **Remove All Downloads**: it asks, then the screen is empty and the Library's Downloaded row goes,
    and the iPhone's Settings > General > iPhone Storage > deadwax shows the space back.
13. **A downloaded album opens at once**, online too: no spinner before its songs.
14. **deadwax up, Navidrome down** (Navidrome's container stopped): the Library's "isn't available"
    screen has On this phone > Downloaded under it, and a downloaded album plays.
15. **The strip under every bar**: on the Library (with Find), an album's page and Settings > Downloads,
    offline, the strip sits under the bar and the list scrolls under it without showing through.
16. **VoiceOver and the largest text size**: the download button ("Download, Downloading, 40
    percent"), a song's actions, the strip as it comes and "Back online" as it goes; at the largest
    text size, Settings > Downloads and an album's page with nothing cut off.
17. **The queue, kept.** Play a downloaded album, pause halfway through a song, and close the app from
    the app switcher. Turn on Airplane Mode and open it: the mini player shows that song, paused at
    the second you left it, with no notice, and Up Next is as you left it. Press play: it plays.
18. **A queue saved offline, then elsewhere.** (a) Still in Airplane Mode, skip to another song and
    pause; close the app from the app switcher. Turn Airplane Mode off and open the app: the song you
    skipped to is there, paused, with no notice. Open the web app on the Mac with nothing playing
    there: "Picked up from your iPhone", on that song. (b) Again in Airplane Mode, skip to another song,
    pause and close the app; then play something else on the Mac for a minute. Turn Airplane Mode off
    and open the phone: "Picked up from your Mac", on the Mac's song - the phone's offline queue
    didn't overwrite it.
19. **Up Next's marks.** Play a downloaded album, then add one that isn't with Add to Queue; open Up Next: the
    first album's songs have the grey filled mark at the end of their line, the second's none. Now
    Playing's **•••** > **Download Up Next**, then Up Next again: the second album's songs go dotted,
    then a ring fills, then the filled mark, and nothing else in a row moves. With VoiceOver, a row
    says "Roads, play now, Downloaded". Do the marks look as they do on the album page, and as Apple
    Music's would?
20. **Up Next offline.** Play a downloaded album with one that isn't queued after it, turn on Airplane
    Mode and open Up Next: the songs not on the phone (History's too) are dimmed, a tap on one does
    nothing, VoiceOver says "Not on this phone, dimmed"; the song playing isn't dimmed. **Edit**: a
    dimmed song's minus and handle still work - take one out, move one. At the largest text size,
    each mark sits after its line, level with the line's first line, clear of the handle.

### Lyrics' checks (app 0.4)

Use a song deadwax filed with synced lyrics (Dummy's "Roads", say), one with lyrics saved without
timings, an instrumental, and Five Finger Death Punch's "American Capitalist". Keep Apple Music to
hand: several of these ask how it compares.

- **P1 The button.** Now Playing's bottom row is Lyrics, AirPlay, Up Next, •••. Lyrics is a speech
  bubble, filled and purple while on. (Since R3 the row is Queue, Lyrics, AirPlay, Info and EQ, each a
  word under its icon, the ••• beside the look button at the top: checks 532-538.)
- **P2 Opening.** **Not done yet.** Play "Roads", open Now Playing, tap Lyrics: the lyrics take the cover's place, the
  title and the buttons don't move, the line being sung is white and about a third of the way down,
  and the lyrics move up smoothly as each line comes. Tap Lyrics again: the cover. Scroll the lyrics
  hard: Now Playing never starts closing; a swipe down from the top row (Close's, since R4b) closes it.
- **P3 Your own scroll, and a tap.** Scroll up to read ahead: it stays where you put it, the lit line
  still changing. Let go; about four seconds after it stops, it goes back to the line being sung -
  sooner, later or the same as Apple Music? Tap a line further on: the song jumps there and plays on.
  Pause, tap a line: it plays from there - does Apple Music start playing too? Pause, scroll down,
  wait ten seconds: it stays. Press Play: back to the line being sung.
- **P4 The lead.** Tap a line and listen: does it light as the words start, a beat after, or before?
  On "American Capitalist", does the lit line ever show the line just sung? (`LYRICS_LEAD_MS` is what
  moves it, for every player at once.)
- **P5 Breaks, and lyrics without timings.** A song with a long intro or a guitar break: three dots,
  lighting one by one, then the next line. The song without timings: "These lyrics aren't synced to
  the song." above them, every line white, nothing moving by itself.
- **P6 None, and on from song to song.** The instrumental: Lyrics is dimmed and does nothing. With
  lyrics on, let a song with lyrics run into it: the cover shows and Lyrics stays lit; the next song
  with lyrics shows them again. Close Now Playing with lyrics on and open it again: still lyrics.
- **P7 Larger Text.** The iPhone's Settings > Accessibility > Display & Text Size > Larger Text at the largest:
  the lines wrap and stay readable, the line being sung clear of the soft edges, and the bottom row's
  four buttons fit.
- **P8 Increase Contrast, Reduce Motion, Bold Text** - and the brightest cover you have (a white
  sleeve): the background goes darker as lyrics open, and the dim lines are still easy to read. With
  Reduce Motion, the lyrics jump from line to line, with no spring.
- **P9 VoiceOver.** Swipe through the lyrics: each line its words and its time, "now" on the line
  being sung, then "Plays from here."; the rotor's Actions has "Go to the line being sung", and it
  goes there. While you're on a line, the lyrics don't scroll away. Double tap a line: it plays from
  there. Does a three-finger scroll hold the lyrics, and do they come back after?
- **P10 Offline.** Download an album, turn on Airplane Mode, play it: its lyrics show and follow. A
  song downloaded with app 0.3 shows lyrics offline once the app has been opened with deadwax in
  reach since the update. A song not kept: Lyrics dimmed, "Lyrics - not on this phone" to VoiceOver.
- **P11 AirPlay.** AirPlay to a speaker: do the lines still land with the words? (AirPlay delays the
  sound by a second or two.)
- **P12 The lock screen**: as before - no change at all - and the music plays on locked as it did.

### The EQ's first checks

These came with the build that put the EQ's audio unit in, before it had anything to set but Debug's
test (Settings > This Phone > Debug > EQ); they still hold. Install the usual way, not with `--debug`: a Debug build's
EQ runs far slower than the one that ships. AirPods:

- **E0a Muffle.** Play test sound 1. Debug's EQ says "Unit: In the graph: passing every sample
  through" and "Render block: iOS asked for it" some number of times (tell me the number; if it says
  iOS hasn't, stop there and tell me). Turn on **Muffle what plays**: the beeps sound muffled at once,
  with no click. Turn it off: they sound as before.
- **E0b The join.** Play songs 9 into 10 (one tone cut in two) and turn Muffle on and off ten times as it
  plays: no click, no drop, no break at the join.
- **E0c Nothing changed.** With Muffle off, play an album you know well: it sounds exactly as it did
  before this build.
- **E0d The lock screen.** Stay on Debug and lock the phone. Pause from the lock screen, then press an
  AirPod's stem: the lock screen shows play after the pause, and the press plays. Do it with Muffle
  on, then off. (Leaving Debug turns Muffle off, so start each from Debug.)

### The EQ's checks (app 0.5)

The EQ's own page, with AirPods unless it says. Install the usual way, not with `--debug`.

- **E1 Playback's row.** Settings > Playback: after Normalization, **EQ**, with "iPhone speaker" under it and
  "Off" at the right; its note below.
- **E2 The speaker, off.** Open it with the speaker playing: "iPhone speaker", "Connected now", the EQ
  switch off, a flat curve in grey, "Off: nothing changes the sound."
- **E3 It follows the output.** Connect the AirPods and play: the page changes to "James's AirPods
  Pro" by itself (if your finger isn't on a slider). The speaker is now under **Other Outputs**, Off.
- **E4 Bass Boost.** Preset > **Bass Boost**: the switch turns on; back on the EQ page the sliders
  show it, the curve shows the bass lifted, and the line says "Preamp -6.1 dB, so loud songs don't
  clip." You hear more bass - and everything a little quieter, which the volume buttons give back.
- **E5 A slider.** Drag the 125 slider up and down while a song plays: the sound follows your finger,
  smoothly, never clicking; a small tick under your thumb at 0. Touch its column away from the knob:
  the knob doesn't jump. Double-tap it: back to 0. "Preset" now says "Custom".
- **E6 Your preset.** **Save as Preset…**, call it "Mine": it's under "Your Presets" in Preset. Try to
  save another as "bass boost": "There's already a preset called "Bass Boost"." Rename "Mine", then
  delete it - the sliders stay where they were.
- **E7 On and off.** Flip the EQ switch on and off while a song plays, a dozen times: a clean A/B, no
  click.
- **E8 Out and back in.** Take the AirPods out mid-song: it pauses, as before. Play: the speaker plays
  Off - flat. Put them back in and play: Bass Boost again from the first sound. Then Settings > This Phone > Debug > EQ:
  what does **Start took** say?
- **E9 Tune the presets.** Try each of the nine on two albums you know. Tell me any that sound wrong,
  and which way (too much, too little, the wrong place) - the numbers move to what you settle.
- **E10 From Now Playing.** Now Playing > **•••**: **EQ**, with "Bass Boost" under it (or only "EQ" -
  tell me which); it opens the same page over Now Playing, and **Done** closes it.
- **E11 Info.** Info > About > Sound shows **EQ**, "Bass Boost on James's AirPods Pro, preamp -6.1
  dB"; turn the EQ off: the row goes.
- **E12 An hour locked.** With the EQ on, lock the phone and play a whole album: nothing different
  from off but the sound - no drop-outs, no silence; pause and play from the lock screen and the
  AirPods: play and pause right every time. Unlock and open Debug's EQ: the Render row's "refused
  blocks" should be 0.
- **E13 Two rates.** Play a hi-res album and a 44.1 kHz album back to back with the EQ on: no break
  between them; Debug's EQ **At this rate** says 48 kHz.
- **E14 VoiceOver.** The page reads the output, the switch, "The EQ's curve" with what it does (try
  the rotor's Audio Graphs > Play Audio Graph), the line under it, Preset, then "31 hertz, 0 decibels, adjustable" … -
  swipe up: "plus 1 decibel".
- **E15 The outputs' IDs.** Debug's EQ, **Output**: tell me the AirPods' ID; switch the phone off and
  on, and tell me again - and the same for the car, and a USB DAC if you have one.
- **E16 The largest text.** The iPhone's Settings > Accessibility > Display & Text Size > Larger Text at the
  largest: the sliders are ten rows with - and + buttons; everything else wraps.

### AutoEq's checks (app 0.5)

Needs deadwax 2.1.7 or later (`:experimental` for now). AirPods with no correction, unless it says.

- **E17 The suggestion, and Use.** On the AirPods' EQ page, under Correction: "AutoEq has corrections
  for AirPods Pro", "16 models - pick yours" (or however many AutoEq has by then). Tap it: the picker, "AirPods Pro" searched, the first
  generation and the Pro 2's under **Suggested for James's AirPods Pro**. Open the one for your
  generation (for the Pro 2, the listening level and ANC you use): "Measured by …", the curve, Other
  measurements - then take the AirPods out on that page before tapping: the button still says **Use
  for James's AirPods Pro**, the line at the top says they aren't connected, and using it goes back to
  their EQ page, the correction on them - the speaker's EQ unchanged. Put them back in: it plays.
- **E18 What it does.** With the tone Flat, flip the EQ off and on while a song plays: the
  correction's difference (more neutral: often a little less bass bloom and more treble detail on
  AirPods). Then Bass Boost on top: both, one curve, the correction as a thin dashed line under it.
  Tell me how the curve changes when you choose the correction - does it fade across or jump?
- **E19 Searching.** In the picker, search "hd650", "hd 650" and "airpods": each finds what you'd
  expect. Search "zzz": "AutoEq has no headphones called "zzz"." Then None: the correction goes, and
  back on the EQ page the suggestion is back. Swipe it for **Not Now**: it goes, and doesn't come back
  after closing the app and opening it again.
- **E20 Offline.** Airplane mode (or WireGuard off away from home), then search: "Can't connect to
  deadwax." with Try Again - and the correction still plays. The suggestion isn't shown while
  offline.
- **E21 Headphone Accommodations.** If you use Headphone Accommodations (the iPhone's Settings > Accessibility >
  Audio & Visual), turn it off with a correction on: the two stack otherwise.

### Advanced's checks (app 0.5)

AirPods with an AutoEq correction on (E17), unless it says. Import and export need nothing of
deadwax.

- **E22 Advanced on.** At the bottom of the EQ page, turn **Advanced** on: the curve grows, with a
  handle for each filter; Correction lists the filters, lowest first; **Preamp** after Tone says
  "Automatic". Then Settings > This Phone > Debug's EQ section, **Render**: tell me both numbers.
- **E23 The handles.** Drag a handle sideways, then up and down, then pinch it: the sound follows,
  its numbers show above the curve, its row changes too, and the Correction row says "- changed".
  Tell me whether a drag on the curve away from the handles still scrolls the page, and whether the
  pinch takes the filter you meant. Then **Back to AutoEq's** (touch and hold the Correction row):
  the curve and the sound go back.
- **E24 A filter of your own.** **Add Filter**: a peak at 1000 Hz opens. Type +6 for Gain and 4 for
  Q: you hear a peak in the upper mids. Back on the EQ page, switch its row off and on.
- **E25 The preamp by hand.** Turn **Automatic** off: nothing changes in the sound. Set the preamp
  to -2 dB with Bass Boost on: "Loud songs may clip: the curve boosts … dB more than this preamp
  takes away." in amber, under the curve and under Preamp.
- **E26 Export, and back.** Set the tone to **Flat**, then Export… > **The Whole Curve** to Files;
  then **Import from Files…** that file: the preview shows the same curve and numbers; Import -
  nothing changes in the sound.
- **E27 Shared from another app.** AirDrop a ParametricEQ.txt from your Mac (or save one from
  Safari) and share it to deadwax - once with the Library showing, once with Now Playing open, once
  with Up Next open: the preview opens over whatever is showing, For set to the output playing.
  Tell me if any of the three didn't show it.
- **E28 A GraphicEQ.** Import a GraphicEQ.txt from AutoEq: "Converted from a GraphicEQ curve: …
  filters, within … dB"; compare it by ear with the same headphone's ParametricEQ.txt.
- **E29 Refused.** Copy an Equalizer APO setting with `Include: other.txt` in it, and Paste: "Can't
  import this file" and why ("Line … includes another file (other.txt). Import that file itself.").
- **E30 VoiceOver.** On the filter rows: "Filter 3: peak at … hertz …", "On", its switch "Filter 3
  on", and the Delete and Turn Off actions.

### The EQ's follow-ups' checks

- **E31 Cuts only.** Choose **Bass Reduce**: the line under the curve says "Cuts only: nothing gets
  louder." and Preamp (in Advanced) "0.0 dB"; then **Bass Boost**: "Preamp -6.1 dB, so loud songs
  don't clip."
- **E32 A file, changed.** Import a ParametricEQ.txt, then change one of its filters: the Correction
  row's line reads "From … ParametricEQ.txt - changed". Import it again: "- changed" is gone.
- **E33 A big export, read back.** Import a GraphicEQ.txt from AutoEq, move every one of the ten
  sliders off 0 (Custom), Export… > **The Whole Curve** to Files, then **Import from Files…** that
  file: the preview shows the same curve, with no "Can't import this file". Cancel (imported under
  the same tone, it would play twice).

### The turntable's first checks

These come with the build that adds the turntable's sound engine, before it has a screen. They use
Settings > This Phone > Debug > Test Sounds > **The record's engine beside the song**. Install the usual way, not with
`--debug`.

- **0a Both at once.** Play test sound 1, then tap **Start** on the record's engine. You hear both
  at once: the beeps unchanged, with the record's run over them.
- **0b Nothing in the song.** While the test sound plays, tap **Stop** and **Start** five times.
  Nothing should be heard in the test sound: no click, no drop, no change of level.
- **0c The clock.** Watch the **Clock** row for a minute on the speaker, then on earbuds. Once it
  has settled, the first number moves by no more than a millisecond or two. Tell me both numbers,
  for each.

### The turntable's checks (app 0.6)

These come with the build that puts [the turntable](#the-turntable) on Now Playing. Earbuds or the
speaker unless a check says. The numbers are the turntable plan's, so answers can say "check 8".

- **1 The settings.** Settings > Playback: Gapless, then **Now Playing opens as** (Cover ticked), then
  **Pause winds the record down** (on), then Normalization - each with its note under it. Choose
  **Turntable**.
- **2 Opens as.** Play an album and open Now Playing: it opens on the turntable. The top-right button
  switches to the cover and back. Close and open it again: it opens on the turntable, whatever you
  switched to.
- **3 Nothing jumps.** Switch between the two: the title and the artist move to the middle and back,
  and nothing moves up or down - the time line sits in the scrubber's row, and the titles and the
  buttons below stay put. The turntable is about as wide as the cover was (a few points narrower, not
  a small record in a tall gap), and nothing overlaps.
- **4 CD art.** An album you've saved CD art for (the web app's **Get CD art**): the record's face is
  the CD art. A two-disc album with a `disc2.jpg`: a disc 2 song shows it. An album with none: a black
  record with the cover as its label.
- **5 It turns.** While playing, a turn every 1.8 seconds, smoothly. Debug > Turntable's **Frames under
  a hand** (after a turn by hand) should show few late.
- **6 Tap and wind down.** Tap the record: the song pauses, its sound slowing to a stop over about a
  second with the platter. Tap again: it plays. Turn **Pause winds the record down** off: the pause is
  instant. Pause from the cover: always instant.
- **7 Hold and turn.** Hold the record while it plays: the song pauses under your finger. Turn it
  slowly, quickly, backwards: you hear it follow, a little more than an eighth of a second behind;
  resting your finger is silence.
- **8 The handover.** Let go mid-turn: the record carries on at your hand's speed, the motor brings it
  back up, and the song carries on. Listen to the moment the song takes over: no jump back, no repeat,
  no gap - and nothing that sounds doubled or briefly louder. Ten times, with a downloaded song and
  with one streaming; tell me Debug's **Handover** row after a few.
- **9 The coast.** Pause, then flick the record: it coasts to a stop with its sound, and the song stays
  paused where it stopped; play starts from there.
- **10 The arm.** Drag the arm: the head lifts, the time line says "Needle up · ..."; let go and the
  song plays from there. The head stays on the end of the arm the whole time: lifted, it grows a touch
  with a soft shadow round it, as if it came toward you. Tap the head quickly a few times: it swells and
  settles back smoothly, never jumping sideways off the arm or flickering. With Reduce Motion on, it
  changes size at once instead.
- **11 An MP3.** Turn the record on one: silent, with "The record makes sound for FLAC songs only -
  this one moves silently." over the foot of the turntable until the next song.
- **12 Still coming in.** A song never played before (not downloaded), turned while it's still coming
  in: it has its sound, and Debug's **Window from** says "deadwax - the song is still coming in".
  Played again later: "The copy kept on this phone".
- **13 Offline.** A downloaded album, in Airplane mode: the record has its sound, and **Window from**
  says "This phone's download".
- **14 Hi-res.** A 96 kHz album: let go at a playing record's own speed - the record's sound and the
  song are the same loudness and tone across the handover. The same with Normalization on.
- **15 Interruptions.** While holding the record, have Siri speak, or take a call: the record's sound
  stops, nothing sticks, and the song doesn't start into the call. Take AirPods out mid-turn - while
  holding the record, and just after letting go of it: no sound from the speaker, the record comes to
  rest and the song stays paused until you play it.
- **16 Going Home.** Flick the record and go Home while it coasts: the sound stops at once. Come back:
  the song is where the record was going.
- **17 AirPlay.** AirPlay to a speaker: turning the record is silent, with the AirPlay line.
- **18 VoiceOver.** The look button, then the record ("The record: a tap pauses the song"), then the
  arm ("Tonearm: position in the song", "2:31 of 7:05"; swiping up and down moves 5 seconds), in that
  order.
- **19 Reduce Motion.** On: the record doesn't turn by itself; a let-go goes straight on - no coast,
  and no gap before the song; a pause is instant. The hand still has its sound.
- **20 The largest text.** The time line stays on one line; a long press on the look button shows its
  large version.
- **21 The lock screen after a wind-down.** With the wind-down on, tap the record to pause and lock the
  phone straight away: within two seconds the lock screen shows the song paused. Press the AirPods'
  stem (or the lock screen's play): it plays. Unlock with the turntable showing and pause with the
  AirPods' stem: the platter runs down silently; lock the phone then, and the lock screen shows the
  song paused. Then the same with the wind-down off.
- **22 Debug.** Debug > Turntable after a few turns: every row has a value, and **Delay behind the
  hand** names more on Bluetooth earbuds than on the speaker.
- **23 Against Safari.** The same song on the turntable in Safari (at deadwax's address) and in the
  app. Someone else hands you the phone with one or the other open, ten times; eyes closed, take the
  record, scratch it, flick it and let it hand back, then say which. Tell me how many you got right,
  and anything that sounded different, and in which. Then record 20 seconds in each (Debug > **Record
  20 s**, the same song and a similar motion) and send both files.
- **24 A whole album.** Leave the turntable showing for a whole album: no warmer than the cover, and
  the battery about the same - a little more, as the record's engine runs beside the song's while it
  plays.

### The speed's checks (app 0.7)

These come with the build that adds [the speed fader](#the-speed). Earbuds or the speaker unless a
check says; the numbers carry on from the turntable's.

- **25 The fader.** On the turntable, drag the knob up: the song speeds up and its pitch rises, the
  readout says `1.25x` in purple, and the record turns faster. Back near the mark it snaps to exactly
  1x with one small tick under your thumb, and the mark goes green. The knob takes a thumb a little to
  either side of it - just past the turntable's right edge too - and at a song's start, the arm's
  handle beside it takes the arm.
- **26 The readout.** Off 1x, tap the readout: straight back to 1x.
- **27 The cover.** Off 1x, switch to the cover: `1.25x` between AirPlay and Up Next, nothing in that
  row moved; tap it - 1x, and it's gone. The mini player shows nothing. (Since R3 the chip sits just
  above the bottom row, over the gap between AirPlay and Info, clear of every button: check 536.)
- **28 1x as before.** At 1x everything sounds as it did before the fader existed: Test sounds 9 and
  10 unbroken.
- **29 At 2x and 0.5x.** Test sounds 9 and 10 still unbroken at each; lock the phone - the lock
  screen's clock moves at the speed.
- **30 The record at speed.** At 1.5x, take hold of the record and let go: it comes back to 1.5x
  (50 rpm), and the song carries on at 1.5x.
- **31 Through the mark.** While a song plays, drag the fader slowly up through 1x and back down
  through it, several times: no click or jump at the mark either way. Then let go at the mark: one
  short gap (a few milliseconds), then the song exactly as before the fader existed. The first move
  off 1x has a short gap too.
- **32 No flicker.** Watch play/pause under the record while you move the fader off 1x and let go at
  1x, a few times: it stays a pause button - no spinner, no flash of play. Then lock the phone at
  1.25x: the lock screen shows the song playing, its clock at the speed. Open Control Center while
  it plays at 1.25x: it agrees with Now Playing's clock when you close it.
- **33 Plays at 2x.** At 2x, play a song of four minutes or more to just past its half, then skip:
  it counts as played (its play count in Navidrome, or Last.fm) - about a minute of the clock for a
  four-minute song. At 1x, the same minute doesn't count.
- **34 The tick.** Drag slowly back and forth across the mark: one tick each time you come into it,
  none as you leave it. A tap on the readout, the cover's `1.25x`, and VoiceOver's swipes give none.
- **35 Kept.** Set 1.25x, close the app from the app switcher and open it again: still 1.25x, from the
  first note - the readout and the cover say so. Back at 1x the same way: 1x.
- **36 One finger at a time.** Hold the record and put another finger on the fader: nothing moves.
  Hold the fader's knob and tap the record: no pause. Close Now Playing while holding the fader: the
  speed stays where your finger had it.
- **37 VoiceOver.** After the arm: the fader ("Speed", "normal speed"; a swipe up says "1.01 times"),
  then the readout ("Speed 1.01x: back to normal speed"; a double-tap goes back to 1x, and it then
  says "Speed: normal", dimmed). On the cover off 1x, the chip: "1.25x, 1.25 times the song's speed:
  back to normal speed".
- **38 The largest text.** At an accessibility text size: the readout's words stay inside its corner,
  and a long press on it shows `1.25x` large. On the cover, off 1x, there's no chip: the **•••**
  menu's first line is "Speed 1.25x - Back to Normal Speed", and it goes back to 1x.

### Play history's checks (app 0.8)

These come with the build that adds [what you've played](#what-youve-played). Earbuds or the speaker;
the numbers carry on from the speed's. The web app is deadwax's own page (`/player/`) in Safari or on
the Mac, signed in as you.

- **39 One list.** Play a few songs on the phone, skipping one after a second or two. Open Up Next and
  scroll up past the song playing: every song you started, the skipped one too, newest nearest the
  song playing, with no headings, dates or times - and nothing twice. Open the web app's Up Next: the
  same songs, in the same order.
- **40 Both ways.** Play two songs in the web app, then open Up Next on the phone: they're there,
  above what the phone played before them. With Up Next open on the phone, play a song in the web app,
  go to the Home Screen and back: it comes in.
- **41 Further back.** With more than a hundred songs played, scroll up slowly to the top: a spinner
  over the top of the list, then the older songs above - and the row you were looking at stays where it
  was, with no jump. Keep going: page after page, until the oldest.
- **42 Play one again.** Tap a song far up the list: it plays now, the row stays under your finger,
  and Up Next goes on after it as it was. With VoiceOver: the row says "…, play again", a double tap
  says "Playing …", and the focus stays on the row.
- **43 Not new songs.** Up Next draws a song started again straight after itself as one row, so this
  one is counted in Debug. Turn on Airplane Mode and play a downloaded album, with Settings > This Phone > Debug >
  Downloads' **Starts waiting to be sent** a look away: it goes up by one as each song starts. While
  one plays: pause and play, drag the arm on the turntable, take hold of the record and let go, move
  the speed fader off 1x and back, and lock the phone for a minute - the count doesn't move. Next: up
  by one. Airplane Mode off: it goes to 0.
- **44 Picked up.** Play a downloaded album, pause it in the middle of a song, and close the app (swipe
  it away). Turn on Airplane Mode and open it: the song is back, paused. Note **Starts waiting to be
  sent**, press play, look again: the same - the song carries on its play rather than starting a new
  one. Next: up by one. Airplane Mode off afterwards.
- **45 Offline.** Turn on Airplane Mode and play three downloaded songs: each shows in Up Next as it
  starts, and Settings > This Phone > Debug > Downloads counts them under **Starts waiting to be sent**. Close the app
  (swipe it away), open it again still offline: Up Next still has them, and what you played before
  (the newest 100). Turn Airplane Mode off: the count goes to 0, and the web app's Up Next has the
  three, in order, before the plays they made counted in Navidrome.
- **46 A long time away.** Days offline with the phone, playing as you do: back in reach, every song
  arrives in the web app's Up Next (Debug's events say "starts sent" with how many).
- **47 Can't load.** Scroll up to the top with WireGuard off on mobile data (and nothing much kept):
  "Couldn't load the songs you played before." at the top, with **Try Again**; WireGuard on, Try Again:
  the older songs come, and the line goes.
- **48 Someone else.** With logins on, sign out and sign in as someone else: none of the first
  person's songs in Up Next, nor sent as theirs.
- **49 Back in reach.** Turn on Airplane Mode and open Up Next: the songs the phone kept, and no
  "Couldn't load" line at the top. Play a song in the web app on the Mac, then, with Up Next still open
  on the phone, turn Airplane Mode off: the web app's song comes in without closing Up Next. Scrolling
  up then goes on loading older songs as before.

### Your library's first checks (L0a-L0g)

These came with the build that added [Debug's Your library](#debug), the first part of downloading
your library by itself, when nothing downloaded yet. Settings > This Phone > Debug > **Your Library**, with **Follow
your library** on - in the build after it, that switch is Settings > Downloads' **Download your library**,
which downloads too (see [the next checks](#your-librarys-checks-50-63)). The web app is
deadwax's own page (`/player/`) in Safari or on the Mac, signed in as you.

- **L0a The first read.** At home on Wi-Fi, turn **Follow your library** on and keep the app in front
  (Auto-Lock off helps): **Albums** says how many your library has - the same as the web app's
  Library - and **Songs read** climbs to all of them. When it's done, **First read** says how long it
  took and the time per album: please send me both. (The time counts from the first list to the last
  album read, so the app going to the background in between makes it longer; if it closes, First read
  never shows - turn the switch off and on to start again.) If you can, once more over WireGuard away
  from home: turn the switch off and on, and send that time too. It decides whether deadwax needs a
  route that reads 50 albums at a time.
- **L0b A star elsewhere.** Add an album in the web app (or star one in Amperfy). Wait a minute after
  Debug's last check, go to the Home Screen and back to the app: within seconds **Albums** is one more,
  and **Songs read** catches up.
- **L0c Removed elsewhere.** Remove an album from your library in the web app. Back in the app a
  minute later, or with **Check Now**: **Missing** says 1. Ten minutes or more later, **Check Now**:
  Albums is one fewer, Missing is None, and the Downloads events have "library byHand: ... 1 removed".
- **L0d Unchanged.** **Check Now** twice, with nothing played in between: the second's **Last check**
  says "unchanged (304)". (A song played in between makes it a 200: the list carries when you last
  played each album.)
- **L0e Removed here.** **Remove from My Library** on an album's page in the app, then back to Debug:
  Albums is already one fewer - no ten minutes.
- **L0f Would fit.** Note the "… fit in 20 GB" line; set Settings > Downloads' **Storage limit** to 5 GB:
  the line says fewer fit in 5 GB. Back to 20 GB: as before.
- **L0g Nothing else moved.** Settings > Downloads is as it was, nothing is downloading that you didn't ask
  for, and Debug's Downloads counts haven't moved.

### Your library's checks (50-63)

These come with the builds that download your library by itself (54 and 61-63 with app 0.9). Debug's own switch is
gone: **Settings > Downloads > Download your library** does what it did, and downloads too, so L0a-L0f above now run
with it (L0g no longer holds: things download). Note what you see for each; the Downloads events in Settings > This
phone > Debug have a "library" line for everything it asks for and lets go, and why.

- **50 Overnight.** At home on Wi-Fi, turn on Download your library with the phone on charge, open the app, then lock
  the phone: in the morning your library is downloaded - or as much as fits, said in numbers in Settings > Downloads.
  Note the time it took, and the size, and what Settings > This Phone > Debug > Your Library > In the background
  lists. (If little came, try once more with the app open and Auto-Lock off: that tells iOS's background apart from
  the app's.)
- **51 A star elsewhere.** Add an album in the web app (or star one in Amperfy): within 15 minutes of
  the app being open, or straight away when you come back to it, it starts downloading.
- **52 An unstar.** Remove an album from your library in the web app: it stays on the phone at the
  first check that misses it, and goes at the next check ten minutes or more later (pull down on Settings >
  Downloads to check now). Try it once more with an album you'd also downloaded a song of yourself:
  that song stays.
- **53 Add and Remove here.** **Add to My Library** on an album's page: it starts downloading within
  seconds (if it fits). **Remove from My Library** on one it downloaded: the line under the button says
  "Its download goes from this phone too.", and it goes within seconds.
- **54 Only while charging.** Turn it on (Settings > Downloads, under the line of what fits) and unplug the
  phone while your library is downloading: what was downloading stops, and your library's albums say
  "Waiting for the phone to charge" - Downloading's row, and an album's download menu. Download an
  album yourself meanwhile: it doesn't wait. Plug the phone in: your library carries on, from where it
  stopped, one album at a time (Debug's **Albums out** says 1).
- **55 The limit lowered.** With your library filling 20 GB, set Storage limit to 10 GB: the albums at
  the bottom go, whole, and nothing you downloaded yourself; the line says what fits now, in amber.
  Back to 20 GB: they come back.
- **56 A hand download on a full phone.** With your library filling the limit, download another album
  yourself: it downloads, and an album at the bottom of your library makes way.
- **57 Remove Download on a library album.** It goes, and doesn't come back at the next check (pull
  down); its page says "You removed this download - your library leaves it off this phone." Tap its
  arrow: it comes back, as yours.
- **58 The first ask.** On a phone that has never been asked (or after deleting and reinstalling the
  app): the card at the top of the Library. Not Now puts it away for good; next time, try Turn On.
- **59 Remove All** with it on: the question says Download your library is turned off too; afterwards
  nothing downloads again, and Settings > Downloads shows it off.
- **60 An empty list.** Only if it can be arranged safely - unstar everything on a test account, or
  stop Navidrome's music folder from mounting: nothing goes from the phone, and Settings > Downloads asks.
  Keep Them keeps them, and the question goes. If you try Remove: still nothing goes at once, and the
  albums go only if a check ten minutes or more later says the same.

- **61 In the background.** Add an album in the web app on the Mac, and leave the phone locked and not
  playing for an hour (the app not swiped away): note whether it came down without opening the app.
  iOS decides when, and may not at all - Settings > This Phone > Debug > Your Library > In the background says whether
  iOS ran the app, when, and what came of it. Please send me those lines either way.
- **62 Unplugged overnight.** With Only while charging on, start a big library downloading on the
  charger, note how many albums are on the phone (Settings > Downloads > Downloaded), then unplug the phone
  and lock it. In the morning: at most one album more than when you unplugged, and the rest say
  "Waiting for the phone to charge". Then plug it in overnight with the app closed: note in the morning
  whether it carried on by itself (In the background has a **Charger** line if iOS ran it).
- **63 VoiceOver and the largest text.** With VoiceOver on, and again at the largest text size
  (the iPhone's Settings > Accessibility > Display & Text Size > Larger Text): Settings > Downloads' Your library section
  - each switch read as one, with its note as the hint, the line of what fits as one - the Library's
  card, and Downloading's row for your library. Nothing cut off or overlapping.

### Playlists' checks (64-69)

These come with the build that adds playlists (still app 0.9). Have a playlist or two in the web app
first - one with songs from several albums - and, if you can, one someone else shares with you.

- **64 Your playlists.** Library > Playlists: the same playlists as the web app's Playlists, under Yours
  and Shared with you, and From files folded (if you have any). Does each row say what the web app's
  row says? Note whether the covers show, at the rows' size and at the top of a playlist's page.
- **65 Playing one.** Open a playlist of songs from several albums: Play plays it in order; Shuffle in a
  random order; a song's tap from that song. Each song shows its own album's cover in the mini player,
  Now Playing and on the lock screen. Info > About on a song names its own album and year, and says
  "Track 5" alone - no "of 12", and no disc line. Then, while it plays, open a dozen album pages or more
  from the Library, and skip to the playlist's last songs: Info still names each one's album and year.
- **66 Normalization.** With Normalization on Automatic, play a playlist: Info > About > Sound >
  Normalization says "Song volume matching, ..." for each song, never "Album volume matching".
- **67 Add to Queue from a playlist** (Play Next until 16 Nov). A song's •••: Add to Queue queues that song;
  the ••• at the top queues the whole playlist. Go to album from Now Playing opens the song's own album, whole.
- **68 Changed elsewhere.** Add a song to a playlist in the web app or Amperfy; back on the phone, go
  back to Playlists and open the playlist again: it has the song. Delete a playlist in the web app with
  its page open on the phone, then pull down on it (since check 286, ••• > Refresh: a pull shuffles): it says it
  isn't on Navidrome any more.
- **69 Offline.** Download a song of a playlist (its •••), then turn on Airplane Mode with the playlist
  open: only that song is bright, and Play plays it. Go back to the Library (it may open on Downloaded):
  Playlists is there, and that playlist opens; one you haven't opened, or with nothing on the phone, is
  dimmed. Also: a playlist of a
  few hundred songs - does it scroll smoothly? And with VoiceOver, is each row read as one?

### Playlists' changes' checks (70-76)

These come with the build that adds Add to a playlist, New, Edit and Delete (still app 0.9). Have the
web app open beside the phone, and Amperfy if you use it. Make a test playlist for these: 75 deletes
one.

- **70 Make one.** Library > Playlists > **+**: a name, **Create** - its page opens, empty, saying how
  to add songs. Then it's in the web app's Playlists, and Amperfy's, under the same name.
- **71 Add to a playlist.** From an album's •••, a song's on an album page, a song's and the top one
  on a playlist's page, and Now Playing's •••: **Add to a Playlist…** opens your playlists - does it
  say what you're adding, with the one changed last at the top? Tap one: it closes and says "Added 11
  songs to …". Then **New Playlist…** in it: a name, Create - "Made … with …". In the web app, the songs
  are there, in that order. Then, ideally with the server slow: tap a playlist, close the picker while
  it says Adding…, open it again (or Now Playing's) and tap the same one - is it still Adding…, and
  are the songs in the playlist only once?
- **72 Already in it.** Add the same album to the same playlist again: "These 11 songs are all in …
  already." - try Add them again, then remove the copies in Edit. Add an album with one song of it in
  the playlist: "1 of these 11 songs is in … already." - Skip that one adds the other 10. One song
  that's there: "… is in … already." Does each button do what it says?
- **73 Edit.** On a playlist of yours: Edit - rename it, change the description, turn on Shared with
  everyone, drag a song, take one out with its red minus (does one tap do it?), Done. It says Saving…,
  then shows it saved; the web app agrees, and Amperfy after a refresh. Clear the name: "A playlist
  needs a name." and Done dimmed. Change something and Cancel: it asks "Discard your changes?". Do the
  fields take typing, and the switch a tap, while the songs can be dragged? Type past 200 letters in
  the name, and paste a long line into it: it stops at 200. Tap the Library tab while editing: it stays
  on the playlist. Make Done fail (Airplane Mode just after tapping it): does the page go to why?
- **74 Changed elsewhere.** Tap Edit on the phone, add a song to that playlist in the web app, then
  change something on the phone and tap Done: it says the playlist changed in another app and your
  changes weren't saved, and shows it with the web app's song.
- **75 Delete.** Edit > Delete playlist: the question, then Delete playlist. Back on Playlists, "Deleted
  …", and it's gone from the web app and Amperfy. Then New playlist twice quickly: **+**, a name, Create,
  swipe the sheet away at once, **+** again - the second sheet stays, with what you type in it.
- **76 Only yours, and offline.** A playlist shared with you, or one from a file: no Edit, and Add to
  a playlist… never lists it. In Airplane Mode: no Add to a playlist… in the ••• menus or Now
  Playing's, and **+** and Edit dimmed. With VoiceOver in Edit: each song's actions (Move up, Move
  down, Remove), and what's said ("Roads: 3 of 12", "Roads removed").

### Downloaded playlists' checks (77-84)

These come with the build that downloads a playlist (still app 0.9). Use a test playlist of a dozen
songs from a few albums, on Wi-Fi, with the web app open beside the phone.

- **77 Download one and play it offline** (the phase's). On its page, tap the arrow beside the •••: it
  becomes a ring, the page says "Downloading - 4 of 12 songs" as they come, and Settings > Downloads has its
  row ("3 of 12 songs to go") with a bar. Once all are here: "This playlist is downloaded - it plays with
  no connection." Then Airplane Mode, force-quit the app and open it again: in the Library (it may open
  on Downloaded), Downloaded has **Downloaded Playlists** with its count; the playlist opens, every song
  is bright, and Play, Shuffle and a song's tap play it - across albums, each with its own cover. Library
  > Playlists, still in Airplane Mode: it's listed, bright.
- **78 Kept in step.** Add a song to it in the web app, then open it on the phone: the song comes (the
  ring, then here). Take a song out in the web app and open it again at once: the song has left the
  page, but it's still on the phone - the song count under Storage in Settings > Downloads hasn't dropped;
  ten minutes or more later (open it again, or leave the app open) it's gone from the phone. Take a song
  out with **Edit** on the phone, Done: it's gone from the phone at once.
- **79 What stays.** Download a song of the playlist by hand first (its •••), and an album one of its
  songs is on. Download the playlist; then a song only the playlist brought: its ••• says "Downloaded
  with …" and has no Remove Download. **Remove Download** on the playlist (the mark, or its •••): the song
  you downloaded yourself and the album's songs stay; the rest go. With Download your library on and an
  album of your library in the playlist, turn the switch off: the playlist's songs stay.
- **80 Where it is.** Library > Downloaded > **Downloaded Playlists**: the playlist, by name. Settings >
  Downloads > Downloaded: the playlist first, "12 songs · 412 MB", its songs not under an album row of
  their own; tap it for its page; swipe it to Remove. **Remove All Downloads**: does the question say the
  downloaded playlists go too and stay in your playlists? Afterwards, Downloaded playlists is empty and
  the playlist is still in the web app.
- **81 Deleted.** Delete a downloaded playlist with Edit > Delete playlist: its songs go from the phone
  at once (those you downloaded yourself stay). Delete another in the web app: on the phone it stays,
  playable, for ten minutes or more, then goes with the app's next look.
- **82 Room.** Set the storage limit below what's on the phone plus the playlist, and download it: the
  whole playlist waits ("Waiting for room - the storage limit is reached"), none of it half-fetched;
  raise the limit and it comes. Then, the limit low again: download a big song of another playlist by
  hand, and while it's still coming download that playlist - the song finishes, and the rest of the
  playlist waits for room.
- **83 VoiceOver.** The arrow reads "Download"; while it downloads, its value says how far; downloaded,
  the mark opens its menu with what it is and Remove Download. A Downloading row reads as one ("Late
  night, 3 of 12 songs to go, 75 percent").
- **84 Smart playlists** (deadwax 2.1.21 or later says which playlists are smart). Open a
  smart playlist: no arrow beside the •••, nothing to download in the •••, and under its count "Smart
  playlists are worked out again each time, so this one plays only while deadwax can be reached." An
  .m3u playlist still has its arrow. If you downloaded a smart playlist on an earlier build: it's still
  on the phone, its line says it stays as it was when you made it, and Remove Download takes it off.

### Going back's checks (85-91)

These come with the build that learns going back in Up Next (still app 0.9), and want deadwax 2.1.18 or
later. Use an album of a dozen songs, headphones on, with the web app open beside the phone.

- **85 A song you played, tapped.** Play the album from song 1 to song 5 (Next is fine), then add two songs
  from another album with Add to Queue. Open Up Next and tap song 2 above the song playing: it plays at once,
  from its start, with no gap you wouldn't hear at a Previous. Does the row you tapped stay under your
  finger, now as the song playing? Under it: 3, 4, 5, the two songs you added, then 6 on - and nothing
  above it but song 1. Next, Next, Next: 3, 4, then 5 from its start; Next again: the first song you
  added. Previous from song 2 plays song 1.
- **86 Repeat.** Repeat One on song 3 until it has played three times, Repeat off, then Next: tap song 3
  above - it plays once, then 4 (its repeats went: a row plays once), and it starts cleanly. Now Repeat
  All: play past the album's end into the second time round, to its song 3, and tap the first time
  round's song 11 above: Up Next lists 12, then the second time round's 1, 2 and 3 as one list, then the
  rest. Turn Shuffle on: 12 stays first (the first round's), then 1, 2 and 3 of the second round in some
  order, then the rest - does the second round ever start with 12? Shuffle off: 12, 1, 2, 3, 4...
- **87 From before the album.** Play another album first for a song or two, then this one. In Up Next,
  scroll above to the other album's songs and tap the first of them: it plays at once; below it the
  other album's songs after it, then this album's songs as played, then the song that was playing,
  then the rest. Nothing above it (Previous starts it again). Is each tapped song drawn only once - below,
  never above as well? Let them play: each shows above again as it plays, here and in the web app's Up
  Next.
- **88 Locked.** Go back to a song with the phone about to lock, lock it: does it keep playing, and does
  the lock screen show the song you went back to? Do Next and Previous there follow Up Next's new order?
- **89 Picked up.** After going back, force-quit the app and open it again: paused at the song you went
  back to, with the songs moved back down still under it in the same order. Open the web app (reloaded,
  2.1.18 or later): it picks the queue up the same. Go back there, then open the phone: the same again.
- **90 Offline.** In Airplane Mode with the album downloaded, go back to a song: it plays. A song above
  that isn't on the phone is dimmed and a tap does nothing.
- **91 VoiceOver.** Tap a song above the song playing with VoiceOver on: it says "Playing" and the title,
  and VoiceOver is on the song that plays next (Done, at the end of the queue).

### The Library's switch's checks (92-101)

These come with the build that adds the Library's switch, its pull to shuffle and the web app's Play
button (still app 0.9). Earlier checks' "Library > Playlists" is now the switch's Playlists page, and
"Downloaded" is in the Library's •••.

- **92 The switch.** The Library opens on Albums, with nothing above the albums but their count, and
  Albums | Playlists at the top. Swipe left: Playlists - the switch, the buttons and Find follow as the page
  settles; swipe halfway and let go: it springs back, and nothing else changes. Tap Albums: back. Go to
  Settings and back: the same page. Scroll a long way down and tap the Library tab: the page goes to its top.
  Force-quit and open: Albums. Scrolling up and down never swipes to the other page.
- **93 Edit order.** ••• > Edit order: drag Playlists above Albums, Done. The switch reads Playlists |
  Albums at once; force-quit and open: the Library opens on Playlists. (Put it back as you like it.)
- **94 The •••.** Downloaded opens what's on the phone - with the card asking whether to keep your library
  on this phone at its top, once, if you never answered it. All music opens All albums (with a library
  of your own). Make a playlist in the web app, then ••• > Refresh: it's on Playlists. Shuffle plays your
  library shuffled.
- **95 Pull to shuffle.** On Albums, pull down slowly: the ring fills and the mark grows and turns, "Pull
  to shuffle". At the line: a tick, the purple disc, "Release to shuffle". Push back up a little: the
  ring again, no tick; down again: another tick. Let go armed: "Shuffling", and your library plays - the
  mini player shows a song from anywhere in it. Let go before the line: nothing plays. The same on
  Playlists. A fast fling up to the top shows nothing. Pull to the purple disc, then pull down
  Notification Center (or ask Siri, or take a call) before letting go: nothing plays. Does the graphic sit
  in the gap the pull opens, at your text size? Does the music start the moment you let go?
- **96 Past the first 200** (the phase's). With the shuffle playing, press Next 160 times or so (or let it
  play an evening): Up Next keeps going, never ending at 200. With Repeat off it ends only once every song
  of your library has played; with Repeat All, at the end a new order begins with a different song. Lock
  the phone mid-shuffle for an hour: does it keep going?
- **97 Started over.** Shuffle, then restart the deadwax container (or leave the phone a day) and press Next past
  150: "Your shuffle started over - deadwax no longer had its order", once, and the music carries on.
- **98 Offline.** Airplane Mode: the Library's Albums page is Downloaded, under the same switch; ••• >
  Shuffle downloads, and a pull ("Release to shuffle your downloads"), play only songs on the phone -
  every one of them in time. ••• > Your albums is the way back. With nothing downloaded: no Shuffle in the
  •••, and the pull says "Nothing on this phone to shuffle".
- **99 The Play button.** An album's page and a playlist's: Play is the web app's purple, its white
  triangle and word plainly readable; Shuffle beside it the web app's grey, the same height and corners.
  Pressed, Play darkens, its word staying white, and Shuffle's shading turns over, as the web app's do. The
  other purple buttons - Add to my library, the EQ's Use for, Create in the
  picker, Sign In, Try Again - the same purple. Does it look like the web app's Play on your screen?
- **100 Find on Playlists.** On Playlists, type part of a playlist's name: only the playlists that hold
  it; nonsense: "No playlists match “…”." Back on Albums, Find holds the albums' own words.
- **101 VoiceOver and Reduce Motion.** VoiceOver reads the switch as the Library's pages, Albums and
  Playlists; the ••• as "More for the Library", with Shuffle first. With Reduce Motion on (Settings >
  Accessibility > Motion), the pull's mark doesn't grow or turn, the states change at once, and a tap on
  the switch moves the page without sliding.

### Artists' checks (102-111)

**Not done yet.** These come with the build that adds Artists (still app 0.9). Since it, the Albums page's
order and Grid or list are in the Library's •••, and All music is a submenu: ••• > All music > All albums.

- **102 The page.** The switch reads Albums | Playlists | Artists - Artists added at the end of an order
  you'd arranged before. Swipe to Artists: every artist of your albums with "2 albums" under each, in
  letter headers, the index down the edge once there are 50 or more - the web app's Library > Artists, the
  same artists and counts. Does each round picture show the artist? Tap the Library tab: back to the top.
- **103 The •••, three pages.** On Albums: Album order (showing the one chosen) and Show as list; choose
  Title, then Show as list - the albums follow, and back. On Artists: Artist order, Most albums - most first,
  no headers, no index; back to Name. On Playlists: neither, and the + beside the •••. Force-quit and open:
  both orders and the list are as you left them. At the largest text size, does the bar fit the switch, +
  and •••?
- **104 All music.** ••• > All music: All albums and All artists. All artists: every artist of the
  collection, "12 albums in the collection" under each - the collection's count, which can be more than
  your artists' row says. Pull down: it refreshes, no shuffle. With logins off: no All music, and the
  Artists page is every artist, the count alone under each ("12 albums").
- **105 Find.** On Artists, type part of a name ("bj" for Björk, "beat" for The Beatles): only the artists
  whose name holds it, "3 of 120 artists"; nonsense: "No artists match “…”." Back on Albums and
  Playlists, Find holds their own words.
- **106 An artist's page.** Open an artist with several albums: the round picture, the name, Play and
  Shuffle dimmed for a moment under "Getting the songs of the 3 albums you have…" ("in the collection" with
  logins on), then "Plays the 3 albums you have". Their albums are newest first, the undated last, each
  "1994 · in your library" with a green tick - or "in the collection", no tick, for one that isn't in your
  library. Tap one: its page. Back: the page as it was, nothing fetched again. Go back to the list and
  open them again: their albums at once, and "Getting the songs…" or "Plays…" at once under Play - never
  "None of their albums are here to play." while their albums are listed.
- **107 Play and Shuffle.** Play: the newest album from its first song, then the next album, and so on -
  Up Next lists them in the page's order. Shuffle: songs from every album, in no order, with Shuffle on.
  Does the music start the moment you tap, both times? With Normalization on Automatic, Info says Play's
  songs are levelled as an album, Shuffle's as songs.
- **108 The album's artist.** On an album's page the artist is purple: tap it - their page. An album from
  Up Next or Now Playing's Go to the album: the same. Does the name ever flash from grey to purple as the
  page loads? In Airplane Mode, Now Playing's Go to the album for a song that isn't downloaded: the name
  grey, not a purple one that can't be tapped.
- **109 Cut off.** Open an artist with many albums and turn on Airplane Mode before the line says
  "Plays…": "Only downloaded albums play until deadwax is back.", the albums not on the phone dimmed.
  Airplane Mode off: in a moment, "Plays the 5 albums you have" - the albums that didn't come are asked
  for again by themselves. (Should one still not come, the line says "Plays 4 of the 5 albums you have -
  the rest didn't load", with Try Again under it.)
- **110 Offline.** Airplane Mode: the Artists page lists as before, an artist with nothing downloaded
  dimmed. Force-quit and open in Airplane Mode: the artists of your downloaded albums, under "Only the
  artists of downloaded albums show until deadwax is back." Open one: their downloaded albums, Play and
  Shuffle playing only those songs, "Only downloaded albums play until deadwax is back." An artist with a
  downloaded album made with someone else ("A & B") and more of their own is listed by their own name.
- **111 VoiceOver.** The switch reads Albums, Playlists and Artists; an artist's row "Portishead, 2
  albums"; an album row on their page "Dummy, 1994 · in your library"; the ••• has Album order and Show as
  list on Albums, Artist order on Artists.

### Songs' checks (112-120)

**Not done yet.** These come with the build that adds Songs and All songs' Shuffle - **app 0.10 (10)**,
the end of Phase 4. Check 113 on wants a few hundred songs or more; 117 wants logins off, or the
break-glass `deadwax` sign-in.

- **112 The version.** install.sh says "Installed deadwax 0.10 (10), runs until …", and Settings > About reads
  0.10 (10). The Library opens as before: the order you'd arranged, the page you were on.
- **113 All songs.** With logins on, the switch is still Albums | Playlists | Artists, and Edit order lists
  those three. ••• > All music: All albums, All artists, All songs. All songs: every song, each with its
  cover, title and "artist · album", in the web app's Library > All songs order. Scroll a long way, fast:
  more songs come before you reach the end, never stopping at 100 or 200. At the very end, "12480 songs"
  (your count) at the top - the web app's number.
- **114 A row.** Tap a song: its album's page. Back: All songs where you left it, nothing fetched again.
  A song's •••: Add to Queue - Up Next has it next, with nothing added before it; Add to a playlist… adds it;
  Download downloads it. Does the music start from Add to Queue with nothing playing?
- **115 Find.** On All songs, type "roads": the songs Navidrome finds for it, by title, artist or album -
  songs further down the list than you've scrolled among them. Type a word quickly: one list, not one a
  letter. Clear Find: every song again, from the top - a spinner first, never "No songs yet.". Nonsense:
  "No songs match “…”."; type on from it: the line keeps naming what was searched until the new words are.
- **116 All songs' Shuffle.** Open All songs: Shuffle at its top ("Getting Ready…" for a moment the first
  time). Tap it: the collection shuffled - songs of albums not in your library among them - starting the
  moment you tap. Press Next 160 times or so: it keeps going past 200. Then ••• > Shuffle on the Library:
  only your library's songs. Pull down on All songs: it refreshes, no shuffle - the spinner staying until
  the songs are back.
- **117 Songs as a page** (logins off, or the break-glass `deadwax`). The switch reads Albums | Playlists |
  Artists | Songs - Songs at the end of an order you'd arranged before. Swipe to Songs: every song. Pull
  down: the collection shuffles, as on the other pages. The ••• has no order or layout on Songs; Refresh
  fetches it again from the top. Edit order lists four: drag Songs first, Done, force-quit and open - the
  Library opens on Songs. Sign in with logins on again: no Songs page, the others in your order, and the
  Library on the first of them.
- **118 Find on the Songs page.** Type part of a title: Navidrome's songs for it; switch to Albums and back:
  each page keeps its own words, and Songs' list is still the found one.
- **119 Offline.** With All songs scrolled some way, turn on Airplane Mode: the songs stay, those not
  downloaded dimmed (a tap does nothing); scrolling to the end fetches no more and shows no spinner.
  Shuffle reads "Shuffle Downloads" and plays only songs on the phone. The Library's ••• has no All
  music offline, so for the empty page use logins off (117's): force-quit, open in Airplane Mode and
  swipe to Songs - "Songs show here once deadwax is back." And at the very end of what All songs has
  fetched, turn on Airplane Mode, wait, and turn it off without scrolling: more songs come.
- **120 VoiceOver.** A row reads "Roads, Portishead · Dummy, opens its album" (a song with no album, its
  title and line alone), its ••• "More for Roads", and a dimmed one adds "Not on this phone". All songs'
  Shuffle reads "Shuffle". With logins off the switch reads Albums, Playlists, Artists and Songs.

### Search's checks (121-129)

**Not done yet.** These come with the build that adds Search's first half - your library's (still app
0.10). Check 126 wants logins on and a library of your own; the rest work either way. The web app's Search
is the one to compare with: it should give the same lists.

- **121 The tab.** The tabs read Library | Search | You (Settings now). Search shows the field and "Search your
  library." (with logins on and a library of your own, "Search your library and the collection."). Open an
  album from a list, then tap Search: back to the list; tap it again at the list: its top.
- **122 A song you have.** Type "roads" (or a song of yours): Top results and Songs list it, with ▶ after
  it. Tap it: it plays from that song, its album's songs after it in Up Next - in the tap, no wait. A song
  further down Songs (See all) with no ▶: its album's page opens.
- **123 Top results, as the web's.** Type the same three searches in the web app's Search and on the phone -
  "portishead", "roads", "glory box" (or your own artist, song and album): Top results are the same three,
  in the same order, and each section the same rows (the phone shows 2 artists, 3 albums and 3 songs, as
  the web app does on a phone).
- **124 Album and artist.** "dummy portishead" and "portishead dummy": Dummy first. Tap an album: its page.
  Tap an artist: theirs. Back: the list as you left it, the words still in the field.
- **125 The chips.** Albums: every album found (up to 50), More from your library when there are more; All:
  the list as it was. See all under Songs: the Songs chip, every song found.
- **126 Whose** (logins on, a library of your own). A song of an album you haven't added says "in the
  collection", after your own in its section; your own, "in your library". Add an album to your library in
  the web app, then search it on the phone: "in your library".
- **127 Typing fast.** Type "portishead" quickly, then delete back to "port" and on to "portis": one list
  at a time, never a row jumping under your finger while you watch. Clear the field: the hint again.
- **128 Offline.** With a list drawn, turn on Airplane Mode: the list stays, the songs not downloaded
  dimmed (a tap does nothing), a downloaded one plays. Type new words: "Search works once deadwax is back."
  Turn Airplane Mode off: the new words are searched.
- **129 VoiceOver.** A song's row reads its title, its line ("Song · Portishead · Dummy · in your library"
  in Top results), and "plays it from its album" (or "opens its album"); the list found is announced ("In
  your library: 1 artist, 2 albums, 11 songs."); a chip as it's chosen ("Showing albums.").

### Search's checks, slice 2 (130-143)

**Not done yet.** These come with the build that adds MusicBrainz's albums to Search, and the album you don't
have (still app 0.10). Check 137 wants deadwax 2.1.24 or later (`:experimental` for now) and then 2.1.23; the
rest work on either. As with 121-129, the web app's Search is the one to compare with.

- **130 The hint.** Search shows "Search your library and albums you don't have yet." (with logins on and a
  library of your own, "Search your library, the collection, and albums nobody has yet.").
- **131 An album you don't have** (the plan's second check). Type an album you don't have, with its artist:
  a moment after you stop typing it's in Albums, after yours, with its cover, its artist and year. Tap it: its
  page opens - the cover, the title and artist, "1994 · Album · not in your library" (its own year), Pressing,
  and the tracklist. Back: the list as you left it.
- **132 Pressings.** On that page tap **Pressing**: every pressing, the usual one ticked, each with its format,
  year, country and label and how it compares ("+1 bonus track: …"). Pick another: its facts and tracklist
  under Pressing, a track it adds marked **Bonus**, one it leaves out under "Not on This Pressing", the line
  above the tracklist saying what it is ("This pressing adds 1 track"). An album of more than 30 pressings
  (a famous one): the filter; type "JP" and it says how many match.
- **133 Held, and maybe.** An album of yours with no MusicBrainz ids (a folder never matched to a release):
  its MusicBrainz row says "maybe in your library", and its page "maybe in your library" dashed after its
  line, with "You may already have this - …" under Pressing. If MusicBrainz finds an album of yours that
  Navidrome's search didn't list, it's drawn among yours, "in your library"; tap it: your album's page.
- **134 The moments, as the web's.** Type "portishead" (or an artist of yours) and watch: Top results
  first, "Searching…" where the sections go, then the sections - nothing moving under your finger. The same
  words in the web app: the same steps and, once they're in, the same rows.
- **135 An artist alone.** "portishead": Albums ends with "Studio albums and EPs - See all for everything
  they made."; See all under Albums: everything MusicBrainz has of theirs, live albums and compilations too,
  after yours.
- **136 Short words.** Type "ab": your library's rows, and "Type a little more, or press Search, to find
  albums you don't have yet." where the albums would go. Press Search: the albums are asked, and land.
- **137 Covers.** On deadwax 2.1.24 or later: the albums you don't have show their covers, in the list and on
  their page. On 2.1.23: the empty square in their place - nothing else changes, and nothing says an error.
- **138 Offline.** With a list drawn, turn on Airplane Mode: the albums you don't have go, yours stay. On an
  album you don't have's page, Airplane Mode on: the page stays as it was, and Pressing still chooses among
  its pressings. Airplane Mode off: the albums you don't have are back in the list.
- **139 VoiceOver.** An album you don't have's row reads its title and its line ("Portishead · 2008"); the list
  is announced as it comes in ("In your library: …", then "Also found: 3 albums."). On its page, **Pressing**
  reads the pressing chosen; in the picker, the one ticked reads as selected.
- **140 Typing offline.** Airplane Mode on, type new words ("portishead", then "ab"), and wait a few seconds:
  "Search works once deadwax is back." stays - never an empty list. Airplane Mode off: the words are searched,
  your library's rows drawn in the list, never left behind "Show 3 from Your Library".
- **141 The places hold their height.** Words whose albums are slow to come (a busy evening for MusicBrainz,
  or the Wi-Fi throttled): watch the "Searching…" line in Albums become the albums, **Show 2 More Albums**, or
  the failure with **Try Again** at its end - the sections below never move. The same at the largest text size
  (Settings, Accessibility, Larger Text): one line, the words cut short with "…", Try Again still on it.
- **142 A held album, left.** Tap an album of yours that MusicBrainz found (the row spins), and before it opens
  tap the Library tab: Library stays as it was, and back in Search nothing has opened. Tap one again and,
  while it spins, open another row: only that row's page opens.
- **143 Covers, back online.** Airplane Mode on: scroll the Library's Albums to ones whose covers haven't shown
  yet (empty squares), and on an album you don't have's page pick a pressing you haven't looked at (the album's
  cover stays). Airplane Mode off: those covers load where you are, without scrolling away or leaving the page,
  the pressing's own cover in place of the album's if it has one. An album with no cover at all stays the empty
  square.

### Search's checks, slice 3 (144-155)

**Not done yet.** These come with the build that adds MusicBrainz's artists and songs to Search, and an
artist you don't have's page (still app 0.10). Compare with the web app's Search, as for 121-143.

- **144 An artist you don't have.** Type an artist none of whose albums you have: Artists lists them after
  yours, their line saying who they are ("Bristol trip hop group · Group · GB"). Tap them: their page - their
  name, "Group · Bristol · since 1988" under it, then Albums with **Studio Only** on, their studio albums
  newest first, each with its cover and "1998 · not in your library". The same artist in the web app: the
  same albums in the same order. Tap one: the album you don't have's page. With the largest text size (Settings >
  Accessibility > Display & Text Size > Larger Text), open another artist's page: Albums doesn't move down as
  the line under their name comes in.
- **145 An artist you have, once.** Type an artist you have ("portishead"): Artists shows yours once, with
  its albums in your library - never a second row for them from MusicBrainz - and other artists of that name
  below it. Type "dummy portishead": no artists you don't have.
- **146 Studio only.** On that page turn **Studio Only** off: their live albums and compilations join the list
  ("2008 · Live album · not in your library"), the list on screen until they're in. Go back and open the page
  again: Studio only as you left it, and the albums there at once. An artist with only live albums, Studio only
  on: "No studio albums found - turn off Studio only to see them all."
- **147 Their albums you have.** On an album you don't have's page whose artist isn't in your library, tap the
  artist: their page. On a MusicBrainz artist's page, an album you have is ticked, "in your library" (with "2
  pressings" if you have two); tap it: the row spins, then your album's page.
- **148 A song you don't have.** Type a song you don't have with its artist ("teardrop massive attack"): Songs
  lists it after yours, "Massive Attack · Mezzanine". Tap it: the albums it's on open under it, the studio
  album first ("Album · 1998"), compilations and live albums behind **On 4 Compilations and Live Albums**;
  tap that and they show. Tap the song again: they fold away. The same words in the web app: the same song,
  the same albums in the same order.
- **149 The song on its album.** Tap one of those albums: its page opens with a pressing that has the song
  chosen, the song's track tinted with a bar at its edge, brought into view if it's below the screen. Choose
  another pressing: your choice stays, the song marked wherever it's on it. On a slow connection, open
  another song's album and scroll down before its tracklist comes: the page stays where you put it. Open
  another, switch to the Library tab before its tracklist comes, then come back to Search: the song is
  brought into view as you do.
- **150 A song you have, once.** Type "roads portishead" (a song of yours with its artist): Songs shows your
  Roads with ▶, and no Roads by Portishead from MusicBrainz under it. Type "portishead" and tap the Songs
  chip: your songs, then "Type a song's title with the artist (“roads portishead”) to find songs you don't
  have yet."
- **151 A song in Top results.** Type a song you don't have with its artist, and wait for it to lead Top
  results: "Song · Massive Attack · Mezzanine". Tap it: Mezzanine's page, the song marked.
- **152 A song's album you have.** A song MusicBrainz finds on an album of yours (one Navidrome's search
  doesn't list): under the song, that album says "in your library"; tap it: the row spins, then your album's
  page. Tap it and switch to the Library tab before it opens: nothing opens there, nor back in Search.
- **153 Offline.** With a list drawn, Airplane Mode on: the artists and songs you don't have leave it, yours
  stay; off: they're back. On a MusicBrainz artist's page, Airplane Mode on: "Their albums show once deadwax
  is back." where the albums were, and no Studio only; off: their albums again.
- **154 Left before it opens.** On a MusicBrainz artist's page tap an album you have (it spins) and, before
  it opens, switch tab or open Now Playing: nothing opens over what you went to, nor when you come back.
- **155 VoiceOver.** A song you don't have reads its title and line, then "Shows the albums it's on."; open,
  "Hides the albums it's on."; its fold, "Shows them.". On the album opened from it, the song's track reads
  "…, the song you searched for". On an artist's page, a row reads its title and line ("Mezzanine, 1998 ·
  not in your library"), and Studio only says whether it's on.

### Search's checks, slice 4 (156-165)

**Not done yet.** These come with the build that adds what's saved, the kept answers and More from MusicBrainz -
**app 0.11 (11)**, the end of Phase 5. Compare with the web app's Search, as for 121-155.

- **156 The version.** install.sh says "Installed deadwax 0.11 (11), runs until …", and Settings > About reads
  0.11 (11). Search opens as before: the field, and the hint under it.
- **157 What's saved, at once.** In the web app search an album you don't have ("roseland nyc live"), so deadwax
  has MusicBrainz's answer saved. On the phone type the same words: the album is in the list with your library's
  rows, before "Searching…" would have gone - in Top results if it fits best, and in Albums. VoiceOver: "Found
  earlier: 1 album.", then "More found: …" or "Nothing more found." once MusicBrainz has answered. Nothing drawn
  moves when it does.
- **158 Saved, then more.** Type words for which deadwax has some albums saved and MusicBrainz finds more: the
  saved ones are drawn first, MusicBrainz's after them, none twice. The same words in the web app: the same
  rows in the same order.
- **159 MusicBrainz away under what's saved.** With deadwax unable to reach MusicBrainz (or past its rate
  limit), type saved words: what's saved drawn, and under it "Showing earlier results - searching for more isn't
  working right now." with **Try Again**; tap it once MusicBrainz is back: its rows added below.
- **160 A chip's rows stay put.** Type an album's words and tap **Albums** at once, then watch while MusicBrainz
  answers: what's saved first, MusicBrainz's albums below it, and a row once drawn never moves - at the largest
  text size too. Tap **All** and **Albums** again: the same rows, in the same places.
- **161 More Albums.** In the Albums view of words with many albums ("live"): at the foot, **More Albums**; tap it:
  "Loading…", then up to 12 more below, nothing above them moving, VoiceOver saying "12 more albums found" (fewer
  when some are yours; a page all of yours says "The next 3 albums found are all in your library already."). Keep tapping: the list grows a page
  at a time; at the end "No more results." or "That's all for this search - add a word to narrow it." The same
  in Artists (**More Artists**) and Songs (**More Songs**).
- **162 More, left behind.** Tap **More Albums** and type a letter before it comes: the page doesn't land under
  the new words, and nothing is said of it; delete the letter: **More Albums** again, not "Loading…". On a slow
  connection, tap **More Albums**, then the **Songs** chip and **More Songs**, then **Albums** again: More Albums
  still asking, then its page - never stuck on "Loading…". On a slow connection, tap **More Albums** and, with
  "Loading…" showing, Airplane Mode on: the button and MusicBrainz's rows go; off: they're back, More with Try
  again or the page.
- **163 Words searched before.** Search some words, then others, then the first again: the first list is drawn
  whole as your library's rows come, with no "Searching…" for MusicBrainz. An hour later (or after closing the app
  by swiping it away), the same words: "Searching…" again, MusicBrainz asked afresh.
- **164 Offline.** Airplane Mode on, type words searched earlier this session: "Search works once deadwax is
  back." - nothing drawn from the answers kept; off: searched, your library's rows with the rest.
- **165 VoiceOver in a chip's view.** Tap **Albums** with words typed: "Showing albums.", then "In your library: 2
  albums.", then what MusicBrainz and what's saved brought ("Found earlier: 1 album. More found: 3 albums."), each
  once. More's button reads its words ("More Albums", "Loading…", "Try Again").

### Requests' checks, slice 1 (166-179)

**Not done yet.** These come with the build that adds Requests - still **app 0.11 (11)**, the first part of Phase 6.
Compare with the web app's Requests on the Mac: the phone should show the same rows, in the same order, in the
same words. Check 175 wants logins on; the rest work either way. Check 167 gets its album in the web app; getting
one on the phone is checked from 180.

- **166 The tab.** The tabs read Library | Search | Requests | Settings, Requests' icon an arrow into a tray. Tap it:
  the heading Requests, and Clear done at the top right, dimmed with nothing to clear. With nothing ever asked
  for, "Nothing requested yet" and "Albums you get show here while they download, and once they've arrived - find
  one in Search and tap Get." A spinner shows only until deadwax first answers. With a long list and something
  playing, scroll to its end: the last card clears the whole bar at the foot, the mini player at its top included.
- **167 A download from the web app.** In the web app, Get an album. On the phone, Requests: its row under
  Waiting ("starting", or "4th in their queue"), then under Downloading with its cover, the bar and "3 of 11 files
  · 1.2 MB/s" - the web app's speed, within a moment. The data line doesn't jump as the speed comes and goes, at
  the largest text size too.
- **168 The badge.** With the Library shown and something on its way, Requests' badge counts it - the web app's
  count, a small purple square over the icon's top right corner, as on the web app's tab bar - and at 0 there's
  none. At the largest text size it grows and stays clear of the tab's name. With VoiceOver, the tab reads
  "Requests, 2 arriving": note what it says if not.
- **169 Filed.** Let the download finish: under Done, "In your library · just now", and the badge goes. Search the
  album's words: it's yours ("In your library"), with no pull.
- **170 Play from Done.** About 10 seconds after it's filed, tap **▶** on its Done row: the album plays from its
  first song at once, in Up Next as from its page. Tap the row itself: the album's page opens on the Requests tab;
  Back is Requests. Close and reopen the app: ▶ on a row done before it opened plays at once.
- **171 Opening, left behind.** On a slow connection, tap a Done row below the first five, then tap Library before
  the page opens: nothing opens over the Library, and nothing opens by itself back on Requests. The same with Now
  Playing opened meanwhile. A row that can't open says why under it.
- **172 Cancel, asked first.** Tap ✕ on a waiting download: the question in the card, **Keep It** and **Cancel
  Download**; tap ✕ again: it closes. Tap ✕ on another card while one asks: only the new one asks. Tap **Cancel
  Download**: the card dims, "cancelling…", then goes to Needs attention as Cancelled. In Settings > Getting Albums turn
  **Confirm before cancelling** off: ✕ cancels at once. Turn it back on.
- **173 Another source and Same source again.** A download under Needs attention with sources left: **Another
  Source · 2 Left**; tap it: both buttons wait, "Trying Another Source…", then the row moves to Waiting, a try on.
  **Same Source Again** on one a peer stopped: "Trying Again…" - and if it's refused, why in red under the reason.
- **174 Clear done.** Tap **Clear Done**: the Done rows and the finished ones under Needs attention go at once and
  stay gone; the web app's Requests agrees after its next look.
- **175 Logins on.** As a user, a download someone else asked for too: "Someone else asked for it too", its ✕
  read as "Leave …", the question "Leave this download? …" with **Leave It** - it goes from your list and carries
  on in theirs, and VoiceOver says "…: left - it carries on for whoever else asked". As an admin: "Asked by you
  and ethan", and **Cancel for Everyone**. As someone without Get albums: no buttons under Needs attention, and
  "Getting albums is off for you - ask an admin."
- **176 Offline and the background.** Airplane Mode on with Requests showing: the offline banner and "Requests
  show once deadwax is back." - no rows, no badge, Clear done dimmed. Off: the rows back at once, then current.
  With something on its way and music playing, put the app in the background for a few minutes and bring it
  back: the board is current within a moment, as if it had been watching.
- **177 Twice a second, and VoiceOver.** Leave Requests open over WireGuard for ten minutes with a download on its
  way: does it keep up, and what does it cost the battery (the iPhone's Settings > Battery)? With VoiceOver on, watch a
  download move from Waiting to Downloading: "…: downloading" is heard, and VoiceOver stays where it was. Open and
  close a card's question at the largest text size: does the row jump?
- **178 Now Playing over the tabs.** With a download on its way and the Library shown, play something and open Now
  Playing; wait a few seconds and close it. Without opening Requests, the badge still counts as the download moves,
  and goes once it's filed. The same with Now Playing opened from Search, and opened twice in a row.
- **179 The largest text** (the iPhone's Settings > Accessibility > Display & Text Size > Larger Text, all the way up). On
  Requests the covers stay small and each title reads, on up to three lines; the ✕ and ▶ stay small. A
  card's question puts **Keep It** over **Cancel Download**, and Needs attention puts **Another Source · 2 Left**
  over **Same Source Again**, each read whole. Nothing overlaps, and the last card clears the whole bar at the
  foot, the mini player included; the badge sits clear of the mini player above it. Tap a Done row below the first
  five: its album opens; go Back and tap its ▶: it plays at once.

### Get's checks, slice 2 (180-192)

**Not done yet.** These come with the build that adds Get - still **app 0.11 (11)**, the second part of Phase 6.
Compare with the web app on the Mac, the same album and pressing open in both: the phone should say the same, in the
same words. Check 187 wants logins on; the rest work either way. Use an album you're happy to have in your library.

- **180 Get an album, end to end.** In Search, find an album you don't have and open it. Under the pressing's facts:
  **Get the Album**. Tap it: **Choose a Source** slides up, the album and pressing under its title, "Looking for …"
  and "This takes a few seconds.", then the cards. Tap the best match's **Get** (the solid one): the sheet closes and
  Requests shows at its top, the album already there under Waiting, "starting…", before deadwax has answered. Let it
  download and be filed, then tap its **▶** under Done: it plays. Go back to Search: you're on the album's page as you
  left it, and the line under Get the album now says "Already in your library".
- **181 The pressing chosen.** On an album of several pressings, choose one that isn't the usual: the sheet's line
  under its title names that pressing, and the search is for it. Before the pressings have loaded there's no Get the
  album. On an album deadwax has nothing of, there's no line under the button.
- **182 The line.** While 180's download is under Waiting or Downloading, open the album's page again: "Already
  downloading", "From … · 3 of 11 files" and "To get it from another source, cancel it in Requests first." - the web
  app's page for the same pressing says the same. Cancel it in Requests and go back to the page: the line goes within
  a moment. Put the app in the background for a minute and bring it back: the line is asked again, and nothing on the
  page jumps when it lands.
- **183 Why it scored that.** In the sheet, tap a card's score: **Why It's a 92% Match**, the edition words in the
  folder's name, and the six parts with their percentages and what each measures. The same card in the web app's
  sheet has the same score, parts and words. Tap the score again: it folds, and nothing above it moved.
- **184 The chips and the sort.** Tap **Lossless**: the list narrows, and the purple edge and solid Get move to the
  best match left. Sort by **Highest Quality**: the best match keeps its edge wherever it lands. Press chips until
  none match: "41 sources found - none match your filters." and **Clear Filters**, which brings them all back. Under
  the cards, "Searched for “…” · 41 sources, 4 match your filters" agrees with what's shown.
- **185 Search again, and Cancel.** Tap **Search Again**: a field opens with the words searched, the keyboard up.
  Change them (drop the artist, say) and tap **Search**: "Looking for …" again, then cards, the line under them naming
  your words. Words that find nothing: "Nothing found for “…”." with the field there to try again. Tap **Cancel**
  while it searches: the sheet goes, and Get the album searches afresh.
- **186 A refusal.** Open the sheet on the phone and wait for the cards. Then, in the web app, Get the same pressing.
  Back on the phone, tap a card's Get: Requests shows the row "starting…", then under Needs attention "didn't start"
  with "It's already downloading." (if it was filed meanwhile, "It's already in your library." - "…in the
  collection." with logins on). Clear done takes it away.
- **187 Get albums, and someone else's download.** As an admin, take **Get albums** from a user in the web app's
  People. On their phone, open Settings (it asks deadwax again), then an album they don't have: no Get the album, and
  "Getting albums is off for you - ask an admin." in its place, the line under it still saying what's here. Give it
  back, open Settings again: Get the album is back. As that user, open an album another user is downloading: "Already
  downloading for someone else", the copy and how far it's got - the web app's words, without its Join.
- **188 Offline.** On an album you don't have's page, turn Airplane Mode on: Get the album goes, and "Getting albums
  works once deadwax is back." stands in the line's place. Turn it off: the button is back, and the line is asked
  again. Open the sheet and wait for the cards, then turn Airplane Mode on: the same words at the sheet's top, the
  cards dimmed, every Get dimmed - tap one: nothing happens, and Requests doesn't open. Turn it off: the cards and
  their Gets are back. Turn Airplane Mode on while the sheet is still searching and leave it: once the phone gives up,
  it says why; turn it off, and it searches again by itself.
- **189 Only the newest answer.** On a slow connection, choose one pressing and then another quickly: the line never
  shows the first pressing's answer under the second. Open the sheet, Cancel, and Get the album again at once: only
  the second search's cards ever show.
- **190 The largest text** (the iPhone's Settings > Accessibility > Display & Text Size > Larger Text, all the way up). Get the
  album reads whole; the line wraps rather than clips. In the sheet the chips scroll sideways, a card's facts go two
  by two and then one over another, each fact read whole ("FLAC, MP3 VBR 128-320k" on two lines, not cut off with
  "…"), the reasons read whole, and every Get stays in reach. Nothing overlaps.
- **191 VoiceOver.** On the album's page, the line reads as one, and when it changes (Get something, come back) its
  new title is heard. In the sheet, "Looking for “…” by …" is heard, then "12 sources." (or why there are none). A
  score reads "92% match, collapsed", and double-tapping it reads expanded, the reasons after it. A card's Get reads
  "Get <folder> from <who>", and the chips' row "Filter the sources", the sort "Sort the sources". Note what it says
  if not.
- **192 A slow peer.** (Only if you come across one: a Get whose peer takes minutes to answer.) Its row stays under
  Waiting, "starting…", however long deadwax takes, and becomes the download when it shows - never "didn't start"
  beside it. Note how long it took.

### Getting albums' checks, slice 3 (193-199, 229-236)

**Not done yet.** These come with **app 0.12 (12)**, the end of Phase 6: Join, Add to my library, Pick the best
source for me and Settings' Getting albums. They take 193-199, then go on at 229 - the look's builds took 200-228
meanwhile. Compare with the web app on the Mac, the same album open in both. 196-199 want logins on and
two accounts (one can be an admin); the rest work either way.

- **193 The version, and Getting albums' three.** install.sh says "Installed deadwax 0.12 (12), runs until …", and
  Settings > About reads 0.12 (12). Settings > Getting Albums: **When I tap Get** (Show me the sources, Pick the best
  source for me), **Quality floor** (Any, 320 kbps, Lossless, 24-bit) and **Format** (Any, Prefer lossless, Lossless
  only), each with a tick on what the web app's Settings shows, the web app's note under them, then Confirm before
  cancelling.
- **194 Chosen on the phone, kept on deadwax.** On the phone choose **Lossless** and **Lossless Only**: the ticks move
  at once. In the web app's Settings (reload it), the same two are chosen. Choose **Any** there, then open Settings >
  Getting albums on the phone (or pull down): Any is ticked. Get an album: the sheet's chips start at the floor you
  chose.
- **195 Pick the best source for me.** Choose it, then Get an album that's well shared ("Dummy" on CD): the sheet
  says it's looking, then closes onto Requests, the download under Waiting or Downloading, its source the one the
  web app would mark as the best match. Then Get an obscure album, or one whose sources are all MP3 with the floor
  at Lossless: the sources show, and above them "No close match that passes your filters - choose a source
  yourself." With VoiceOver, it's said after how many sources there are. Tap **Search Again** and **Search**:
  nothing is picked. Choose Show me the sources again afterwards.
- **196 Join from the album's page.** Logins on: as one person, Get an album and leave it downloading. As the
  other, on the phone, open the same album and pressing: "Already downloading for someone else", "Join it to have
  it in your Requests too - …" and **Join This Download**. Tap it: "Joining…", then "Joined - it's in your
  Requests.", and the line becomes "Already downloading". Requests lists the download, as "Someone else asked for it
  too". Without Get albums (an admin takes it in the web app's People, then open Settings), the line has no Join and
  says nothing of joining.
- **197 Add to my library.** Logins on: as one person, have an album filed. As the other, open it on the phone:
  "In the collection, not in your library", "It's already here - add it to your library to keep it with your
  music." and **Add to My Library**. Tap it: "Adding…", then "Added to your library.", and the line becomes
  "Already in your library". The Library's Your albums show it, and Search marks it as yours. In the web app, it's
  in that person's library too.
- **198 Join and Add in the sheet.** With **Pick the Best Source for Me** on, Get a pressing that's downloading
  for someone else: nothing is picked - the sheet shows the line, with **Join This Download**; tap it: the sheet
  closes onto Requests, the download there. Get one that's in the collection but not yours: **Add to My Library**
  in the sheet's box; tap it: the box says "Already in your library", with "Added to your library." under it.
- **199 A Join refused.** Open a page with Join on the phone, then in the web app (as whoever asked for it)
  cancel the download and Clear done. Tap Join on the phone: under the button, which stays, why it can't be
  joined now ("That download has been cleared from the list since - get it again.", or that it has been
  cancelled). Go back and open the album again: the line says nothing's on its way.
- **229 Offline.** With Settings > Getting Albums showing, Airplane Mode on: "Getting albums works once deadwax is
  back." under the three, which can't be chosen. Back, they can, and a choice made in the web app meanwhile shows.
- **230 Not saved.** (Only if you can make deadwax's database read-only for a minute, or you see it anyway.) A
  choice goes back to what it was, with "Not saved." and why under the three; VoiceOver says it. "deadwax can't
  keep these: its database isn't writable." under them while it lasts - and "Tell whoever runs deadwax." for
  someone who isn't an admin.
- **231 The largest text.** Getting albums' three rows and their note read whole, the ticks at the right. Join this
  download and Add to my library, and the words that replace them, wrap rather than clip, in the page's line and in
  the sheet.
- **232 VoiceOver.** Getting albums' rows read their names, the chosen one "Selected", and dimmed until deadwax has
  answered. Join and Add read as buttons; "Joining…" stays where it is with the focus on it, then "Joined - it's in
  your Requests." is heard (and "Added to your library."). A refusal is heard as it's said.

After review, four more, for what the review changed:

- **233 Swiped away while it looks.** With **Pick the Best Source for Me** on, Get a well-shared album and, while
  it says it's looking, swipe the sheet down and let go: the sheet goes, and nothing is got - Requests has no new
  download, then or a minute later. Get it again, swipe halfway and pull the sheet back up: it carries on, and
  picks as it would have.
- **234 Back after a Search of your own.** With Pick the best source for me on, Get an album, tap **Search
  Again**, change the words and tap a chip off. Tap **Search** and, while it's looking, turn Airplane Mode on;
  wait for the sheet to say why (up to five minutes, if iOS keeps the search open). Airplane Mode off: the sheet
  searches your words again, the chips as you left them, and shows the sources - nothing is picked, and the sheet
  stays.
- **235 Join and Add out of reach.** With the sheet showing **Join This Download** or **Add to My Library**,
  Airplane Mode on: the box dims and the button can't be tapped. Off again: it can.
- **236 No answer in time.** (Hard to make happen - skip it if it won't.) In the sheet, tap **Join This
  Download** (or **Add to My Library**) and at once turn WireGuard off. After about a minute the box says "deadwax
  didn't answer in time, so you may have joined it anyway. …" (or "… it may have been added anyway. …"), never that
  it was refused; if it says deadwax couldn't be reached instead, iOS dropped the connection at once, which is fine
  too. WireGuard back on: Requests (or Your albums) shows whether it went through, and a second tap does no harm.

### The squared look's checks (200-209)

**Not done yet.** These come with the build that squares the app off (still app 0.11 (11)). They start at 200,
not 166: Phase 6's checks are being written at the same time and take the numbers after 165.

- **200 The tab bar.** Square, the full width, flush with the bottom edge, a thin line along its top - no
  floating capsule. The tab you're on is purple. Tap each tab; tap the one you're on: back to its first screen,
  then to its top. Open an album and swipe back: the bar never moves or flickers, and iOS's own never shows.
- **201 Above the bar.** With something playing, the mini player is the top of the bar (since the build after Noto
  Sans: checks 218-228); add a song to the queue: the line above the mini player. Scroll to the end of an album, Your
  albums (grid and list), Playlists, Artists and Settings: the last row clears the mini player and the bar, and the
  letter index's last letter is above them. Nothing playing: the last row clears the bar, with no gap under it. Now
  Playing opens over everything, the bar included.
- **202 The keyboard.** In Search, tap the field: the keyboard comes up over the tab bar - the bar doesn't ride
  up on it - and over the mini player with it (until the build after Noto Sans the mini player sat on the
  keyboard). Scroll the results to the end: the last row clears the keyboard, with no gap the bar's height above
  it. Put the keyboard away: the bar and the mini player are back where they were. The same with the Library's
  Find and Settings > This Phone > Change Address.
- **203 The Library's top.** On Albums: the magnifying glass, the switch, the •••, evenly spaced - the switch
  filling the room - and no Find field. Swipe to Playlists and Artists: the same top, no **+**. The switch's
  purple line moves to the page as you swipe and as you tap. Does the top look complete?
- **204 Find.** Tap the magnifying glass: the field under the switch, "Find in albums", the keyboard up. Type:
  the albums found. Swipe to Playlists: the field empty, "Find in playlists"; type there; swipe back: the albums'
  words again. **Cancel**: the field goes, and every page shows everything (look at Playlists too). Open it again
  and press the keyboard's Search: the keyboard goes, the words stay; tap the magnifying glass: the keyboard back.
- **205 New playlist.** On Playlists, ••• > **New Playlist**: the sheet the **+** opened, and Create opens the new
  playlist's page. In Airplane Mode it's dimmed.
- **206 Square corners.** The album page's cover, Now Playing's, the tiles and rows, Up Next's and Info's covers,
  Search's rows: the smallest of corners. The line over the mini player, the first ask on Downloaded, the
  sign-in's fields, the "In your library" badge, Up Next's Shuffle and Repeat, the EQ's held value, the Try Again
  buttons: small square corners, no round ends. Still round: artists' pictures, your initial on Settings, the download
  rings, the EQ's knobs, the two buttons at the Library's top. The turntable as it was.
- **207 VoiceOver.** The bar reads as a tab bar, each tab its name, the one you're on selected. The switch reads
  "Library pages", each page a button, the one shown selected; the magnifying glass "Find in albums" (the page's
  own words); the ••• "More for the Library"; then Find's field and **Cancel**.
- **208 The largest text** (the iPhone's Settings > Accessibility > Display & Text Size > Larger Text, all the way up): the
  tab bar's words stop growing; hold a finger on a tab: it shows large. The switch's names grow, then hold; one too
  long for its segment shrinks a little, then ends in "…", and holding a finger on it shows it large. Nothing
  overlaps, and every list still ends above the mini player and the bar.
- **209 Reduce Motion** (the iPhone's Settings > Accessibility > Motion): a tap on the switch moves the page and its purple at
  once, with no slide; Find comes and goes without sliding.

### Noto Sans's checks (210-217)

**Not done yet.** These come with the build that sets the app in Noto Sans (still app 0.11 (11)), and follow
the squared look's.

- **210 The face.** Go through the Library, an album, Now Playing, Up Next, Search and Settings with the web app open
  beside them: the same face as the web's. Check the navigation bars' titles too, large and then small once you
  scroll (Search, Settings, All music's pages, an artist), and the back button's word.
- **211 Its weights.** An album's title and Now Playing's song are bold; the switch's names, the tab bar's words
  and the track titles keep the weights they had. Nothing looks smeared or faked-bold.
- **212 Other alphabets.** Find a name with Polish or Czech letters (Łódź, Dvořák), Turkish (ş, ğ, ı), Vietnamese,
  Greek and Cyrillic: each is drawn in the same face as the Latin beside it, not a different one. Japanese, Korean
  and Arabic are iOS's face, as they were.
- **213 Numbers that count.** Now Playing's times, the mini player's line, a track's number and length, and
  Downloads' sizes: the digits hold still as they change, with no jiggle.
- **214 Text size.** At the smallest and the largest text sizes, Noto Sans shrinks and grows as iOS's face did.
  The navigation bars' titles take the size the app opened at: change the size with the app open, and they catch up
  the next time it opens. A page's small title, the bars' buttons, the search fields and the segmented controls
  stop growing at the largest of the standard sizes, as the tab bar does; the big titles keep growing.
- **215 What iOS draws for the app.** These are in Noto Sans: Settings' and Info's section headings and the small notes
  under sections, the segmented controls (Search's filter, Info's, the EQ's ear), what you type in a search field,
  and the bars' buttons (**Done**, **Edit**). The menus, alerts, swipe buttons and Paste stay in iOS's face.
- **216 Bold Text** on: what's in iOS's face gets heavier, Noto Sans doesn't. Say whether that reads badly.
- **217 Fit.** Noto Sans is a little wider than iOS's face, and its lines a little taller. Look where room was
  tight: the switch's names, the tab bar's words, the mini player's two lines, Now Playing's song, the tiles'
  title and artist, Up Next's rows, the EQ's numbers. Is anything cut off sooner than before, or overlapping?

### The mini player on the tab bar's checks (218-228)

**Not done yet.** These come with the build that joins the mini player to the tab bar (still app 0.11 (11)), and
follow Noto Sans's.

- **218 One block.** Play something: the mini player sits right on the tabs, the full width, square, with no gap,
  no card and no room at its sides, and a thin line between it and the tabs. Scroll a page under it: it's solid
  from its top down to the bottom edge, with nothing showing through. The cover is at the very left, the mini
  player's full height. With nothing queued (sign in as someone else, before anything plays): the tab bar alone,
  as before.
- **219 Play/Pause, one-handed.** Holding the phone in one hand, tap Play/Pause with your thumb a few times, then
  with the other hand's: is it easy to hit, and clear of the screen's edge? The spinner shows while a song loads.
  There's no next button.
- **220 Seeking by the line.** The line along the mini player's top shows how far in the song is. Put your thumb on
  the mini player's top edge and drag sideways: the line thickens, and the time under your thumb shows over it,
  "1:23 / 4:56", kept on the screen at either end. Let go: the song goes there, once, and the line doesn't jump back
  while it gets there. Paused, the same, and it stays paused. Is the line easy to catch with a thumb, aiming at the
  top edge? Tap the top edge over the cover or the song: Now Playing opens; over play/pause: it plays or pauses.
- **221 Swiping the title.** Swipe it left: the title slides away to the left, the next song's slides in from the
  right, and it plays (or stays paused). Swipe right well into a song: the song before, never the same song again.
  A short swipe springs back; a quick flick is enough. With Shuffle on, left and right follow Up Next's order.
- **222 The queue's ends.** On the first song, swipe right: the title pulls a little way and springs back, and
  nothing changes. On the last song with Repeat off, swipe left: the same. With Repeat All on, the last song's
  swipe left goes to the first. In a song's last seconds, start a swipe left and hold it until the next song begins,
  then let go: the title springs back, and no song is skipped.
- **223 A tap opens Now Playing.** Tap the title, the artist's line or the cover: Now Playing opens. A swipe across
  never opens it.
- **224 A drag up opens Now Playing.** Drag up on the title or the cover and let go: Now Playing opens as you let
  go. It doesn't follow your finger: say whether that feels wrong. A short drag up does nothing, and so does a drag
  down; a drag up never skips.
- **225 VoiceOver.** The mini player reads "Now playing: Roads, Portishead - open"; double-tap opens Now Playing.
  Swipe up or down on it: **Next song** and **Previous song**, each only when there's a song that way. Then
  Play/Pause, then the line: "Position in the song", "0:12 of 5:00", and swiping up or down moves it 10 seconds.
- **226 The last row.** Scroll to the end of an album, Your albums (grid and list), Playlists, Artists, Settings and
  Search's results: the last row clears the mini player and the tabs, with no gap. Add a song to the queue: the line above
  the mini player, and the last row clears that too. In Search, tap the field: the keyboard covers the mini player
  and the tabs, and the last result clears the keyboard alone.
- **227 The largest text and Reduce Motion.** At the largest text sizes, the mini player grows with its words as
  far as the tab bar's do, the cover with it; hold a finger on Play/Pause: it shows large. With Reduce Motion on, a
  swipe's titles fade instead of sliding. Look at the navigation bars too: a page's small title, **Done**, the
  back button, Search's field and the segmented controls (Search's filter, Info's) stop growing at the largest
  standard size, so nothing is cut off in them. The big titles (Search, Settings, All music's pages) still grow: are
  any cut off at the top or bottom?
- **228 Scrolling near the mini player.** On a long list (an album, Your albums, Search's results), start a scroll
  with your thumb just above the mini player, so close it nearly touches, going up and going down, slowly and
  quickly, a little sideways too: the list scrolls, and the song never jumps. Tap the bottom edge of a row just
  above the mini player: it opens. Start a drag up on the mini player's top edge: Now Playing opens as you let go,
  and the song doesn't jump.

### Managing's checks (237-246)

**Not done yet.** These come with **app 0.13 (13)**, Phase 7: Settings' [Manage](#manage), each row opening the web app
in Safari. Use deadwax's plain `http://` address, as the app has it - once on the home Wi-Fi, once over WireGuard
with Wi-Fi off. 237-243 want logins on, and 241 two accounts (one an admin); 244-246 work either way. Since the build
with [Edit album](#edit-album), Edit an album opens Choose the folder in the app (no line under it, no arrow) and an
album's ••• has **Edit Album** where Edit in the web app was: those parts of 237, 238, 241 and 242 are 320 and 321's
now, and the footer says "Edit an album is the app's own; the others open in the web app, in Safari." Since the
build with [Server settings](#server-settings), Server settings opens in the app, and the Library's Set up Navidrome
opens its Connections page over the Library: 244 is 369's now. Since the build with the [Event log](#event-log), it
opens in the app too: in 239, tap People (as an admin) where it says Event log, and the page itself is 370-373's.
Since the build with [Change password](#change-password), Account's Change password opens a page in the app, with no
line under it and no arrow: 243 is 374-378's now. Since the build with [People](#people), People opens in the app too,
and no row of Manage opens Safari: nothing is said under the rows, and the Safari parts of 237-241, 245 and 246 no
longer apply - 379-387 check People's page. 241's rows following the permissions still hold: give and take them in
the Mac's People (or the phone's), and look at the app alone. Since the build that takes the web app's way out away,
nothing of 237-246's Safari is left in the app at all: 388-391 check that.

- **237 The version, and Manage.** install.sh says "Installed deadwax 0.13 (13), runs until …", and Settings > About
  reads 0.13 (13). As an admin, Settings has **Manage** between Downloads and Account: **Edit an Album** (with "Opens the
  web app's Library: open an album there, then Edit. An album's ••• here has Edit in the web app too." under it),
  **Needs a Look**, **Library Care**, **People**, **Server Settings** and **Event Log**, each with an arrow at its
  right, and under them "These open in the web app, in Safari." and the line about Safari's own sign-in.
- **238 Each row opens its page.** Tap each row in turn, coming back to the app between them: Edit an album opens the
  web app's Library; Needs a look, Library care, People, Server settings and Event log each open that very page in
  Safari, its title at the top, not the web app's Home. Its Back goes to the web app's You (its Settings now). Does
  Safari open a new tab each time, or go back to the one it has?
- **239 Safari's first sign-in.** Sign out of deadwax in Safari first (the web app's Sign out), then tap
  Needs a look in the app: Safari shows the web app's sign-in. Sign in with the name and password you use in the
  app: Needs a look opens, not Home. Back in the app, tap Event log: it opens at once, with no sign-in. The app is
  still signed in throughout.
- **240 Plain http and the network.** On Wi-Fi and over WireGuard, the pages open at `http://…` with Not Secure in
  the address bar and no other warning - unless Safari is set to warn about pages that aren't secure (Settings >
  Apps > Safari), in which case say what it shows. Safari doesn't ask about the local network, and the address isn't
  turned into `https://`.
- **241 The rows follow the permissions.** Do the admin's part on **another device** - the web app on the Mac, signed
  in as the admin - never in Safari on this phone: that would sign Safari in as the admin, and every page would then
  open with the admin's access. On the phone, sign Safari in as the person under test (Sign out in the web app, in
  Safari, then sign in as them), and the app too. As them, with no permissions: no Manage in Settings, and the album's
  ••• has no Edit in the web app. On the Mac, give them **Edit albums** in People; on the phone pull down on Settings:
  Edit an album and Library care appear, and nothing else. Give them **Settings and the log**: Server settings and
  Event log join them. Take Edit albums away on the Mac and tap Library care on the phone before pulling down: Safari,
  signed in as them, says "This page needs a permission an admin hasn't given you - ask one if you need it." Pull
  down: the row goes.
- **242 An album's Edit in the web app.** As an admin, open an album and tap the top •••: after the download items,
  **Edit in the web app**, with Safari's compass. Tap it: the same album's page in the web app, with **Edit** at
  its top. Try an album whose name has an accent or a slash in it. A song's ••• has no such item.
- **243 Change password.** Settings > Account has **Change Password** above Sign out, with "Opens the web app's You:
  Change password is under Account there. It changes the password of whoever is signed in in Safari." under it. Tap
  it: the web app's You (its Settings now), with Safari's signed-in name at its top and Change password under Account.
  (Don't change it unless you mean to.) Signed in as `deadwax` (the emergency admin), Account has Sign out alone.
- **244 Set up Navidrome.** Only if you can take Navidrome's address away for a moment (in the web app's Server
  settings > Connections, on a test setup): the Library shows "Connect Navidrome" with **Set Up Navidrome**. Tap it:
  Safari opens the web app's Server settings, at its first tab; Connections is the third. Put the address back.
- **245 Offline, and Safari turned off.** Turn off Wi-Fi and WireGuard: Manage's rows dim and do nothing when
  tapped, the footer says "These open once deadwax is back.", Change password dims, and the album's ••• has no Edit
  in the web app. Turn the network back on: all of it works again without leaving Settings. Then, only if you're happy
  to change Screen Time for a minute: turn Safari off (the iPhone's Settings > Screen Time > Content & Privacy Restrictions >
  Allowed Apps) and tap Needs a look: nothing opens, and "Couldn't open the web app - Safari may be turned off in
  Screen Time." shows over the tabs for a few seconds. Turn Safari back on.
- **246 The largest text, and VoiceOver.** At the largest text sizes, Manage's rows and the line under Edit an
  album wrap, nothing cut off, the arrows growing with them. With VoiceOver, each row reads as one button - "Needs
  a look, button, Opens in Safari." - and Edit an album reads its line too; dimmed rows read as dimmed.

### Search again at the top's check (247)

**Not done yet.** This comes with the build that puts Search again at the top of Choose a source as well (still app
0.13 (13)).

- **247 Search again, at the top.** Get an album that many peers share, so the cards run past the screen. At the
  top, **Cancel** at the left, "Choose a Source" whole in the middle (not cut short) and **Search Again** at the
  right - there only once sources are shown, not while it's looking. Scroll down a little and tap it: the field opens
  above the chips with the words searched, the keyboard up, the list still where you left it; change them and tap
  **Search** - "Looking for …", then the cards. Tap the top one, then scroll to the end and tap the one under the
  cards: the field moves down there; tap that one again and it closes. At a larger text size (the iPhone's Settings > Display &
  Brightness > Text Size, one step up), the top one is a magnifying glass and the title still reads whole. With
  VoiceOver, both read "Search again, button, collapsed" (expanded once open).

### The smooth progress bars' check (248)

**Not done yet.** This comes with the build that draws the progress smooth (still app 0.13 (13)).

- **248 Smooth, and still on pause.** Play a short song (two or three minutes, so the line moves quickly) and
  watch the line along the mini player's top: it creeps along evenly, with no step twice a second. Open Now Playing:
  its bar does the same, and its two clocks still change once a second, each in step with the bar - "1:23" never
  lingers after the bar has passed a second, nor comes before it. Pause: both stop dead at once, with no creep on
  and no jump back; play: on from there. Seek on each (drag the mini player's line, drag and tap Now Playing's bar):
  it lands where you let go and carries on from there, never jumping back first. Change the speed on the turntable
  (the fader, or a tap on the readout to 2x), then flip back to the cover with the look button: the bar is where the
  song is and runs at the new speed. On the cover, tap the speed chip back to 1x, then pick a speed from the •••
  menu: each time the bar keeps up, with no jump. If a change ever brings up the spinner over Play/Pause (a slow
  restart), the bar stands still under it and goes on from there - never back. Open Up Next over Now Playing and
  close it, then Info, then flip to the turntable and back: each time the bar is where the song is. Do it all again
  at the largest text size. With VoiceOver on, the line and the bar still read their time ("0:12 of 5:00") without
  repeating it as the song plays. Say whether anything feels slower or warmer than before.

### The Library's top under the Dynamic Island's check (249)

**Partly done (15 Nov).** This comes with the build that lays the Library's top out under the status bar (still app
0.13 (13)). The first build of it (282e9b9) still had the row in the island's strip; the build after that one (267ea8f)
makes the row measure where it is on the screen and come down by what it lacks of the window's own top safe area. On
it, James: "the library top clears the island now" - the first sentence below. The rest of 249 (scrolling, Find, the
offline banner, the largest text size, another phone, no jump as sheets and pages come and go) is not done yet.

On 18 Nov James found the row back in the island after Now Playing: "after pulling up the play screen and going back
to library, the top bar is back inside the Dynamic Island". The build after that (still app 0.13 (13)) measures the row
through UIKit, in its own window, and measures it again once Now Playing or a sheet has gone - the new step after the
first sentence below.

On 20 Nov James found that build put it too low instead: "well now the whole screen is too low", "It's after I leave
the player, but not first when I open the app". Its Debug line said why: as the Library came back from under Now
Playing it was measured for a moment far above the screen's top edge, came down twice the island's room, and wasn't
measured again once it settled. The build after that (still app 0.13 (13)) ignores a measure taken above the screen's
edge, and measures again for three seconds after each time it measures - the same step, now also: no lower than
when the app opened. On it, James, after Now Playing: "Right height now".

On 25 Nov, after the redesign's new Library top, James found the row under the island again as soon as the app opened.
Its Debug line said the row stood 15 points above the screen's top edge, measure after measure, and the build ignored
it as it had the moment after Now Playing. The build after that (still app 0.13 (13)) brings down a row that stands
still above the edge - the same on two measures a quarter of a second apart, nothing open over it - by what it stands
above the edge and the island's room, so the row ends up under the island. One that is still moving is ignored, as
before. **Not done yet** on that build: the first sentence below, from a cold start (swipe deadwax away in the app
switcher, then open it) and from the Home Screen with it already running, then the rest of the check.

**Replaced by [652](#the-librarys-top-out-of-ioss-bar-again-652) (27 Nov).** On 27 Nov James found the row in the island
again after the app had been away a while, and the magnifying glass only changing colour. The measuring went: the
row was in iOS's own bar from then until 1 Dec, and is the Library's own again now, placed from the screen's own
numbers (652 says how). 249 stays as it was below, for the record; its Debug **Top** line is gone with the measuring.
Do 652 instead.

- **249 Clear of the Dynamic Island.** Open the Library: the magnifying glass, the switch and the ••• sit wholly
  below the Dynamic Island and the status bar's time and battery, none of them touching it, with the bar's colour
  running up behind the status bar and nothing of the pages showing there. The row's foot and the line under it (the
  count, the order, Yours | All) are whole too, and a page's last row still clears the tab bar. Open Now Playing, close it: the row is
  still clear, and no lower than when the app opened - do it a few times, closing it each way you can (its control, a
  swipe down), and once with Find open first. Scroll a page up: it goes under the row's foot, never up behind the status bar. Tap the magnifying glass:
  Find's field opens under the row, the keyboard up, and the row stays put; type, Cancel. Swipe between the pages, and tap the switch: as before. Turn off Wi-Fi and
  WireGuard: the offline banner shows under the row, not over it. Do it all again at the largest text size. If you
  can, try a phone with a notch, or an SE. Open Now Playing, an album's •••, Find and a sheet (the switch's Edit
  order), and close each: the row is where it was, with no jump as each goes. Push an album and swipe back: the row
  doesn't move. If any of the row still touches the island, or sits lower than it did, a screenshot of it says where
  it stands - and then,
  without opening anything else first, Settings > This Phone > Debug's **Library** section: its **Top** line
  ("row … · window … · down … · …") is the row's last measure; send it as it reads. "held, row settled above the
  window" in it means the row stood above the screen's edge and was brought down from there.

### The tab bar, lower's check (250)

**Not done yet.** This comes with the build that brings the tabs down into the home indicator's room (still app 0.13
(13)).

- **250 The room under the tabs.** On the iPhone 17 Pro, look at the tabs' words: they sit nearer the bottom edge
  than before, with clear room between them and the home indicator - the indicator never touches or overlaps a
  word, and the bar's colour still runs down to the very edge. Does the gap look right, or still too much (or now
  too little)? Tap each tab near its foot: it opens. Scroll a long list to its end (an album, Your albums, Search's
  results): the last row clears the bar, with no gap and nothing under it; add a song to the queue: its notice sits just
  over the bar. In Search, tap the field: the keyboard comes up over the bar, as before, and the bar is back in its
  place once it goes. At the largest text size, the words still clear the home indicator. Swipe deadwax away in the
  app switcher and open it again: from the first frame the tabs are in their place, never over the home indicator,
  even for a moment. If you can, an SE: a small margin under the words, not flush with the edge.

### Actual corners' checks (251-252)

**Not done yet.** These come with the build that takes every squared corner to a true corner and draws the transport
and the Library's icon sharp (still app 0.13 (13)).

- **251 Square corners.** **Not done yet.** Look for any rounding left on what was squared: covers (an album's page, Now Playing, the
  Library's tiles, the rows, the play bar's), the album page's Play, the pills, the badges (New, Requests' count),
  Find's field, the notice, the first ask, the sign-in's fields, the EQ's Paste, Settings > Downloads' bars, and on
  Now Playing the speed chip on the cover off 1x (the look button at the top right is a word with no box since
  R4b, so it has no corners). Every corner is a point. Say if any reads badly square - Play's light line along its top, a badge
  over the Requests icon. Still round, as they should be: the dots, your avatar, artists' pictures, the rings, the
  sliders' knobs. Still slightly
  rounded, as hardware: the turntable's plinth and the speed readout's well at its bottom right - say if you'd rather
  they were square too.
- **252 Sharp glyphs, and the Library icon.** Play, pause, next and previous have sharp points and square bars,
  the same size as before: the play bar's Play/Pause, Now Playing's three, the album and playlist pages' Play,
  Requests' ▶, Search's ▶ beside a song, and Debug's. Tap Play/Pause on each: it turns between the two with a short
  fade. The Library tab's icon is a square stack with sharp corners, the same size and weight as Search's, Requests'
  and Settings' beside it, in the accent when the Library is shown and grey when not. At the largest text size, all of
  them grow as the words do; hold a finger on Play/Pause in the play bar and on the Library tab: the large view
  shows the sharp glyph. With VoiceOver, each still reads its name ("Pause", "Next", "Library").

### Album info's checks (260-270)

**Not done yet.** These come with the build that adds [Album info](#album-info) (still app 0.13 (13)). No server
change is needed: it works with the deadwax you already run.

- **260 From an album's •••.** Open an album of FLACs (a 24-bit one if there is one) and tap the top •••: the last part
  of the menu has **Album Info** with an ⓘ - above Edit album (Edit in the web app before Phase 8), as an admin. Tap
  it: a sheet with the cover, title and artist, then **Quality** ("FLAC · 24-bit / 96 kHz · all 10 songs", Bitrate,
  Channels "Stereo"), **The
  Album** (Songs, Length, Size) and **On This Phone**, at once. Then, after a moment of "Reading the album's
  files…", **The Release** and **MusicBrainz**. Does the reading line show for long? **Done** closes it. A song's
  ••• has no Album info.
- **261 The format, against the files.** For the same album, compare Format and Bitrate with the web app's Debug or
  the files on the server: the depth and rate are the files' own, and the bitrate is about what Navidrome says
  for a song of it (Info's Debug). An album of MP3s says "MP3 · 320 kbps" (or "MP3 · 245 kbps on average" for a
  VBR one), never a bit depth, and no Bitrate line under it. An album bought from iTunes (AAC in .m4a files) says
  "AAC · 256 kbps" (or "AAC · 259 kbps on average"), never "M4A" and never "16-bit / 44.1 kHz"; an ALAC album, if there is one, "ALAC · 16-bit / 44.1
  kHz" with a Bitrate line.
- **262 A mix.** An album whose songs differ - some 16-bit and some 24-bit, or FLAC and MP3 - says the commonest
  first ("FLAC · 16-bit / 44.1 kHz · 8 of 10 songs") with the others under it, each "N of 10 songs".
- **263 The release, from Picard's tags.** Open an album tagged by MusicBrainz Picard and compare The release with
  its page on MusicBrainz (This Pressing on MusicBrainz): Media ("CD", "2×CD", 12" Vinyl), Label, Catalogue
  number, Barcode, Country, Released, First released (only when it differs), Type, Status, Genres. Say any line that is
  missing or reads oddly - and whether anything shows as "Unknown" or empty (nothing should). Then an album deadwax
  downloaded and filed: Media (a 2-CD set "2×CD", never "2×CD + CD"), Country and Catalogue number, and Added "…,
  downloaded by deadwax". And an M4A album deadwax filed, if there is one: Country, but no Media or Catalogue number.
- **264 A box set.** An album of two or more discs: Discs "2", each disc's line ("Disc 2 · Live at Wembley · 3 songs"
  when it has a title), Media "2×CD" or "CD + DVD-Video". One kept as a folder per disc: as an admin, On the server
  says **Folders**, each on its own line.
- **265 Copy and MusicBrainz.** Tap Copy beside Release: the button is a tick for a moment; paste in Notes - the id
  whole, nothing else. The same for Barcode and (as an admin) the Folder. Tap **This Pressing on MusicBrainz**:
  Safari opens musicbrainz.org's page for that release, beside the app; back in the app the sheet is still open.
  **Every Pressing on MusicBrainz** opens the release group's page, its other pressings listed.
- **266 Offline.** Turn off Wi-Fi and WireGuard, open a downloaded album and its Album info: Quality, The album, and
  On this phone "All 10 songs · 412 MB" (or "3 of 12 songs · …"); The release with only what the album says itself
  (the label, the year, the genre), and "The rest shows once deadwax is back." Turn the network back on with the sheet
  open: the rest arrives without closing it. Open it online, and turn the network off while "Reading the album's
  files…" shows: the reading line goes, and "The rest shows once deadwax is back." takes its place - never a spinner
  left turning.
- **267 From Info.** Play an album, open Now Playing's ••• > Info: under the album's card, **Album Info**. Tap it: the
  same lines, pushed inside Info; its Back returns to Info. Leave it open until the song changes to another album's
  (or skip to one): the page stays on the album you opened it for, and Back shows Info for the song now playing. Then
  play a playlist and do the same for a song of it: Songs and Size are the whole album's, not the playlist's songs
  of it.
- **268 Someone else.** With logins on, signed in as someone who isn't an admin: no On the server, everything else
  the same. With logins off (if you can try it), the release lines still come.
- **269 A big one, asleep.** Let the server's disks spin down (leave it an hour), then open Album info for the
  biggest box set: how long "Reading the album's files…" shows before The release appears - and whether it ever says
  "The album's files couldn't be read just now." instead. And an album you know isn't matched to MusicBrainz: "deadwax
  doesn't know where this album's files are, so nothing was read from them.", quietly, under the rest.
- **270 The largest text, and VoiceOver.** At the largest text sizes every line wraps, nothing cut off, the Copy
  buttons beside their ids and the arrows beside the links growing with them. With VoiceOver: each line reads as one
  ("Format, FLAC · 24-bit / 96 kHz · all 10 songs"); a Copy button reads "Copy release, button" and says "Copied";
  a link reads "This Pressing on MusicBrainz, button, Opens in Safari."

### The cover full screen's checks (271-278)

**Not done yet.** These come with the build that lets Now Playing's cover open full screen (still app 0.13 (13)).

- **271 A tap, or a drag.** Play something and open Now Playing. Tap the cover: it fades in full screen on black, the
  status bar gone, **✕** at the top right. Close it. Now drag down on the cover: Now Playing follows your finger from
  its first few points, with no catch or jump as it starts, and closes as it always has; the cover never opens. Drag
  it down a little and let go: it springs back, and the cover doesn't open. A tap with a slight wobble still opens it
  (a drag is Now Playing's after 6 points). Does a slow drag that starts very gently ever open the cover instead? With
  Lyrics on, and with the turntable, tapping their place opens nothing, and the record and the lyrics scroll as before.
- **272 The full size, and covers that aren't there.** Open a cover you know is large in its file (a scan of 3000
  pixels or more): Now Playing's cover shows at once, then sharpens a moment later without moving or jumping. Zoom
  right in: the detail holds. Close and open it again: it sharpens almost at once, with nothing fetched again. Over
  WireGuard, the same, slower. With Wi-Fi and WireGuard off, a downloaded album's cover still opens, at Now Playing's
  sharpness. An album with no art of its own shows Navidrome's placeholder on Now Playing: a tap opens the placeholder
  full screen, as it's drawn. While a cover is still loading, or if it couldn't load (the grey square), a tap opens
  nothing; with VoiceOver a double-tap says "The cover hasn't loaded."
- **273 Pinching.** Pinch to zoom in: it zooms about your fingers and stops at a sensible most - about 3 times for an
  ordinary cover, more for a big one - with a small spring past it. Pinch it smaller than the screen: it springs back.
- **274 Double-tap.** Double-tap near a corner of the cover: it zooms in on that corner. Double-tap again: back to the
  whole cover. Both slide smoothly (at once with Reduce Motion on).
- **275 Panning.** Zoomed in, drag around: it follows, carries on a little when flicked, and stops at each of the
  cover's edges - no black opens past them, and it never pulls past an edge and springs back. Does stopping dead at an
  edge feel right, or would Photos' little spring be better?
- **276 Closing.** Not zoomed, drag the cover down: it follows your finger and the black fades; let go a short way down
  and it springs back; let go further (about a thumb's length), or flick it down, and it fades away to Now Playing just
  as you left it. As you drag, does Now Playing show through the fading black, or is it black behind? Zoomed in, a drag
  down moves around the cover instead and never closes it. **✕** closes it. At the largest text size (Settings >
  Accessibility > Display & Text Size > Larger Text), **✕** is a little bigger and its cross sits inside its square.
- **277 VoiceOver.** On Now Playing, the cover reads "Cover of Dummy - show full screen, button"; a double-tap opens it.
  Full screen, **Close** reads "Close, button" and the picture "Cover of Dummy, by Portishead, Not zoomed, adjustable,
  image". Swipe up: "Zoomed 2 times", then twice that, up to the most (3 times for most covers); swipe down goes back,
  to "Not zoomed". Zoomed, a three-finger swipe moves about it and says where ("Showing the top left of the cover");
  at an edge it says there's no more. The two-finger Z closes it, from the picture and from Close.
- **278 The music, and what happens behind it.** Open, zoom and close the cover a few times while a song plays: the
  song plays on with no gap or glitch, and the lock screen and Control Center don't change. Turn Lyrics on and play a
  song that has none, so the cover shows; open it full screen and let the song end, or skip from Control Center: the
  viewer stays up, on the cover you opened, until you close it - then Now Playing shows the new song (and its lyrics,
  if it has some). With the cover full screen, share an EQ file to deadwax from Files: the viewer goes and the EQ opens
  with the file's preview.

### The index during a fling's checks (279-281)

**Not done yet.** These come with the build that lets the Library's index beat the list's momentum (still app 0.13
(13)).

- **279 Albums, mid-fling.** In Library > Albums, sorted by Title, flick the list hard so it glides. While it's still
  moving, touch a letter on the index at the right: the list stops dead and is at that letter at once, with one tick.
  Slide on along the index: it follows letter by letter, a tick each. Try it a few times, early in the glide and near
  its end, and at the bottom of the list as it bounces. Does the first touch ever miss - a tick but no jump, or no tick
  at all? The same in the grid and as a list (••• > **Show as List**). The index needs 50 albums or more.
- **280 Artists, and the years.** The same in Library > Artists, ordered by Name. Then Albums ordered **Year, Newest
  First** and **Year, Oldest First**: flick it and touch a decade: it stops and jumps there.
- **281 At rest, and the rest.** With the list still, the index jumps as before. Pull down at the top: the pull to
  shuffle still shuffles. Flick the list and touch the list itself (not the index): it stops where it is, as it always
  has. Swipe back across the Library's pages: nothing changed. With VoiceOver, flick the list with three fingers and
  double-tap a "Jump to" letter: it lands there.

### Pull to shuffle on an album and a playlist's checks (282-288)

**Partly done (15 Nov).** These come with the build that adds pull to shuffle to an album's page and a playlist's
(still app 0.13 (13), 267ea8f). No server change is needed. On it, James: "pull to shuffle works on albums and
playlists too" - the heart of 282 and 283. Their details (the graphic's place at your text size, Edit on a playlist)
and 284-288 are not done yet.

- **282 An album.** Open an album and, at the top of its page, pull down slowly: above the cover the ring fills and the
  mark grows and turns, "Pull to shuffle". At the line: a tick, the purple disc, "Release to shuffle". Push back up a
  little: the ring again, no tick; down again: another tick. Let go armed: "Shuffling", and the album plays shuffled,
  as its **Shuffle** button plays it - Shuffle on in Now Playing, only this album's songs in Up Next. Let go before
  the line: nothing plays. Does the graphic sit in the gap above the cover, clear of the bar at the top, at your text
  size? Does the music start the moment you let go?
- **283 A playlist.** The same on a playlist's page: it plays the playlist shuffled, each song as itself (Now
  Playing's cover and Go to album are the song's own album). Tap **Edit** and pull: nothing shows and nothing plays.
  Done (or Cancel), and it pulls again.
- **284 Nothing to play.** Open an album and pull at once, while it's still loading (WireGuard over mobile data
  helps): nothing shows, nothing plays. An empty playlist: the same. An album that couldn't be loaded says why, with
  **Try Again** under it: tap it and the album comes (or says why again); the pull shows nothing meanwhile.
- **285 Offline.** Turn on Airplane Mode. Open an album with only some of its songs on the phone and pull: "Pull to
  shuffle the songs on this phone", and only those play, shuffled. An album you had open before going offline with
  none of it downloaded: the ring fills but never turns purple, "Nothing on this phone to shuffle", and nothing plays.
  The same on a playlist. Back online, an album gone from the collection with songs on the phone says "the songs on
  this phone" too.
- **286 Refresh.** A pull no longer refreshes either page. An album's top •••: **Refresh** at the end. Change the
  album in the web app (its Edit), then ••• > Refresh: the change shows. A playlist: add a song to it in the web app,
  then ••• > Refresh: it's there. Offline, ••• > Refresh checks whether deadwax is back.
- **287 Nothing else changes.** On an album, swipe in from the left edge - at the top and scrolled down - it goes back,
  and nothing plays. The top ••• and a song's ••• open as before; Album info opens and closes. Scroll the songs and
  fling back to the top: the bounce shows nothing and never shuffles. Pull to the purple disc, then pull down
  Notification Center (or take a call) before letting go: nothing plays. A song's tap plays from it, as before.
- **288 VoiceOver and Reduce Motion.** VoiceOver doesn't read the graphic: the page's **Shuffle** is the way there.
  With Reduce Motion on, the mark doesn't grow or turn, and the states change at once, as on the Library.

### The artist's albums you don't have's checks (300-309)

**Not done yet.** These come with the build that lists an artist's albums you don't have on their page in the
Library (still app 0.13 (13)). Compare each with the same artist's page in the web app.

- **300 Their albums among yours.** In Library > Artists, open an artist with albums on MusicBrainz you don't have.
  Your albums show at once, as before; a moment later their others come in among them, newest first, each with its
  cover, its title and "2008 · not in your library", with no tick. The web app's page for them: the same albums of
  theirs, in the same places among yours. (Yours keep their own titles and years on the phone; the web app shows
  MusicBrainz's.) Is any album listed twice, or one you have listed as one you don't?
- **301 Yours as they were.** Your albums keep their lines and ticks; tap one: its page. **Play** and **Shuffle**
  play only your albums, and the line under them counts only yours ("Plays the 3 albums you have"). Tap one of
  theirs: the album you don't have's page, with its pressings.
- **302 Studio only.** At the end of the Albums heading, **Studio Only** is on. Turn it off: their live albums,
  compilations and the like join the list ("1998 · Live album · not in your library"), the list on screen until
  they're in. Search for the same artist and open their page from Search's MusicBrainz artists: Studio only is off
  there too. Turn it back on.
- **303 Nothing jumps.** Open an artist you haven't opened since the app started: as their albums come in, does
  anything you're looking at jump, or a row appear and then go? Over WireGuard, scroll down to your albums before
  theirs come in: does the row under your finger stay put? Does the Albums heading keep its height as Studio only
  appears? Go back and open the artist again: everything is there at once.
- **304 One you have elsewhere.** If you have an album filed under another artist (a collaboration, a different
  spelling) that MusicBrainz lists as theirs: it's ticked, "in your library"; tap it: the row spins, then your
  album's page. Tap it and switch tab before it opens: nothing opens there, nor when you come back.
- **305 An artist MusicBrainz doesn't know.** An artist with no MusicBrainz tags in their files (and none in
  Navidrome): the page is as before - your albums, no Studio only, nothing said about the rest.
- **306 When MusicBrainz is away.** If MusicBrainz can't answer (it goes away for minutes at a time): under your
  albums, once, "Their other albums can't be shown right now - try again in a few minutes." and **Try Again**; your
  albums still open and play. Pull down to refresh: it asks again.
- **307 Offline.** With the page open, turn on Airplane Mode: their albums leave the page, and Studio only and the
  line under the list go too; your albums stay as before (dimmed if nothing of them is on the phone). Turn it off:
  their albums come back.
- **308 Someone else's.** With logins on, an album as in 304 that someone else has, not you: "in the collection", with
  no tick. With logins off, the same album is ticked, "in your library", as every album of yours is.
- **309 VoiceOver.** A row of theirs reads its title and line ("Third, 2008 · not in your library"); Studio only says
  whether it's on. Before their albums are known, VoiceOver doesn't find Studio only.

### Settings' checks (310-319)

**Not done yet.** These come with the build that makes You into Settings, a list of pages with a menu for each
choice (still app 0.13 (13)). No server change is needed. Compare the choices with the web app's Settings.

- **310 The tab.** The fourth tab says **Settings**, with a gear, and its first screen is titled Settings. VoiceOver
  reads it as "Settings"; holding a finger on it shows the gear and "Settings" large. Nothing calls the tab You any
  more: an album's download menu, waiting for Wi-Fi, says "Download over is Wi-Fi only - in Settings > Downloads.",
  and Choose a source with Lossless only and nothing lossless says "You can change it in Settings, under Getting
  albums."
- **311 The first screen.** Top to bottom: you (the avatar and your name, or "No sign-in needed"); **Getting
  Albums**, **Playback** and **Downloads** (its size at the right); Manage's rows, if you may look after deadwax;
  then **Account** (with logins on only), **This Phone** - at its right the name or IP of deadwax's address: is it
  the address's? - and **About**, "0.13 (13)" at its right. Each opens its page, with **Back** and the
  edge swipe home again; Manage's rows have their arrow, each opening the app's own page (Safari, before Phase 8).
  Pull the first screen down: it asks deadwax again (no spinner left behind).
- **312 Getting albums' menus.** Open Getting albums: **When I tap Get**, **Quality floor** and **Format**, each one
  row with its choice at the right. Tap Quality floor: a menu of Any, 320 kbps, Lossless and 24-bit, the chosen one
  ticked; choose Lossless and the row says Lossless at once. The web app's Settings says Lossless too. Change Format
  in the web app, then open Getting albums again: the web app's choice shows. Change it once more in the web app and
  pull the page down: it shows. **Confirm before cancelling** is still a switch, and the ✕ in Requests follows it.
- **313 Before deadwax answers, and offline.** Turn on Airplane Mode and open Getting albums: the three rows are
  dimmed and don't open, what was chosen still shows, and "Getting albums works once deadwax is back." is under them.
  Turn Airplane Mode off with the page open: the rows come back, and a choice changed in the web app meanwhile shows.
  Over a slow connection (WireGuard on mobile data), straight after opening the app: do the rows show nothing chosen
  until deadwax answers - never a default?
- **314 Playback's menus.** Open Playback: **Gapless** On; **Now Playing opens as** a menu of Cover and Turntable;
  **Pause winds the record down** a switch; **Normalization** a menu of four; **EQ**. Choose Turntable, then open Now
  Playing: it opens on the turntable. Choose **By Album**: the first line under it says "Every song at its album's
  level, even when it plays on its own or in a playlist.", then the FLAC note and "This is kept on this phone.
  Normalization changes from the next thing you play." Play an album: Info's Normalization says "Album volume
  matching". **EQ** opens the EQ for the output playing, and Back comes back to Playback.
- **315 Download over.** Settings > Downloads: **Download over** is one row now, "Wi-Fi Only" at its right, a menu
  like Storage limit above it. Under it: "Downloads use Wi-Fi alone - never mobile data, a hotspot or Low Data
  Mode.", then what the phone is on now. On mobile data with a download waiting for Wi-Fi, choose **Wi-Fi and
  Cellular**: the line under it changes, and the download starts.
- **316 Account, This phone and About.** With logins on, Account: **Change Password**, then **Sign Out** with your
  name; Sign out from the page signs you out - every page goes and the sign-in shows. This phone: the whole address,
  **Change Address**, and **Debug** for an admin alone (signed in as someone who isn't one: no Debug). About:
  deadwax's version, Logins for an admin, App 0.13 (13). With logins off there's no Account row.
- **317 About, when deadwax didn't answer.** Stop deadwax (or turn on Airplane Mode) and pull the first screen down,
  then open About: deadwax's version stays the one it last gave, with why it didn't answer under it. Start deadwax
  again (or turn Airplane Mode off) and pull About down: the note goes.
- **318 Back up.** Open Settings > Playback > EQ, then tap **Settings** in the tab bar: the first screen. At a large
  text size, scroll the first screen down and tap Settings again: its top. Library, Search and Requests do as they
  did.
- **319 VoiceOver and text sizes.** With VoiceOver, each menu row reads its name and its choice ("Quality floor,
  Any"), Normalization and Download over adding what the chosen one does; a double tap opens the menu, and choosing
  reads the new choice. A row that can't be used is read as dimmed. At the largest text sizes, does each row's name
  and choice still show whole (wrapped, never over each other)? Do This phone's and About's values on the first
  screen stay clear of their names?

### Edit album's checks (320-329)

**Not done yet.** These come with the build that brings [Edit album](#edit-album) into the app - Phase 8's first part
(still app 0.13 (13)). No server change is needed: deadwax 2.1.28 or later sends the library without its tracks, which
an older one sends whole - slower, the same. Use deadwax's plain
`http://` address, on the home Wi-Fi and over WireGuard with Wi-Fi off, as an admin unless said. Compare each with the
same album's Edit in the web app.

- **320 Edit album is the app's.** An album's top ••• ends with Album info, **Edit Album**, Refresh - nothing opens
  Safari. It opens a sheet titled Edit Album: the cover, name, artist, the folder's path, then Release, Tags, Artwork,
  Lyrics and Delete album…. Artwork, Lyrics and Delete album… still open the album in the web app (the line under
  them says so); Release opens a page in the sheet, and so does Tags since the build after it (330), and Artwork and
  Lyrics since the one after that (335).
- **321 The folder.** An album kept as one folder per disc shows a **Folder** menu with each disc's folder; choosing
  another opens the editor on it. Settings > Manage > **Edit an Album** opens Choose the folder: type part of a name,
  the list narrows (the line over it says how many), pick one - Edit album opens for that folder.
- **322 What's wrong.** An album in Needs a look shows its issues with their hints under Needs a look. **It's Fine as
  It Is**: "Marked fine: …" with **Ask About It Again**; the web app's Needs a look no longer lists it. Ask about it
  again: it's back, in both.
- **323 Choose a release.** Release > the release row: a list of pressings, the album's own among the first and marked
  Current. Pick another: a spinner on its row, then back on Release with the fields filled in. Within a second of
  typing in a field, What Apply does changes.
- **324 Apply, with Navidrome.** Pick a pressing that renames the folder: What Apply does says the folder's new path
  and that it renames once Navidrome has scanned. Apply: the button says "Applying, waiting for Navidrome", then what it
  did. The album page behind the sheet shows the new pressing; Navidrome still has its plays and stars. If its id
  changed, the album page is the new one (and VoiceOver says so).
- **325 Locked mid-apply.** Start an apply that waits and lock the phone at once. Unlock after a minute: does it say
  what it did, or "deadwax may have finished this - looking again" - and never offer the same Apply again? Does the web
  app show the album as applied?
- **326 Covers.** Release > **Compare Covers…**: the folder's and the release's side by side; a tap opens one full
  screen. **Replace Your Cover with This One** (since 649; **Replace cover only** before): "Replaced your cover (…)
  with this pressing's.", the header's cover changes, and so does the album page's after a moment.
- **327 Typed work.** Type in a field, then swipe the sheet down: it stays. **Close**: "Discard changes?" - Keep editing
  keeps what you typed; Discard closes it. During an Apply, Close is dimmed.
- **328 Out of reach mid-edit.** With the editor open on Release, turn Wi-Fi and WireGuard off: the amber line at the
  top, Apply dimmed, the fields as you typed them. Turn them back on: "Working out the changes…" again before Apply
  comes back. Turn them off again the moment Edit album has opened, before Choose a release has its list (it says the
  search didn't work); turn them back on: the list comes without a pull. Open Edit album with deadwax out of reach:
  "Managing needs deadwax. This opens once it's back." - and it opens by itself when deadwax is back.
- **329 The largest text, and VoiceOver** across the sheet, Release, Choose a release, Changes and Choose the folder:
  every word whole, wrapped rather than cut off; each folder and pressing read as one line (a pressing with Current
  and its track count), the header as a heading, the Folder menu its choice, and the Discard question's two buttons.

### Edit album's Tags checks (330-334)

**Not done yet.** These come with the build that brings Edit album's [Tags](#edit-album) into the app - Phase 8's
second part (still app 0.13 (13)). No server change is needed: any deadwax the first part works with. As in 320-329:
deadwax's plain `http://` address, on the home Wi-Fi and over WireGuard with Wi-Fi off, as an admin; compare each with
the same album's Tags in the web app.

- **330 Tags.** Edit album > **Tags**: "Reading the files…", then every track in running order - on a set a section
  for each disc and numbers like "2-04"; a guest artist's track shows them under its title. **Select**, tick three:
  "3 of 12 selected", and **Edit 3 Tracks…** at the bottom opens Edit tags with the fields they share filled in and
  those that differ saying "Several values" ("Differs between tracks - left alone, each keeps its own"); tap into one
  and out again without typing: it still says "Several values", never "Will be removed", and nothing is worked out.
  **Select every track**, then **Deselect every track**; **Done** clears the ticks, and with none ticked the button is
  **Edit All Tracks…**.
- **331 A genre for all.** Edit all tracks…, type a genre: within a second What would change lists each file's change,
  its genre now struck through and the new one under it; a field left at "Several values" changes no file's own.
  **Apply**: "Saved 12 files." with "Reading the files…" under it - not the old genre in the field - then the fields
  again, with the new genre, and Navidrome - and the web app's Tags - shows it. Again, locking the phone
  the moment you tap Apply: unlocked, does it say what it did, or "deadwax may have finished this - looking again" -
  and never offer the same Apply on the old preview?
- **332 Remove and undo.** Empty a field the track has (Composer, say): "Will be removed" under it, and the preview says
  "removed". **Undo** puts back what the files say, and the preview goes. Turn Wi-Fi and WireGuard off with a field
  typed over: the amber line, Apply dimmed, what you typed kept; back on, the files are read and worked out again
  before Apply comes back.
- **333 Refused as typed.** Type "July 2022" into **Year**: the field says why in amber, "Fix the marked field first.",
  nothing is worked out and Apply is dimmed; "2022-07" puts it right. ("2024-13" is taken, by deadwax too: neither
  checks the month.)
- **334 A track's page.** Tap a track: where it sits ("Track 3, disc 2 of 2 · 4:07 · FLAC"), its tags, its audio, its
  MusicBrainz ids, its file and **All Tags in This File** - the same as the web app's track view - and a track with a
  picture inside it lists it ("Front cover", its size once it has loaded), a tap showing it full screen. **Edit This
  Track…** opens Edit tags for that track alone. With the largest text and VoiceOver: each track row read as one
  ("Track 3, Title, Artist"), each picture row as "Front cover - see it full size", Undo with its hint, every word
  whole.

### Edit album's Artwork and Lyrics checks (335-337)

**Not done yet.** These come with the build that brings Edit album's [Artwork and Lyrics](#edit-album) into the app -
Phase 8's third part (still app 0.13 (13)). No server change is needed: any deadwax the first part works with. As in
320-329: deadwax's plain `http://` address, on the home Wi-Fi and over WireGuard with Wi-Fi off, as an admin; compare
each with the same album's Artwork and Lyrics in the web app. Edit album's root now has Release, Tags, Artwork and
Lyrics as pages of its own, and only Delete album… opening the web app, "Delete album… opens the album in the web app,
in Safari, until the app has it." under it.

- **335 A missing cover.** An album matched to a release with no cover (Needs a look's "No cover art"): Edit album >
  **Artwork** says "No cover is saved with the album." over **Get Cover**. Tap it: "Getting the Cover…", then the
  cover shows here, on the root's header and - after a moment - on the album page, and the button has gone. An album
  whose release has none on the Cover Art Archive: "The Cover Art Archive has no front cover for that release." and
  **Look Again**. An album with a cover: tap it for full screen; "To replace it, … (Compare covers…)" opens Compare
  covers. An album with no release: "To get a cover, first match the album to a release on the Release page." opens
  Release.
- **336 CD art.** An album matched to a release with CD art on the Cover Art Archive (or with a fanart.tv key set):
  **Get CD Art**: "Getting CD Art…", then the pictures in the grid with their names - "disc.jpg", or one a disc - each
  opening full screen on a tap, and "deadwax never replaces CD art it saved." where the button was: there is no second
  Get. Does the web app's Artwork show the same pictures?
- **337 Lyrics.** An album with tracks missing lyrics: **Lyrics** says "8 of 12 tracks have lyrics saved beside them,
  as a .lrc." **Get Lyrics**: "Getting Lyrics…", then how many it saved ("Saved lyrics for 3 tracks (2 synced), 1 not
  on LRCLIB."), the line over it counting them and the root's row with it; the button says "Lyrics · 11 of 12". Play a
  track it saved them for, once Navidrome has scanned: Now Playing shows them. With every track done: "Every track
  has lyrics." Then, as 325: lock the phone the moment you tap Get lyrics on a long album - unlocked, does it say what
  it saved, or "deadwax may have finished this - looking again" with the count read again? While a Get runs, are
  Release's and Edit tags' Apply dimmed, and Close? With the largest text and VoiceOver: each CD art picture read as
  "disc.jpg - see it full size", the cover as "See the cover full size", every word whole.

### Edit album's Delete checks (338-342)

**Not done yet.** These come with the build that brings Edit album's [Delete album](#edit-album) into the app - Phase
8's fourth part (still app 0.13 (13)). No server change is needed: any deadwax the first part works with. As in
320-329: deadwax's plain `http://` address, on the home Wi-Fi and over WireGuard with Wi-Fi off; compare each with the
same album's Delete tab in the web app. **There is no undo**: delete only folders put in the library for these checks
(a test album filed from a download, or copied in), never one you want. Edit album opens the web app nowhere now -
Release, Tags, Artwork, Lyrics and Delete album… are all pages of its own.

- **338 Edit albums alone.** Signed in as someone an admin gave Edit albums but not Look after the library: Edit album
  has Release, Tags, Artwork and Lyrics, and Needs a look's issues - but no **Delete Album…** and no **It's Fine as It
  Is**.
- **339 What it deletes.** As an admin, a test album with a rip log or a cue sheet beside its tracks: **Delete
  Album…** says "Checking what's in there…", then its tracks and size ("12 tracks · 412 MB", as the web app's Delete
  tab says), "and 1 other file:" in amber over "rip.log", and - with logins on - who has it ("In your library and
  ana's: …", "Nobody has it in their library."). **Delete Permanently** is dimmed until all of that has shown. Open it
  with Wi-Fi and WireGuard off: the amber line, Delete permanently dimmed; back on, it's read again.
- **340 Delete.** **Delete Permanently**: "Delete Dummy?" and "There is no undo.", Delete in red and Cancel in bold -
  **Cancel** deletes nothing. Again, and **Delete**: "Deleting…", then the sheet closes, the album page goes back, and
  the Library no longer lists the album (pull down if it still does once Navidrome has scanned); nor does the web app's,
  and the folder has gone from the disk. An album kept as one folder per disc: deleting one disc's folder keeps the
  album page, which shows the other discs once Navidrome has scanned.
- **341 Downloaded, then deleted.** Download a test album to the phone, then delete it: its songs still play from the
  phone (find it under the Library's Downloaded), and its page says "This album isn't in the collection any more - the
  songs on this phone still play.", with only Remove Download.
- **342 Look after the library alone.** Signed in as someone with Look after the library but not Edit albums: Edit
  album has the header and **Delete Album…** only - no Release, Tags, Artwork, Lyrics or Needs a look. With the
  largest text and VoiceOver on the Delete page: every line whole, Delete permanently read as a button, and the
  question's Delete and Cancel.

### The artist tools' checks (343-348)

**Not done yet.** These come with the build that brings [the artist tools](#managing-an-artist) into the app - Phase
8's fifth part (still app 0.13 (13)). Artist images' pictures need deadwax **2.1.32** or later (`:experimental`):
an older one has no relay, and every picture shows as its name with why. As in 320-329: deadwax's plain `http://`
address, on the home Wi-Fi and over WireGuard with Wi-Fi off; compare each with the same artist's page in the web app.
Artist images and Move albums write into the library: use an artist whose pictures and folders you don't mind changing
(a test album filed under an old name, or copied in).

- **343 The artist's •••.** As an admin: an artist with albums has **•••** at the top right with **Artist Images…**;
  one the page can't say who is on MusicBrainz (no MusicBrainz tags in their albums, and none in Navidrome) has **Which
  artist is this?** too; one the library files under an old name as well as their name now (a test album tagged
  "Kanye West", with Ye's MusicBrainz id) has **Move Albums to Ye…**. Does each match what the web app's artist page
  offers? With Wi-Fi and WireGuard off, the ••• has gone; back, it's back.
- **344 Pictures.** **Artist Images…**: "Looking for pictures of …", then "Showing … (…)" and a section per slot, the
  best picture of each large. Does each picture appear, scrolling smoothly - none left blank? **Use another picture
  (N)**: the grid; tap one (it's ringed, with a tick), tap it again (not chosen). Choose a square image, **Save**:
  "Saved artist.jpg." (or the names it wrote), and the page's round picture is the new one; **In Their Folder Now**
  lists it. Do the same pictures show in the web app's Artist images? With no fanart.tv or TheAudioDB key set: the note
  about the keys, and only Wikimedia Commons' pictures. Choose another picture for a slot, then turn Wi-Fi and
  WireGuard off and on: once deadwax is back and has looked again, is your choice still chosen? Lock the phone the
  moment you tap Save: unlocked, does it say what it saved, or "deadwax may have finished this - looking again" and the
  folder looked at again? Open Artist images again after a save: is the new picture shown, not the old one?
- **345 Replace.** With a square image already in their folder, choose another and **Save** with **Replace pictures
  that are already there** off: "Nothing needed writing.", and the folder's picture is the one it was. On, Save again:
  the new picture is in the folder and on the page. Choose something else, then Close: "Discard changes?" (Edit
  album's question), and a swipe down doesn't close it.
- **346 Which artist.** On an artist the page can't place, **Which artist is this?**: its note, then every artist going
  by the name, each with what tells them apart. Search other words: only the newest list shows. Pick one: the sheet
  closes, "You chose who this is, for this visit." under their name, their albums you don't have join the list, and
  **Artist Images…** shows that artist's pictures. Leave the page and open it again from the Artists page: still
  chosen until the app is closed (or you sign out).
- **347 Move albums.** On the test artist, **Move Albums to Ye…**: "Working out the moves…", then the note with
  **Ye/** in bold, **Albums That Move** - each folder, "→ Ye/…" and "12 tracks, 12 retagged" - and **Albums That Stay**
  with why. Does it list what the web app's Move albums lists? **Move 1 Album**: "Moving…" (Cancel dimmed, a swipe
  doesn't close it), then "Moved 1 album into Ye/." with what came with it, and **Done**. Once Navidrome has scanned,
  does it list the album under Ye alone, and the web app's page agree? The old name's page, if every album moved,
  says the artist isn't here any more. Then as 344, lock the phone the moment you tap Move: unlocked, does it say
  "deadwax had finished: …" with **Done**, or how many had moved with the rest offered to move again - never stuck on
  "looking again"?
- **348 Without the permissions.** Signed in as someone with neither Edit albums nor Look after the library: no
  **•••** on any artist's page. With Edit albums alone: Artist images… (and Which artist is this? where 343 had it),
  never Move albums. With Look after the library alone: only Move albums, and no ••• on an artist with nothing to
  move. With the largest text and VoiceOver: the ••• read as "More for
  this artist", each picture read with its name and where it's from ("…, from fanarttv") and "Chosen" on the one
  chosen, every line whole in all three sheets.

### Needs a look's checks (349-354)

**Not done yet.** These come with the build that brings [Needs a look](#needs-a-look) into the app - Phase 8's sixth
part (still app 0.13 (13)). No server change is needed: any deadwax the first part works with. As in 320-329:
deadwax's plain `http://` address, on the home Wi-Fi and over WireGuard with Wi-Fi off, as an admin unless said;
compare each with the web app's Needs a look (the desktop sidebar's Manage → Needs a look). Fixing and deleting write
into the library: use albums put in it for these checks (a test album filed from a download, or copied in).

- **349 The count.** Settings > Manage > **Needs a Look** has a number at its right: is it the web app's count beside
  Needs a look? With VoiceOver: "Needs a look, 3 albums" (the number it shows). Open an album from it, mark it fine,
  close Edit album and go back: is the number one less, without a pull? On Settings, lock and unlock the phone after
  marking one fine in the web app: does the number follow? Leave the app on the Library tab, mark another fine in the
  web app, then open Settings: the number follows as it opens. With nothing to look at, nothing at the row's right -
  and no tab ever shows the count. With Wi-Fi and WireGuard off, the number stays as it was.
- **350 The list and Show.** Open Needs a look: "Reading the library", then the same albums in the same order as the
  web app's All, each with the same chips (New, then its issues), headed "All · N". **Show** (top right): All, Newly
  added, each kind of issue and Marked fine, with the web app's counts. Pick Newly added: only the new downloads, the
  heading "Newly added · N", the menu's symbol filled. Pick Marked fine: the albums you marked fine, each saying so.
  Back to All. Pull down: "Checking the library…" under the heading while it's read, and no row moves when the line
  comes and goes.
- **351 Working through.** Tap the first album: Edit album, with ‹ (dimmed), "1 of N" and **Skip ›** at its foot.
  Skip: "2 of N", the second album, and ‹ is on; ‹ goes back to the first. Mark one fine (or apply a release): Skip
  becomes **Next Album ›**. On "2 of N", open a picture full size - Release > Compare covers, Artwork's cover, or a
  track's picture in Tags - and close it: ‹, "2 of N" and Skip are still at the foot, and Skip goes on to the third.
  Close: its row says **Marked fine** (or **Fixed**) in green and stays where it was; once the library has been read
  again, is it gone from the list - and from the web app's?
- **352 Looked at.** A test album filed from a download (New): open it from Needs a look and Skip past it (or Close).
  Once the list is read again, is it no longer New - in the web app too - and the count one less, if New was all that
  was wrong with it?
- **353 Not in Navidrome, deleted and gone.** An album Navidrome doesn't list (a folder Navidrome can't read, or
  before its scan) shows "Not in Navidrome" and opens by its folder. Delete a test album from the run (Delete album… >
  Delete permanently): Edit album stays up, saying "Deleted …", with Next album; its row says **Deleted**. In the web
  app, delete (or move) the album after the one open on the phone, then tap Skip on the phone: Edit album closes, and
  the list is read again.
- **354 Edits, reach, and who.** Type in a Release field, go back to Edit album's first page and tap Skip: "Discard
  changes?" - Keep editing keeps it, Discard steps on. On an album that needs a release, tap Apply on its Release
  page, then go straight back to the first page: ‹ and Skip are dimmed until the apply is done and the library has
  been read again - Skip then says Next album. Tap "It's Fine as It Is": the same, until the album has been read
  again. Wi-Fi and WireGuard off: the steps dimmed; on Needs a look the amber line at the top, the rows can't be
  tapped, and a pull asks nothing - back on, "Checking the library…" and the list read again. Open Needs a look from
  Settings while off: "Managing needs deadwax. This opens once it's back.", then the list once it's back. As a second
  person (logins on) on Needs a look, have an admin reset their password in People on the Mac (it ends their
  sessions): the sign-in comes over the app; lock and unlock the phone, Wi-Fi off and on - then sign in again: the list
  is read again, with no "Couldn't check the library just now." left over, and Settings' count is the web app's. As
  someone with Look after the library but not Edit albums: the top line ends "to see what it has, or to delete it." with
  "Fixing it needs Edit albums, which an admin hasn't given you."; an album opens with Delete album… alone. With the
  largest text and VoiceOver: each row read once ("The Slow Rush, Tame Impala, New, No cover art"), Show as "Show,
  All", the foot's "Previous album", "2 of 9" and "Skip", each step said ("3 of 9: …"), every line whole. With Reduce
  Motion on, rows don't slide.

### Library care's checks (355-360)

**Not done yet.** These come with the build that brings [Library care](#library-care) into the app - Phase 8's seventh
part (still app 0.13 (13)). No server change is needed: deadwax 2.1.28 or later rescans without the tracks, which an
older one sends whole - slower, the same. As in 349-354: deadwax's plain `http://` address, on the home Wi-Fi and over
WireGuard with Wi-Fi off, as an admin unless said; compare each with the web app's Library care (the desktop sidebar's
Manage → Library care). The runs write covers, CD art and lyrics into album folders: narrow them to albums put in the
library for these checks.

- **355 Rescan.** Settings > Manage > **Library Care**: the line at the top, then Rescan with the web app's totals
  ("7 albums · 87 tracks · 425 MB") and "Scanned … ago in …s". Tap **Rescan**: "Rescanning…" on the button and
  "Rescanning - reading every file again…" above it, then "Scanned just now", and the same totals as the web app's.
  Leave the page up a few minutes: does the age move on ("Scanned 2 min ago")? Change a tag of a test album in another
  program, Rescan: does Edit album show the new tag?
- **356 Fill in covers.** Narrow to a test album without a cover (its Get cover in Edit album not pressed). **Get
  Covers · 1**: the button says "Stop After This Album · 1 of 1" with a spinner, and "The screen stays on while a run
  is under way and this page shows." under it; then "Got 1 cover." (VoiceOver reads it), "Checking the library…" for a
  moment, and no Get covers button for it after. Does the album show its cover in the Library? With a run of several
  albums (Narrow to an artist with a few), tap Stop: "Stopping After 2 of 5", then "Got … Stopped at 2 of 5." Leave the
  phone untouched through a long run on the page: does the screen stay on? On another page, does it dim and lock as it
  usually does? Do the same with CD art and lyrics.
- **357 Narrow to.** Type an artist's name: "The runs act on 3 of 8 album folders: those matching "…"." and each
  run's count and words follow, as in the web app with the same words typed. Type something nothing matches: "No album
  folder matches "…".", and no button. While a run goes, the other two buttons are dimmed, with "One run at a time -
  this one can start once Covers has finished."
- **358 Locked mid-run.** Start a run of a dozen albums or more, then lock the phone. Unlock after a minute and open
  Library care: does it say "Stopped at N of M. It stopped as the app went to the background - Get covers carries on."
  - and N the album it was on, not fewer? Start again: is the count only the albums still without? The same switching
  to another app instead of locking. Start one, go back to Settings and to the Library tab, come back: is it still
  going (or done), its result there? Wi-Fi and WireGuard off mid-run: "… It stopped as deadwax went out of reach - Get
  covers carries on once it's back.", the amber line, nothing can be pressed - back on, "Checking the library…", then
  Start is offered again. Off and straight back on while "Checking the library…" shows: does Start still come back,
  rather than the note staying? As a second person (logins on), start a run, then on the Mac reset their password in
  People (it ends their sessions): the sign-in comes over the app - sign in again: "… It stopped as your session ended
  - sign in again, and Get covers carries on.", the library read again with no "Couldn't read the library just now."
  left over, and Start offered again. The same on In nobody's library: no "Couldn't read who has which albums." left
  once signed in again.
- **359 In nobody's library** (logins on). Under the runs, **In Nobody's Library**: tap it - the same count and the
  same first 20 albums as the web app's, Show all and Show fewer. With a flagged download (a download of a pressing
  whose folder already held another): its name, who asked and why, **Add for Them** and **Dismiss**. Add for them: the
  flag goes, and the people who asked have the album in their library (the web app's Your library, as them). Dismiss
  another: it goes. Press Dismiss on one already dealt with in the web app: "That has been dealt with already." With
  logins off there's no such row.
- **360 One part each.** As someone with Look after the library but not Edit albums: Rescan, and In nobody's library,
  no runs - the top line "Rescan reads every file of the library again - use it after changing tags in another
  program.". As someone with Edit albums but not Look after the library: the runs alone, no Rescan, no In nobody's
  library - and the Manage footer "Edit an album and Library care are the app's own; …" (or none, if those are their
  only rows). Take Edit albums away on the Mac during a long run, and leave the phone on Library care: deadwax refuses
  the next album and the run stops there, with nothing pulled down - with VoiceOver on, it says "… 1 failed - run it
  again to try it again. Stopped at N of M. It stopped: running it needs Edit albums, which an admin hasn't given
  you." - and Library care has no runs any more (or says it needs a permission, if they were all the person had).
  With the largest text and VoiceOver: each line read once, the run's button read with its count, every line whole.
  With Reduce Motion on, nothing slides.

### Server settings' checks (361-369)

**Not done yet.** These come with the build that brings [Server settings](#server-settings) into the app - Phase 8's
eighth part (still app 0.13 (13)). No server change is needed: any deadwax the first part works with. As in 355-360:
deadwax's plain `http://` address, on the home Wi-Fi and over WireGuard with Wi-Fi off, as an admin unless said;
compare each with the web app's Server settings (the desktop sidebar's Manage → Server settings) and Connections (a
section of the web app's Settings). These
change how the server runs: change only what you'll put back, and note each setting's value before you start.

- **361 The root.** Settings > Manage > **Server Settings**: the line about the compose file, then **Connections** -
  MusicBrainz, slskd and Navidrome, "Checking…", then each as the web app's Settings says it (Connected, Navidrome
  with its version). Then the organizing verdict, the web app's, and **Library**, **Downloads** and **Connections**,
  each group the web app shows under that tab, in its order. Is any group marked **Needs Attention** where the web
  app's tab has its dot? Tap **Check Again**: "Checking…", then the same. Stop slskd for a moment (only if you can):
  Check again says "Can't reach it" or "Not on Soulseek" under slskd, with the web app's sentence - press and hold it
  to select it. Start it, Check again: Connected. With VoiceOver: each row read once ("slskd, Connected").
- **362 A menu.** Open **Cover art** (or When a download fails): a setting with choices is a menu, its value the web
  app's. Pick another: the group's row and the setting say **Unsaved**, and the bar at the foot "1 unsaved change".
  **Save Changes**: "Saving…" on the button, then "Saved." (VoiceOver reads it), and "Set here" under it. Does the
  web app's page, read again, show the new value? Put it back the same way.
- **363 Changes across pages.** Change a setting in Cover art, go back, change one in Soulseek searches, go back to
  Settings, to the Library tab, then back to Server settings: both rows say Unsaved, the bar "2 unsaved changes" on
  every Server settings page. **Discard**: both gone. Make them again, and one **Save Changes** saves both. Type
  `abc` in `SLSKD_SEARCH_TIMEOUT` and save: "Not saved: SLSKD_SEARCH_TIMEOUT: expected whole seconds, 3 to 60 - 8 is
  the default" in red, nothing saved - the other change still Unsaved. Put the timeout right and save.
- **364 A secret.** Connections' `SLSKD_APIKEY` (or `FANARTTV_KEY`): "•••••••• (set)" in the field, never the key,
  and a secure field when you type (the keyboard has no suggestions). Type the same key again and save: "Saved.", and
  the field shows "•••••••• (set)" again, empty of what you typed. Does slskd still say Connected?
- **365 An address without its secret.** Change `NAVIDROME_URL` to another address (one letter different), and
  leave the password: under `NAVIDROME_PASSWORD`, "Type the password again to go with the new address - deadwax
  won't send the saved one to an address it wasn't entered for." Save: "Not saved: NAVIDROME_URL: type the Navidrome
  password again with the new address - deadwax won't send the saved one to an address it wasn't entered for", and
  nothing saved. Discard.
- **366 Revert to the environment.** A setting saved here (362's, before you put it back): "Set here", and **Revert
  to the Environment (…)** with the compose file's value. Tap it: "Will revert to the environment on save.", Unsaved,
  the bar "1 unsaved change". Save: "From the container environment" (or "From .env"), the compose file's value, and
  no Revert. Does the web app agree?
- **367 MusicBrainz's saved answers.** Open **MusicBrainz's saved answers**: the line is the web app's ("… answers in
  … MB saved, of 200 MB."). Tap **Clear MusicBrainz's Saved Answers**: "Clear MusicBrainz's saved answers?" with
  Clear and Cancel. Cancel: nothing changes. Clear: "Cleared. The next answers are asked of MusicBrainz again.", and
  the button dimmed with nothing to clear. Search for an artist in the app, come back: the line counts again. Change
  `MUSICBRAINZ_CACHE_PATH` without saving: "Save the new path first.", Clear dimmed. Discard.
- **368 Re-time saved lyrics.** Open **Lyrics**: **Re-Time Saved Lyrics** under the lead. Tap it: "Reading the
  Library…", then "Re-Timing 1 of N Albums · Stop After This Album" and "The screen stays on while it runs and this
  page shows."; it ends saying what it did, as the web app's would ("Re-timed … tracks, … already at this lead.").
  Change `LYRICS_LEAD_MS` without saving: "Save the new lead first.", the button dimmed - Discard. Start it again and
  tap the button: it stops after the album it's on ("… Stopped at 3 of N albums."). Start it and lock the phone:
  unlock, and does it say "It stopped as the app went to the background - running it again carries on."? As someone
  with Settings and the log but not Edit albums: "Re-timing needs Edit albums, which an admin hasn't given you." and
  the button dimmed.
- **369 Set up Navidrome.** Only if you can take Navidrome's address away for a moment (on a test setup, with logins
  off - with them on, signing in needs Navidrome too): in Server settings > Connections, note `NAVIDROME_URL`, clear
  it and save. On the Library tab (pull down if it still shows albums): "Connect Navidrome" with **Set Up
  Navidrome**. Tap it: the Connections page as a sheet, Navidrome "Not set up". Type the address back, and the
  password again (the note under it asks for it), and **Save Changes**: does the sheet go and the Library fill,
  without a pull? Again, but tap **Close** after typing: the sheet goes, and Settings > Manage > Server Settings has
  the changes Unsaved, ready to save. While a save goes, Close is dimmed and the sheet can't be swiped away. With the
  sheet up and something typed, turn Wi-Fi and WireGuard off: the sheet stays (it doesn't close as the Library's gate
  gives way), with the amber line, Save changes dimmed - your typing kept; back on, the settings read again and Save
  changes on, and saving it still closes the sheet as Navidrome answers. Tap Save changes and turn Wi-Fi and
  WireGuard off straight away: the sheet stays; if the save got no answer, once back "deadwax may have finished this -
  looking again", then "Saved." (or what is left to save). Signed in as someone without Settings and the log: no
  Server settings in Manage.

### Event log's checks (370-373)

**Not done yet.** These come with the build that brings the [Event log](#event-log) into the app - Phase 8's ninth
part (still app 0.13 (13)). No server change is needed: any deadwax the first part works with. As in 361-369:
deadwax's plain `http://` address, on the home Wi-Fi and over WireGuard with Wi-Fi off, as an admin unless said;
compare each with the web app's event log (the desktop sidebar's Manage → Event log) open on the Mac beside it.

- **370 Live.** Settings > Manage > **Event Log**: "Connecting…" under the bar, then "Live" with a green dot, the
  line about the page, and the lines newest first - the same lines as the web app's, in its order. Search for an
  album in the app (or tap Find on a request): do its lines arrive at the top as the search runs, at the same moment
  as on the Mac, without a pull? Leave the page open and quiet for two minutes: does it stay "Live"? With VoiceOver,
  each line is read once, its words first.
- **371 Levels and Copy.** Find an ERROR line and a WARNING line (a search slskd refuses, or a download that fails,
  makes one): the error's level and words red, the warning's amber, an INFO line plain. Each line's time is the
  phone's clock, as the Mac's page has it. Press and hold a line: **Copy**. Paste it into Notes: its time, level,
  part and words, as drawn. At the largest text size (Settings > Accessibility > Display & Text Size > Larger Text),
  a line's time, level and part stack over its words, nothing cut off.
- **372 Clear.** Tap **Clear** in the bar: "Cleared. New lines show here as deadwax logs them.", and Clear dimmed. Is
  the web app's log still full (reload it)? Go back to Settings, search for something, come back to Event log: only
  the lines since - none of what was cleared. Put the app in the background for a minute, search on the Mac, come
  back: the lines logged meanwhile are there, each once. The same with Now Playing opened over the page instead
  (the mini player), and put away.
- **373 Dropped.** With the page live over WireGuard, turn WireGuard off: within 45 seconds, "Lost the live feed -
  reconnecting…" in amber (and the amber line, if the app notices deadwax is out of reach), the lines kept. Search on
  the Mac meanwhile. Turn WireGuard on: "Live" again, and the Mac's search's lines are there - none missing, none
  twice. With VoiceOver: "Lost the live feed - reconnecting…" as it drops, unless the app's own out-of-reach line
  is said at that moment instead (then "Back online", and not "Live", as it returns) - never two said over each
  other. Signed in as someone without Settings and the log: no Event log in Manage.

### Change password's checks (374-378)

**Not done yet.** These come with the build that brings [Change password](#change-password) into the app - Phase 8's
tenth part (still app 0.13 (13)). No server change is needed: any deadwax the first part works with. Use deadwax's
plain `http://` address, on the home Wi-Fi, signed in as yourself (not the emergency `deadwax` sign-in), with the web
app open on the Mac as you too. You'll change your Navidrome password twice - to a new one, and back - so have both to
hand, and Amperfy's settings open to put it in there after.

- **374 The form.** Settings > Account > **Change Password**: the line with your name at the top, **Current
  password**, **New password** and **New password again**, then the plain-http note in amber and "Amperfy and any
  other app you use with Navidrome need the new password too." under them, and **Change**, dimmed. Type a new password
  of 4 characters in both new fields: "A password is at least 8 characters." under them. Make the two differ: "The two
  passwords aren't the same." Type your current password as the new one: "That's the password you have now - type a
  new one." Change is dimmed throughout. Does the password manager offer to fill Current password, and to suggest a
  new one? With VoiceOver: each field read once by its name. Turn on Airplane Mode: the amber line at the top, Change
  dimmed.
- **375 Wrong current.** Type a wrong current password and a good new one twice: **Change** - "Changing…", then
  deadwax's words in red, "That isn't your current password - …", the current field emptied with the cursor in it,
  the new ones kept. (With VoiceOver on, the cursor stays put and the words are read once.) Is your password unchanged
  - does the web app on the Mac still work, and Amperfy?
- **376 Changed.** Play an album. With the web app open on the Mac (and Amperfy signed in), type the right current
  password and a new one twice: **Change**. The page says "Password changed. Signed out of your other device - it signs
  in again with the new one. You're still signed in here." (or how many), every field emptied. Does the music play
  on, and does the app go on working - pull down the Library, open an album - without asking you to sign in? On the
  Mac, reload the web app: the sign-in, saying your password changed. Sign in there with the new one. Amperfy needs
  the new one too.
- **377 Downloads across it.** Start downloading an album of ten or more songs (Settings > Downloads shows them going).
  Mid-way, change the password (back to the old one, say). Does every song still download - the ones going at that
  moment carried on, none left waiting, no sign-in asked? Settings > Downloads afterwards: nothing waiting or failed.
- **378 Kill and reopen.** After a change, swipe the app away in the app switcher and open it again: still signed in,
  straight to the Library, no sign-in. Put the password back to the one you started with (Change password again), and
  in Amperfy.

### People's checks (379-387)

**Not done yet.** These come with the build that brings [People](#people) into the app - Phase 8's eleventh part
(still app 0.13 (13)). No server change is needed: any deadwax the first part works with. Use deadwax's plain
`http://` address, on the home Wi-Fi, with logins on, signed in as a Navidrome admin, with the web app's People open on
the Mac beside it. You'll make a throwaway account and remove it again: pick a name nobody uses ("phonetest").

- **379 Unlock.** Settings > Manage > **People**: the page, not Safari. "People changes Navidrome's accounts as you, …",
  **Your Navidrome password**, **Unlock** dimmed until something is typed, and the plain-http note. Does the password
  manager offer your password? Type a wrong one: **Unlock** - "Unlocking…", then "That isn't the password you signed in
  to deadwax with - …" in red, the field emptied with the cursor in it. Type the right one: the unlocked line, **Lock**
  and **+** in the bar, Everyone in Navidrome - the same people as the Mac's, you first - and Known only to deadwax if
  the Mac shows it. With VoiceOver, each row is read once.
- **380 A person.** Tap someone who isn't an admin: their page - their name and facts, then the five switches with
  their lines, and Reset password…, Make admin and Remove…. Tap your own row: the switches all on and dimmed, "Admins can
  do everything." and "That's you - change your own password in Settings → Account → Change password." under the
  changes, with no Reset password… or Remove….
- **381 Add a person.** **+**: the sheet. Type "Phone Test" as the user name: "A user name is lowercase letters, …"
  under the fields, **Make Account** dimmed. Type "phonetest", a display name, and a password of 4 characters twice:
  "A password is at least 8 characters." Fix it: **Make Account** - "Making…", then "Made phonetest. Tell them their
  user name, …" with deadwax's address, the form emptied and **Done**. Close it: phonetest is in the list, and in the
  Mac's People when it's read again.
- **382 Permissions.** Open phonetest: turn **Edit albums** on - **Save Permissions** comes on - and **Save
  Permissions**: "Saved - phonetest has them from their next tap." Reload the Mac's People: Edit albums ticked there.
  Turn **Look after the library** on: its amber line about deleting albums. Go back without saving and open phonetest
  again: the switch is as you left it, still unsaved.
- **383 Reset and the admin role.** On phonetest's page, **Reset Password…**: two new-password fields, the plain-http
  note; a good password twice, **Reset Password**: the sheet goes and "Done. phonetest is signed out of deadwax on 0
  devices …" on their page. **Make Admin**: the question, saying what it gives - **Make Admin**: "phonetest is an admin
  now.", the switches all on and dimmed. **No Longer Admin**: the question says they keep every library and what they
  had ticked - **No Longer Admin**, and the switches are back as they were.
- **384 Remove.** **Remove…**: what goes, what stays, "There's no undo. …" in red. Type "Phonetest": **Remove
  phonetest** stays dimmed; press Return: only the keyboard goes. Type "phonetest": **Remove phonetest** - "Removing…",
  then the sheet and the page go, and "Removed phonetest from Navidrome and deadwax." over the list, without them. The
  Mac's People agrees when read again.
- **385 Locked again.** Unlock, then leave People open and the phone alone (or locked) for 16 minutes: back on the
  page, Unlock People is there, not the list. Unlock again, and tap **Lock** in the web app on the Mac: that ends the
  Mac's unlock, not the phone's - the phone's list stays. Tap **Lock** on the phone: Unlock People at once.
- **386 Busy, and out of reach.** Unlock, open **+** and type a user name and two passwords, then turn on Airplane
  Mode: the amber line at the top, **Make Account** dimmed. Turn it off, close the sheet, pull down on People, open **+**
  again: the names are still there, the passwords not. Type them and make the account: while "Making…" shows, Close is
  dimmed and a swipe down doesn't close the sheet. Remove it again (384). Then **Lock**, type your password into Unlock
  People without tapping Unlock, open Now Playing from the mini player and put it away: the field is empty.
- **387 The largest text, and VoiceOver.** At the largest text size, every row, switch line and sheet wraps, nothing
  cut off. With VoiceOver: each person's row read once ("Ethan, ethan, Signed in on 2 devices, 3 albums in their
  library"), each switch with its line and whether it's on, and what each change said read once - nothing read while
  the sign-in is over the app.

### No way out to the web app's checks (388-391)

**Not done yet.** These come with the build that takes the last of the app's way out to the web app away - Phase 8's
last part (still app 0.13 (13)). No server change is needed. Sign in as an admin, with logins on, on deadwax's plain
`http://` address; 390 wants Wi-Fi and WireGuard off for a while. Nothing in these should open Safari unless it says
so - if Safari comes up anywhere else, say where.

- **388 Nothing opens Safari to deadwax.** Settings > Manage: tap **Edit an Album**, **Needs a Look**, **Library
  Care**, **People**, **Server Settings** and **Event Log** in turn - each pushes a page of the app's own, with Back,
  and no row has an arrow out at its right or a line under it about the web app; nothing is said under the rows. An
  album's top **•••**: **Edit Album** opens its sheet over the tabs, **Album Info** its own. An artist's top **•••**:
  **Artist Images…**, **Which artist is this?** and **Move albums to …** (where they show) each open in the app.
  Settings > Account: **Change Password** pushes its page, with no line under it. And, only if you can take
  Navidrome's address away for a moment on a test setup, the Library's **Set Up Navidrome** opens Server settings'
  Connections over the Library. Safari opens for none of them.
- **389 What still opens outside.** Album info's **This Pressing on MusicBrainz** and **Every Pressing on
  MusicBrainz** open musicbrainz.org's pages in your browser (Safari unless you've changed it); the foot of an EQ
  correction's page, **AutoEq on GitHub**, AutoEq's page there. Each time the music keeps playing, and coming back to
  the app finds the page you left. Is there anywhere else something opens outside the app? (The third link out,
  People's **Sharing deadwax**, shows only if logins are turned off on deadwax while the app is open, so it isn't a
  step here; deadwax's tests keep it to the guide on GitHub.)
- **390 Offline.** Quit the app from the app switcher and open it again, so nothing managing has been read yet; turn
  off Wi-Fi and WireGuard, then open each of Manage's rows: no row is dimmed, none opens Safari, and each page says
  "Managing needs deadwax. This opens once it's back." and asks nothing (Account's Change password shows the amber line
  at its top and **Change** dimmed). Open Server settings while still offline, then turn the network back on: it fills
  in by itself, without going back. Open Needs a look with the network on, then turn it off: what it shows stays, under
  "deadwax is out of reach - this is how it was, and nothing here can change until it's back."; turn it on again and
  the line goes by itself.
- **391 The largest text, and VoiceOver.** At the largest text size, go through Manage's six pages, Edit album's,
  the artist's sheets, Change password and People: every row and line wraps, nothing cut off. With VoiceOver, Manage's
  rows read as rows that open a page ("Needs a look, 3 albums"), never "Opens in Safari."; Album info's MusicBrainz
  links are the only ones that say "Opens in Safari.".

### Add to Queue's checks (392-403)

**Not done yet.** These come with the build that makes [Add to Queue](#adding-to-the-queue) the phone's one way to add
songs - a swipe right on a song, and the one item where every ••• had Play Next and Play Last (still app 0.13 (13)).
No server change is needed. Use an album of a dozen songs, headphones on; the web app keeps Play Next and Play Last.

- **392 The menus.** A song's ••• on an album's page: **Add to Queue**, then Add to a playlist… - no Play Next, no Play
  Last. The same on a playlist's page, All songs (or the Library's Songs page), Search's songs, and the ••• at the
  top of an album's and of a playlist's page. Its symbol is Play Last's (lines, an arrow at the foot).
- **393 The order.** Play an album from song 1. A song of another album, ••• > Add to Queue: "Added to Up Next: …"
  above the mini player; Up Next has it first under Playing Next - it plays next. Add two more: they follow it, in
  the order you added them, all before song 2. Next: the first you added plays; add another: it goes after the two
  still waiting, not straight after the one playing. Once the songs you added have played, the next one you add
  plays next again.
- **394 A whole album, a playlist, and nothing playing.** Another album's top ••• > Add to Queue: all its songs under
  Playing Next, in its order, after any you'd added. A playlist's top •••: the same. With nothing playing (a fresh
  start, or after the queue ended), Add to Queue on a song plays it at once - no line, the mini player shows it.
- **395 Swipe all the way.** On an album's page, swipe a song right as far as it goes and let go: a short tap you can
  feel, the row slides back, and "Added to Up Next: …" - just as its •••'s Add to Queue. There the swipe is iOS's own
  (as in Mail), so where "all the way" begins, and any tick on the way, are iOS's. Then on a playlist's page (the
  same), and on All songs and a song in Search (Top results and Songs), where the swipe is deadwax's: a light tick as
  you pass half the row, and letting go past it adds. Do all four look and feel alike - the purple out from the
  screen's edge, the symbol by the row?
- **396 Swipe part way.** Swipe a song a little way and let go: one purple Add to Queue button stands beside it. Tap it:
  added, and it closes, the purple shrinking back with the row. Swipe again a little, then tap the row: it closes, and
  nothing plays or opens. Again, then scroll: it closes. Again, then swipe another row: the first closes. Swipe an
  open row back left: it closes. On All songs and in Search, open one again and touch somewhere else - another song's
  •••, the search field, the tab bar: it closes as your finger goes down, and what you touched still works (the •••
  opens, the field takes the typing). On the Library's Songs page, open one and turn the page with the switch: it's
  closed when you come back. Then turn on Settings > Accessibility > Motion > Reduce Motion: on All songs and in
  Search the row opens and closes at once, without sliding.
- **397 Nothing else changes.** On each of those lists, flick up and down starting on a song: the list scrolls, no row
  slides, nothing is added. A song's tap and its ••• work as before. On an album's page and All songs, swipe in from
  the very left edge: it goes back, nothing added. The pull to shuffle on an album, a playlist and the Library still
  shuffles. Up Next's rows and the Library's grids have no swipe.
- **398 The Library's Songs page** (logins off, Songs not the first page). A swipe right that starts on a song adds
  it; one that starts at the very left edge of the screen turns back to the page before; a swipe left anywhere turns
  to the page after (if there is one). Is that how you'd want it, or should turning the page win there?
- **399 Offline.** Turn on Airplane Mode. An album with only some songs on the phone: a dimmed song has no swipe and
  no Add to Queue in its •••; a song on the phone swipes and adds. The album's top •••'s Add to Queue adds only the
  songs on the phone.
- **400 VoiceOver.** Focus a song itself (not its •••) on an album's page, a playlist's, All songs and Search, and
  swipe up or down through its actions. On All songs and in Search you should hear **Add to Queue** once. On an
  album's and a playlist's page you should hear it at least once, among the song's download items (Download,
  Remove Download…); you may hear it twice there, one deadwax's and one iOS's own from the swipe - either adds the
  song once. Tell me if it's twice, or if the ••• has one too. Whichever you choose, it adds the song and VoiceOver
  reads "Added to Up Next: …". Settings > Playback > Normalization, Automatic's line: "… a song you add with Add to
  Queue …".
- **401 After going back.** Play an album of six or more to song 5, add a song **a**, then **b** (Add to Queue), and
  press Previous within its first seconds: song 4 plays, and Up Next shows 5, a, b, 6. Add **c**: it goes straight
  after song 4 - c, 5, a, b, 6 - ahead of a and b, as [Adding to the queue](#adding-to-the-queue) says. The same after
  tapping a song in Up Next's history instead of Previous.
- **402 In a song's last seconds.** Play an album, and in the last two or three seconds of song 1, with nothing added,
  Add to Queue a song **a**: song 2 plays next as it would have, and **a** after it (Up Next shows a, 3, …), not
  between 1 and 2. Then add a song early in a song: it plays next, as usual. Does the join into song 2 still sound
  seamless?
- **403 Songs refreshed under an open row.** At the top of All songs, swipe the third song part way open, then pull
  to refresh; on the Library's Songs page (logins off), the same with the Library's ••• > Refresh. The row closes, and
  no other song stands open in its place: a row only ever stands open on the song it was opened on, and its button
  adds that song. Then open one, scroll down until the next page loads, and come back: nothing stands open.

### The Mac app's checks (404-415)

**Not done yet.** These come with [the Mac app](#the-mac-app)'s first build - it runs and plays (still app 0.13
(13)). No server change is needed, and nothing changes on the phone. Use deadwax's plain `http://` address, on the
home Wi-Fi, signed in as an admin with logins on. Install with `ios/scripts/install-mac.sh` from the repo. Say
"pass", or what you saw.

- **404 Install.** First `ios/scripts/install-mac.sh --dry-run`: it says what it would do and does none of it. Then
  `ios/scripts/install-mac.sh`. It says Xcode's version and the free space, "Signing with team …, with no
  provisioning profile", builds (a few minutes the first time - note how long it says), then "Signed, sandboxed,
  allowed out to the network and to open and save a file you choose; net.lizardlounge.deadwax." (before the sixth
  build: "to read a file you choose") and opens deadwax from
  ~/Applications. Does it stop instead with "Not installed: Xcode signed this build with a provisioning profile…"? If
  so, say what it names, and don't use `--allow-profile`. Does macOS ask anything before deadwax opens - and if so,
  what exactly? *Seen on 17 Nov (slice 1's build, installed for you): it built in 2 min 45 s and opened from
  ~/Applications with nothing asked first - no Gatekeeper question and no Open Anyway step, for a build made on this
  Mac. Still to say: the dry run's lines, and the install's own words.*
- **405 The app.** The Dock shows the record icon, on the Mac's own rounded square (not a square inside another).
  The menu bar says **deadwax**: About deadwax (0.13 (13)), Hide deadwax, Quit deadwax - lowercase. The File menu has
  no New Window, and there's no deadwax Help: is the Help menu gone, or still there with only its search field? The
  window is phone-shaped, opens at about 430 x 860, won't go narrower than a phone (390) or shorter than 640, nor
  wider than 600, and shows no title in its title bar. Quit and open: the same size and place.
- **406 Local Network.** macOS asks whether deadwax may find devices on your local network: **Allow**. deadwax connects
  at its `http://` address - try the IP and the name. Does macOS ask for both, or for neither? *Seen on 17 Nov: the
  question came up and you allowed it - "the Mac app opened fine". Still to say: whether it asked once, or once for
  the IP and again for the name.*
- **407 Signed in, kept.** Sign in. Quit (⌘Q) and open it again: still signed in, straight into the Library. In
  Terminal, `ls -l ~/Library/Containers/net.lizardlounge.deadwax/Data/Library/Application\ Support/deadwax/sessions/`
  shows one file, `-rw-------`, named after deadwax's address (macOS may ask whether "Terminal" would like to access
  data from other apps: **Allow** - see [Where the Mac keeps your sign-in](#where-the-mac-keeps-your-sign-in)), and
  `tmutil isexcluded` with the same path says `[Excluded]`: kept out of Time Machine. Sign out (Settings > Account),
  quit, open: the sign-in - and the same `ls` shows no file.
- **408 It plays.** Play an album: the first song starts within a couple of seconds. Click the play bar: Now Playing
  opens over the window, and its Up Next, Info and EQ each open over it and close again; the join between two songs
  that run into each other is gapless (the test album's songs 9 and 10); dragging the scrubber lands where you let go.
  Headphones in: the sound moves to them.
- **409 The media keys.** With another app in front: F8 pauses and plays, F9 next, F7 previous. AirPods: a press pauses.
- **410 The menu bar's Now Playing.** Control Center (or the menu bar's Now Playing) shows the song, the artist and the
  cover; its buttons work; dragging its time moves the song; paused, it shows paused - not playing. Play another app's
  music and come back: does deadwax take Now Playing back when it plays again?
- **411 Picked up.** Play on the Mac, pause. Open the app on the iPhone: its notice says "Picked up from your Mac" (not
  iPhone). And the other way: play on the iPhone, pause, open the Mac app: "Picked up from your iPhone".
- **412 The EQ.** Settings > Playback > EQ on: the sound changes on the speakers; headphones in, they have their own
  (Off until set). What does the EQ call the Mac's speakers? On an EQ page, **Import…** (Import from Files… before the
  fourth build): the Mac's Open panel, and a ParametricEQ `.txt` you choose there (one in Downloads, say) shows its
  preview - no "couldn't be opened" or permission error. **Export…** > The Whole Curve: what does the Mac's Share menu
  offer?
- **413 Every tab, once.** Library (its pages, an album, an artist), Search (yours and MusicBrainz's), Requests (Get an
  album), Lyrics on Now Playing, Up Next, Settings' pages, and Manage's six. Anything that doesn't open, closes the
  app, or looks broken? There's no pull to refresh anywhere on the Mac - the Library's ••• > Refresh brings the
  Library up to date: does it? Does the pull down that shuffles your library work with the trackpad? Which controls
  look like the Mac's rather than the phone's, and is any text too small or too big? Does Now Playing's AirPlay button
  list the house's speakers?
- **414 Install over it.** With deadwax open and playing, run install-mac.sh again: once it has built, it asks to quit
  deadwax; yes - the music stops, the new build opens, still signed in, settings and downloads kept. The first time,
  does macOS ask whether Terminal may control deadwax? Then once more with **n**: it stops, saying the new build is
  ready, and deadwax plays on. Once with `--yes --no-pull`: it still asks. And once with `--quit --no-pull`: it says
  "Quitting deadwax (--quit).", asks nothing, and the new build opens.
- **415 A week on.** Eight days after an install, deadwax still opens. Settings > This Mac > Debug says "This install
  doesn't expire: a Mac keeps opening deadwax without installing it again." (Builds before the fourth: Settings > This
  phone > Debug, "No install date to show: this build wasn't signed for a phone.")

### The Mac app's menus, keys and window checks (416-423)

**Not done yet.** These come with [the Mac app](#the-mac-app)'s second build - menus, keys, right-click and the window
(still app 0.13 (13)). No server change is needed, and nothing changes on the phone. As for 404-415: deadwax's plain
`http://` address, the home Wi-Fi, signed in as an admin with logins on, installed with `ios/scripts/install-mac.sh`.
Say "pass", or what you saw.

- **416 The menus.** The deadwax menu has **Settings…** ⌘, - it opens the Settings tab. **Controls** has Play, Next,
  Previous, Forward 10 Seconds, Back 10 Seconds, Shuffle, Repeat (a submenu: Repeat off, Repeat all, Repeat one) and Go
  to Current Song - every one dimmed with nothing queued. Play an album: Play becomes **Pause** while it plays, without
  opening the menu twice? Repeat's tick follows Up Next's button, and Shuffle's tick its Shuffle; during the Library's
  Shuffle, the item reads **Shuffle - Shuffling Your Whole Library** (**Shuffle - Shuffling All Music** in All), ticked
  and dimmed. **Edit** has **Find** ⌘F: are Spelling and Grammar, Substitutions and the rest gone from it - and are
  Undo to Select All still there? **View** has **Refresh** ⌘R. File has no New Window, there's no Help menu - and is
  there a Format menu at all, or an empty one? Open Up Next, or Edit album: Settings…, Find, Refresh and Go to Current
  Song are dimmed until it's closed.
- **417 Space.** With the window in front, Space pauses and plays, on any page. Click in Search's field and type two
  words: Space types a space and the music doesn't stop; ⌘← and ⌘→ go to the start and end of the line, nothing skips.
  The same in the Library's Find. Click out of the field (on a song's page, say): Space pauses again.
- **418 The arrows.** ⌘→ goes to the next song, ⌘← to the one before (past the first few seconds, the song again from
  its start, as Previous does). ⌥⌘→ and ⌥⌘← move 10 seconds; near the end, ⌥⌘→ goes no further than the end, and near
  the start ⌥⌘← no further back than the start.
- **419 Find, Refresh, Settings, Go to Current Song.** From the Library, ⌘F: Search, at its top page, the cursor in its
  field - type at once (on macOS 14, the field needs a click). ⌘F with Now Playing open: it closes, and the same. ⌘R on
  the Library: it's asked again, as its ••• > Refresh does; on an album's page and a playlist's; on Settings (its pull
  on the phone). Is ⌘R dimmed on Search, on Requests, and with Now Playing open? ⌘,: Settings, from any tab, Now Playing
  closed. ⌘L: the album of the song playing, on the tab you're on. Open Edit album from Settings > Needs a Look and
  press ⌘R: nothing happens under it (Refresh is dimmed) - and on its release page, ⌘R asks that page again. Close
  Edit album: ⌘R asks Needs a look again. Closing a sheet never leaves Refresh dimmed.
- **420 Right-click.** Each the same as its •••, the page's Refresh left out. A song on an album's page: **Add to
  Queue**, **Add to a Playlist…**, and its download item (**Download**, or **Remove Download**) - the same with a song
  on a playlist's page, in All songs and in Search. An album's tile in the Library (rest the pointer on it a moment
  first): Add to Queue, Add to a playlist…, the album's download items, **Album Info** - which opens its sheet - and
  **Edit Album**; the same on an album's row (the Library's list), in Search and on an artist's page. Right-click a tile
  the instant the pointer reaches it: it says Loading - and again: the menu. A downloaded album's tile: its menu at
  once, even offline. Retag an album in Edit album, then right-click its tile: Loading (or the downloaded one's menu)
  until deadwax answers, then Add to Queue queues its songs as they are now. A playlist's row: Add to Queue, Add to a
  playlist…, the playlist's download items. An artist: no menu. Does the trackpad's two-finger swipe on a song still
  add it to the queue?
- **421 Closing the window.** Playing, close the window (⌘W): the music plays on, and the media keys and the menu bar's
  Now Playing still work. Is deadwax still in the Dock, with its dot? Click its Dock icon: the window comes back on the
  page you left - try it with an album's page open over the Library, and with the Library on its Playlists page. ⌘Q:
  the music stops and deadwax quits. With Edit album open and nothing changed, close the window and bring it back: what
  shows? Change a tag in Edit album: Close Window is dimmed and the red button does nothing - Discard, and ⌘W closes
  it again. The same with a playlist's Edit after a change, and Cancel. Does any of these open a second window: View >
  Show Tab Bar then its +, System Settings > Desktop & Dock > Prefer tabs when opening documents set to Always, the Dock
  icon's own menu? Say what each did. Typing in Search after the window came back, does Space type a space (not
  pause), and with the cursor out of the field, pause?
- **422 Escape and Return.** Edit album (Settings' **Edit an Album** page since the redesign, no longer a sheet):
  type in a field, then click another folder in its list - it asks to discard, and Return there keeps editing, it
  doesn't discard. A part's page it opens over itself (Tags…, say): Escape closes it, as Done does. Escape closes Up Next, Info, Album info, the Sources
  sheet, Add to a playlist, a cover full size and Now Playing. A playlist's Edit: Escape leaves it, asking first after
  a change. Settings > Downloads > Remove All Downloads: Return cancels, nothing removed. A playlist's Delete: Return
  keeps it. Edit album's Delete permanently, and People's Forget: Return cancels, nothing deleted or forgotten. In a
  playlist's Edit, and in the EQ's import preview, does Return press Done or Import? It shouldn't. Type a password in
  Add a person, or Reset password, or other words in Choose a source's search or a new playlist's name: Escape does
  nothing - empty the field, and Escape closes. A playlist page in Edit, then Now Playing opened over it: Escape
  closes Now Playing alone - is the playlist still in Edit, with no discard question raised behind?
- **423 VoiceOver** (⌘F5) reads the menus, a song row, a right-click menu's items and the player's buttons by name.

### The Mac app's desktop frame checks (424-433)

**Not done yet.** These come with [the Mac app](#the-mac-app)'s third build - the desktop frame (still app 0.13 (13)).
No server change is needed, and nothing changes on the phone. As for 404-423: deadwax's plain `http://` address, the
home Wi-Fi, signed in as an admin with logins on, installed with `ios/scripts/install-mac.sh`. Say "pass", or what you
saw.

- **424 The sidebar.** At the top the search field, then Requests (with its count while something's arriving),
  Library with **Yours | All**, Playlists, Manage, and Settings at the foot - each row with its glyph (words alone since
  the redesign's first slice, check 519). Yours lists your
  Library pages in the order you keep for the Library's switch, then Downloaded; All lists Albums, Artists, Songs, then
  Downloaded. Click each row: its page fills the window beside it, and the row is lit. On All's Albums, turn the switch
  to Yours: your Albums open. Open an album from All's Albums, then turn the switch: the album stays, only the rows
  change. Fold Playlists and Manage: quit and reopen - still folded? Folded, does Manage's heading show Needs a look's
  count? Manage has only what your permissions allow. Twenty playlists and Manage's rows: does Settings stay in view at
  the foot as the rest scrolls? ⌃⌘S hides the sidebar and shows it again; View's item says Hide Sidebar or Show Sidebar,
  and View still has Enter Full Screen. Scroll Requests down a way, click Library, then Requests: still where you
  were? Start a playlist's Edit, click Requests and back: still in Edit, your changes kept. In Edit, click another
  playlist's row: it opens over the one you're editing, and Back returns to your Edit.
- **425 Search from the sidebar.** Type in its field from the Library: Search's results fill the page as you type -
  and Return asks MusicBrainz at once. Open an album from the results, then type again: back to the results. Escape
  with the cursor in the field empties it. ⌘F from any page (and with the sidebar hidden): the sidebar shows, the
  cursor in its field, the page unchanged. Does Space type a space there, not pause?
- **426 The player bar.** Along the foot, with something playing: the cover, the title, Artist — Album, Shuffle,
  Previous, Play/Pause, Next, Repeat, the progress with the time played and the time left, Lyrics, Up Next, AirPlay and
  •••. Each button does what Now Playing's did on the phone; Shuffle and Repeat light while on; Artist — Album opens the
  album's page; click the progress and drag along it: the song moves where you let go. Click the cover: the cover full
  size, Escape closes it. The •••: Info opens the Info panel, Add to a playlist… the picker, the EQ its sheet, Go to
  album the album. Nothing queued (a fresh sign-in, say): **Nothing playing**, and the bar keeps its height.
- **427 The panels.** With the window 1280 wide or more, Up Next opens at the right, the page narrower beside it; drag
  the window narrower: it lies over the page's right edge instead, with a shadow. Lyrics in its place, then Info - one
  at a time; each button (and ⌥⌘U, ⌥⌘L, ⌘I) opens and closes its own, the menu item ticked while it shows. With one
  open, the page still scrolls, its songs play and the sidebar's rows work. Done and Escape close it - but Escape with
  the cursor in a text field doesn't. With a playlist's Edit open too, Escape closes the panel first, then cancels Edit.
  Widen or narrow the window across 1280 with Up Next in Edit, or Lyrics following a song: the panel stays as it was. Lyrics follow the song as it's sung; a song with none says No lyrics for this
  song, and Lyrics is dimmed in the bar until it's open. Info's album card opens the album: with the panel over the
  page's edge it closes; as a column it stays. Let the queue run out (or clear it): Up Next and Info close, Lyrics says
  Nothing playing.
- **428 Albums wide.** The Library's albums as a grid: as many covers in a row as fit, none smaller than a phone's.
  Widen the window and the rows take more; narrow it and fewer - the list keeps your place. An album's page, an
  artist's and an album you don't have sit in the middle at a readable width, the window's sides left plain - and
  they scroll with the pointer over those sides too, the scroll bar at the page's right edge.
- **429 Resizing while playing.** Drag the window from its smallest to full screen (View > Enter Full Screen, or the
  green button) and back while a song plays: the music doesn't stop or skip, and the page you're on stays where it was.
- **430 The smallest window.** Narrow and shorten the window as far as it goes: the sidebar, a page and the bar still
  fit and read, nothing cut off; with a panel open over the page, the page's left part still shows.
- **431 Sign-in and can't-reach.** Sign out (Settings > Account) - the sign-in fills the window and reads well; sign
  in. With deadwax unreachable (the network off), the can't-reach screen too. With a sheet open (Edit album, say), is
  the sheet its own size - not 880 points wide? Sign in as someone else: the sidebar's playlists are theirs, and Needs
  a look's count shows if they may look after the library.
- **432 No turntable.** Nothing on the Mac opens Now Playing or the record: the bar's cover opens the cover full size,
  its title does nothing, and Settings > Playback has no turntable rows.
- **433 The phones.** Both iPhones on the same build: the tabs, the play bar on the tab bar, Now Playing (and its
  turntable), Search's field and the Library's albums grid exactly as before.

### The Mac app's words checks (434-438)

**Not done yet.** These come with [the Mac app](#the-mac-app)'s fourth build - the Mac's own words (still app 0.13
(13)). No server change is needed, and no word on the phone changes. As for 404-433: deadwax's plain `http://` address,
the home Wi-Fi, signed in as an admin with logins on, installed with `ios/scripts/install-mac.sh`. Say "pass", or what
you saw - and anywhere on the Mac that still says "phone" or "iPhone", which page and which words.

- **434 This Mac.** Settings: the row is **This Mac**, with the server's address at its right; About below it. Open
  This Mac: its title is This Mac. Its Debug (an admin's): the foot says "deadwax for Mac 0.13 (13)", and the install
  line "This install doesn't expire: a Mac keeps opening deadwax without installing it again." (On a build installed
  with `--allow-profile`, the line says the date it runs out instead - say so if you have one.) Settings > Playback,
  under Normalization: "This is kept on this Mac."
- **435 Downloads.** Settings > Downloads: the foot says "Downloads stay on this Mac when you sign out.", and the line
  for what's downloaded says this Mac. Download your library's note, an album's download line and Album info's **On
  This Mac** say this Mac; so does the card at the top of the Library's Downloaded, while it asks ("Keep your library
  on this Mac?"). Turn the Mac's Wi-Fi off: the banner says "Offline - showing what's on this Mac", and under it
  "Join a network to play what isn't on this Mac." Offline, a song with no
  lyrics kept on this Mac has Lyrics dimmed, and the Lyrics panel says "Lyrics - not on this Mac" - if you come across
  one. Never phone.
- **436 Outputs.** The EQ page: the Mac's own speakers are **Mac speakers**, with a speaker for their picture - with
  the EQ you gave them in an earlier build, if you did. Headphones in the jack, then AirPods: each its own output, AirPods
  by their name. Settings > Playback, under the EQ: the foot names "the Mac's speakers, a USB DAC" and says it's kept
  on this Mac. The EQ page's **Import…** (not Import from Files…) opens the Open panel. Are the Mac's own speakers
  "Mac speakers" at all, or listed under another name (what macOS calls them, "MacBook Air Speakers" say)?
- **437 Local Network refused** (macOS 15 or later; on macOS 14 there's no such switch - say which macOS the Mac
  has). In System Settings > Privacy & Security > Local Network, turn deadwax off; quit deadwax and open it: the
  words under "Couldn't reach deadwax at …" say "Is the Mac on your home network, or on WireGuard? On macOS 15 or
  later, if you said no when asked about the local network, turn deadwax on in System Settings > Privacy & Security >
  Local Network." - as does the address screen's Check. Turn it on there, quit and open deadwax: it connects.
- **438 The phones' words.** Both iPhones on the same build: Settings' **This Phone**, Settings > Downloads' foot
  ("Closing deadwax from the app switcher stops downloads…"), the EQ's **iPhone speaker** and **Import from Files…**,
  Debug's install line ("This install runs until …") and "deadwax for iPhone" - every word as before.

### The Mac app's sleep, power and downloads checks (439-446)

**Not done yet.** These come with [the Mac app](#the-mac-app)'s fifth build - sleep, power and downloads (still app
0.13 (13)). No server change is needed, and nothing on the phone changes. As for 404-438: deadwax's plain `http://`
address, the home Wi-Fi, signed in as an admin with logins on, installed with `ios/scripts/install-mac.sh`. Say
"pass", or what you saw - and for 439 and 440, copy Settings > This Mac > Debug's engine log after it: its "power:"
and "output gone:" lines say what macOS told deadwax.

- **439 The lid.** Playing on the speakers, close the lid for a minute (no external display). Open it: paused, at the
  same place; Play goes on from there.
- **440 Headphones out.** Playing on wired headphones or AirPods, take them out: it pauses, as the phone does.
- **441 A care run.** Library care, a run over many albums, the Mac left alone: the display stays on until it ends.
- **442 A download, hidden.** Download an album, then ⌘H and use other apps: it carries on and lands.
- **443 Quit mid-download.** ⌘Q with a download half done; open again: it carries on.
- **444 Only while charging.** On battery with Only while charging on: Download your library waits, said so; plug in:
  it starts.
- **445 The library, later.** Download your library on, deadwax quit overnight: next morning, did new albums arrive
  before you opened it? (macOS's to decide; either answer is fine - it is written up.)
- **446 A hotspot.** On the iPhone's hotspot with Download over Wi-Fi only: downloads wait, and say why.

### The Mac app's EQ files checks (447-451)

**Not done yet.** These come with [the Mac app](#the-mac-app)'s sixth build - EQ files (still app 0.13 (13)). No server
change is needed, and nothing on the phone changes. As for 404-446: deadwax's plain `http://` address, the home Wi-Fi,
signed in as an admin with logins on, installed with `ios/scripts/install-mac.sh` - whose check now says "allowed out
to the network and to open and save a file you choose". Have a `.txt` from AutoEq in the Mac's Downloads folder and
something playing, so For names an output. **If deadwax quits as it opens, say so before anything else**: macOS throws
out an app whose menus have one key twice, and only a Mac can say whether its File menu has a ⌘O of its own. Say
"pass", or what you saw.

- **447 Import.** File > Import EQ File… (⌘O): the Mac's Open panel; a `.txt` from AutoEq; its preview; For an output.
  With Edit album up, is Import EQ File… dimmed? Then the EQ page's own **Import…**, both in the EQ sheet (the bar's
  ••• > EQ) and on Settings > Playback > EQ: does each still open the Open panel? With the page's own Open panel (or
  Export's Save panel) up on Settings > Playback > EQ, press ⌘O, then cancel that panel: does a second panel come up
  by itself? And does ⌘O open the panel again afterwards?
- **448 Export.** Export a preset: the Save panel; the file is where you saved it, and imports again. (Export… > Save
  the Whole Curve…: the panel names it `<output name> EQ.txt`; then Import EQ File… that file.) Save from the EQ sheet
  and from Settings > Playback > EQ: does the panel open from both? Does Share the Whole Curve offer AirDrop and Mail?
- **449 Open With.** In Finder, right-click a `.txt` > Open With > deadwax: its preview. The file is still where it was,
  unchanged. Again with deadwax's window closed (⌘W, the music playing): the window comes back with the preview, and
  the Window menu lists one deadwax window, not two. Does a double-click on the `.txt` still open TextEdit?
- **450 Dropped.** Drag a `.txt` onto deadwax's window, and onto its Dock icon: the same preview. And onto the EQ's
  sheet with it up. One from the Desktop or iCloud Drive too: its preview, or "deadwax couldn't read this file."?
- **451 Paste.** Copy an EQ's text in a browser; Paste on an EQ page: its preview. Is the Paste button there on the
  Mac's EQ page, and does macOS ask before deadwax reads what you copied?

### The Mac app's managing checks (452-458)

**Not done yet.** These come with [the Mac app](#the-mac-app)'s seventh build - managing on a big screen (still app
0.13 (13)). No server change is needed, and nothing on the phone changes. As for 404-451: deadwax's plain `http://`
address, the home Wi-Fi, signed in as an admin with logins on, installed with `ios/scripts/install-mac.sh`. **If
deadwax quits as it opens, say so before anything else**: macOS throws out an app whose menus have one key twice, and
only a Mac can say whether its File menu has a ⌘S of its own (none was found in macOS's own menus). Say "pass", or what
you saw.

- **452 Edit album.** An album's ••• > Edit album: Settings' **Edit an Album** page opens on that folder (a page since
  the redesign, never a sheet - [580-582](#edit-album-the-folder-list-and-release-580-584) are its own checks);
  Release, Tags, Artwork, Lyrics and Delete each open. Narrow and shorten the window as far as it goes with the page
  up: does it still fit, the list narrowing and the editor stacking? Tags, Artwork, Lyrics and Delete open over it in
  a sheet: does that sheet fit the window, and follow it if you resize it?
- **453 The keyboard in the editor.** Tab moves between the fields; Return in a field doesn't apply; Apply is a click.
  In Release: Artist, Tab, Album, Tab, Year… in that order, and Shift-Tab back. In Edit tags the same, through all
  eleven fields, from Track's into Album's. Does Tab ever skip a field, or move two at once? Return in any of them:
  nothing applies. Then People > Add a person: Tab through its four fields.
- **454 Delete.** Delete permanently's dialog: Cancel is the default; Return and Escape both cancel. Nothing is deleted.
- **455 Server settings.** Change a setting: ⌘S saves, as Save changes does; Unsaved is cleared. Is File > Save changes
  dimmed with nothing changed, and on another page? With a sheet up over Server settings - Add to a playlist from the
  player bar, say? And in the Library's Set up Navidrome sheet, with an address typed, does ⌘S save it?
- **456 The event log.** Select lines, ⌘C, paste into Notes: the lines as shown. Click one, ⇧-click another: the run
  between is selected. Then ⌘A: every line. Does Edit > Copy dim with no line selected - and is it on once you click
  one? If Copy stays dimmed with lines selected, click another line and say so. Do the arrow keys still move the
  selection after a click? Are an error's red words readable on a selected row?
- **457 People and Needs a look** read well at full width - or say which wants a table. Full screen too.
- **458 A run, then quit.** A Library care run, ⌘Q midway: it asks first, or says what happens to the run. It says,
  under Stop: "Quitting deadwax stops the run - open deadwax again, and Get covers carries on." Quit; open deadwax;
  Library care: Get covers counts only the albums still without a cover. Was the album it was on when you quit given
  its cover?

### Manual search's checks (459-475)

**Not done yet.** These come with manual search's two slices - [Search Soulseek…](#requests) in Requests (still app
0.13 (13)); 475, opening its Done row and ▶ on it, with the second. They need **deadwax 2.1.38 or later** on the
server (main's `:experimental` has it), and 475 needs **2.1.40**: an older one answers the search but keeps every Get
off. On the phone and on the Mac, deadwax's plain `http://` address, signed in as an admin with logins on. Use one
album MusicBrainz has (Portishead
"Dummy", for comparing), one it may not (a bootleg or a self-released record you know is shared), and one you already
have matched. Say "pass", or what you saw.

- **459 The row and the form.** Requests: Search Soulseek… is the first row, above the headings - and there with
  nothing requested. Tap it: Search Soulseek, the cursor in Artist. Type an artist; Return goes to Album; Search stays
  dimmed until both have words.
- **460 A search.** Search "Portishead" / "Dummy": "Looking for “Dummy” by Portishead…", then cards. Is the top card a
  folder called Dummy? Tap its score: Folder name first, then Edition, Format, Availability, and no track parts.
  There's no Complete albums only chip.
- **461 The ranking.** Among the first five cards, is every folder the album you typed, before any other album, live
  record or reissue? Among those, lossless before MP3, and Starts now before a long queue? Would you have picked the
  top one yourself?
- **462 Back.** Search again with other words, then Back: the form, your two fields as you left them. Change Album
  and Search: a fresh list. On the phone, start swiping back from the left edge and let go halfway, so the results
  stay: do Search again and Get still work?
- **463 Get.** Get the top card: the sheet closes, and the row is under Waiting, "Dummy · manual search",
  "starting…", then downloading.
- **464 Done.** When it's done: "In your library", and "Filed by its own tags. Edit album > Release can match it to a
  pressing." In the Library, the album is under the artist and title its tags give (try typing them in lowercase:
  the folder and the Library still show the tags' spelling), and it plays.
- **465 Needs a look.** The album newly imported, "Not matched to MusicBrainz", and no "Folder name doesn't match the
  tags". Edit album > Release, Choose a release, Apply: matched, the folder renamed, the issue gone.
- **466 An album MusicBrainz may not have.** Get one. Filed, playing, and staying "Not matched to MusicBrainz". Ignore
  that issue: it stays quiet.
- **467 An album you have matched.** Search it by hand and Get another copy. It's filed beside yours as
  "… [unmatched]", not into your folder. Does Navidrome show it as a second album, or join them?
- **468 Two discs.** A two-disc set shared as CD1/CD2 with the same file names: every track arrives, as "1-01…" and
  "2-01…".
- **469 Pick the best source for me** on (Settings > Getting Albums): a manual search shows the cards, picks nothing,
  and says nothing about why.
- **470 Offline** (Wi-Fi and WireGuard off): the Search Soulseek… row is dimmed. With the form open, "Getting albums
  works once deadwax is back." and Search off; on the results, dimmed cards with Gets off. Back on: all live.
- **471 Without Get albums.** An account without it: no Search Soulseek… row in Requests.
- **472 An album page's Get the album, after the split.** The Choose a source sheet is exactly as before: Cancel,
  Search again at the top, a swipe to close stopping the search.
- **473 On the Mac.** Requests' first row is Search Soulseek… there too; the form as a sheet; Tab and Shift-Tab
  between the fields; Return in Album searches. Escape closes the form while both fields are empty - with words
  typed it does nothing, and Cancel closes it. Then the results, a Get, and the row in Requests.
- **474 VoiceOver.** "Search Soulseek, button"; the two fields by name; the outcome said as the results land.
- **475 The Done row opens.** Get one whose tags differ from your typing (type it in lowercase, or a shorter title).
  Once it's done, is the row titled as the tags name it, "… · manual search", with the tags' artist under it? Tap it:
  its album opens. Back, then ▶: it plays from its first song. Then one with no ▶ (everything already there): a tap
  still opens it. On the Mac too. If a tap says "Can't find this album to open it…", say what's under it - and is the
  album in the Library under the same name?

### Last.fm's checks (476-487)

**Not done yet.** These come with Last.fm's first slice on the app - [the listeners line and Top Songs](#artists) on
an artist's page (still app 0.13 (13)). They need **deadwax 2.1.41 or later** on the server (main's `:experimental`
once it's out). On 2.1.36-2.1.40, which say Last.fm is on but have no route for it, the page shows a blank line
under the name and no Top Songs; before 2.1.36, nothing of Last.fm's at all.
Marked **[key]** where `LASTFM_API_KEY` must be set on deadwax, **[no key]** where it must not. Run them on both
phones and the Mac, over deadwax's plain `http://` address with logins on: James's phone and the Mac as an admin,
Ethan's phone as a listener (the one that sees no foot line). Say "pass", or what you saw.

- **476 [no key] Nothing there.** On the web and in the app, artist pages are as before. Server settings >
  Connections shows LASTFM_API_KEY unset, with its words. As an admin, the foot of an artist page in the app says "Top
  songs, similar artists and radio come from Last.fm - add a Last.fm API key in Server settings to see them.", and
  its Server settings button opens Connections. On Ethan's phone, no such line.
- **477 [key] The key in.** Paste the key into Server settings in the app and save. The row says set; the web's says
  set too. Leave the app and come back: artist pages now have Last.fm's line and Top Songs, and no foot line.
- **478 [key] Tame Impala.** Under the name, "x.xM listeners". Then Play, then Top Songs: 5 rows, and See All shows
  10 on a page titled Top Songs. Is the order the one Last.fm's own page for them gives (all time)? Is any song there
  twice, or a feature listed as a song of its own?
- **479 [key] A song you have.** Its row shows its album and year, and the studio album's cover rather than a live
  one's. Tap it: it plays, and Up Next holds the other top songs you have after it, in Last.fm's order. Swipe one
  right: added to the queue.
- **480 [key] A song you don't have.** "Not in your library". Tap it: the row spins, then the album you don't have
  opens, the song marked in its tracklist. Is it the right album (the studio one, not a compilation)? Tap it, and
  before it opens switch tab: nothing opens over the other tab.
- **481 [key] Dance Gavin Dance.** 478-480 again, for the artist with feature credits: no song doubled, and a
  "(feat. …)" title matched to your song without it.
- **482 [key] Nothing jumps.** Over WireGuard, open an artist you haven't opened in the app this week (deadwax keeps
  Last.fm's answers a week, so it asks Last.fm itself). Does Play move as the listeners line fills? Does Albums jump
  down as Top Songs arrives, or does Top Songs come in below the albums instead? Go back and open the artist again:
  all in place at once.
- **483 [key] An artist Last.fm doesn't know** (a small Soulseek find): no Top Songs, no listeners figure, nothing
  empty; their albums as before.
- **484 [key] Offline.** With Tame Impala open, turn on Airplane Mode (and WireGuard off). Top Songs stays; rows not
  downloaded are dimmed and do nothing, and one you don't have does nothing; the listeners line keeps its place. Go
  back and open Tame Impala again: a top song you have on an album that isn't downloaded is dimmed with no line,
  never "Not in your library". Open an artist not opened yet: nothing of Last.fm's, and no gap.
- **485 [key] A wrong key.** In Server settings, paste the shared secret instead. Leave the app and come back, then
  open an artist page: nothing of Last.fm's for anyone. As an admin, the foot says "Last.fm refused deadwax's API key
  - check LASTFM_API_KEY in Server settings. It's the API key, not the shared secret." The row says refused with the
  time; the event log says so once. Put the real key back, leave the app and come back: it works at once.
- **486 [key] The Mac.** The same page at the readable width. Right-click a top song you have: the same menu as its
  ••• (Start Radio in it since Last.fm's third slice - 494-502). See All opens the list; From Last.fm opens last.fm in
  the browser.
- **487 [key] VoiceOver.** A top song reads its title and line ("Let It Happen, Currents · 2015"); a missing one
  "…, Not in your library"; "From Last.fm" reads as a link; the listeners line is read under the name.

### Last.fm's second slice's checks (490-493)

**Not done yet.** These come with Last.fm's second slice on the app - [Similar Artists and the albums by Most
played](#artists) on an artist's page (still app 0.13 (13)). They need **deadwax 2.1.43 or later** on the server; on
2.1.41 and 2.1.42 the page is as 476-487 left it. All four are **[key]**. As for 476-487: both phones and the Mac,
deadwax's plain `http://` address, logins on. Say "pass", or what you saw.

- **490 [key] Similar Artists.** **Not done yet.** Open Tame Impala. Below Albums, a row of round pictures. Ones you
  have show their picture and open their page; the others show the person glyph and "Not in your library", and open
  their MusicBrainz page, with Get there. Is anyone listed you'd call wrongly matched - an artist of yours shown as
  one you don't have, or the other way round? Does anything under the row move as the pictures come in?
- **491 [key] See All, and the Mac.** **Not done yet.** With more than four, See All shows them as a grid, titled
  Similar Artists, each opening as on the page. On the Mac, Similar Artists is at the page's foot, after Your most
  played: the row scrolls sideways with two fingers on the trackpad, four in view at the narrowest window, and See All
  reaches every one with a mouse. A right-click on a picture does nothing.
- **492 [key] Most played.** **Not done yet.** At the Albums heading's end, sort by Most played (on the phone the ↑↓
  button, on the Mac the pop-up). The rows reorder, each line led by "x plays · " (on the Mac at the end of In your
  library) - on the phone, at the largest text sizes too, are the plays ever cut off? Studio only and Everything
  still apply. Quit and reopen: still Most played. Open an artist you haven't
  opened since the app started: are the albums already in Most played order as they first appear, and does nothing
  reorder under your finger after? Does it help you pick what to get next?
- **493 [key] Offline, similar.** **Not done yet.** With Tame Impala open, turn on Airplane Mode (and WireGuard off):
  pictures of artists you don't have are dimmed and do nothing; one of yours still opens their page.

### Last.fm's third slice's checks (494-502)

**Not done yet.** These come with Last.fm's third slice on the app - [Start Radio and Autoplay](#radio-and-autoplay)
(still app 0.13 (13)). They need **deadwax 2.1.44 or later** on the server; before it, Start Radio plays the song alone
("Couldn't start the radio just now.") and Autoplay adds nothing. All nine are **[key]**. As for 476-493: both phones and the Mac, deadwax's plain `http://`
address, logins on. Autoplay starts off on every device. Say "pass", or what you saw.

- **494 [key] Start Radio.** **Not done yet.** From a song's •••, Start Radio. The song plays at once; within a few
  seconds the Queue has 10 more, from your library. Any repeated? Two in a row by one artist? Do they sound similar?
  Then from Now Playing's •••: the song playing starts again from its beginning - that's expected - with a new
  radio after it.
- **495 [key] It keeps going.** **Not done yet.** Let it run past 10 (skip to the 9th): 10 more arrive. None already
  played in this queue.
- **496 [key] Autoplay.** **Not done yet.** Along the Queue's foot: Autoplay is off, and a short album stops at its end.
  Turn Autoplay on and play it again: when two songs are left after the one playing (on its third-to-last song), rows
  appear under "Autoplay"; the album ends and they play on. Turn it off: the rows go, the heading is "From <the
  album>" again, and the album stops at its end.
- **497 [key] Repeat and Shuffle.** **Not done yet.** With Repeat All, no Autoplay rows appear. During a radio, Shuffle
  is greyed out - unless it was on already, when it can still be turned off.
- **498 [key] Locked.** **Not done yet.** Start an album near its end, lock the phone, wait: Autoplay's songs play on
  with the phone locked.
- **499 [key] Offline radio.** **Not done yet.** Airplane Mode: Start Radio isn't in the menus. A radio started before
  still adds only downloaded songs - and once you're back online, it carries on with the rest.
- **500 [key] The web after the phone.** **Not done yet.** Stop a radio on the phone; open the web app. Its queue picks
  up the radio's songs as a list. Nothing breaks.
- **501 [key] The Mac.** **Not done yet.** Controls has an Autoplay tick; the Queue panel has the chip (on a line of its
  own under Shuffle and Repeat, where the three don't fit); they stay in step.
- **502 [key] No similar songs.** **Not done yet.** Start Radio on a song Last.fm doesn't know: "No similar songs in
  your library.", and the song plays alone.

### Last.fm's fourth slice's checks (503-504)

**Not done yet.** These come with Last.fm's fourth slice on the app - [About](#artists) on an artist's page and an
album's (still app 0.13 (13)) - at the top of each since 2 Dec ([720-727](#about-at-the-top-720-727)), so these
checks look for it there. Last.fm's words need **deadwax 2.1.42 or later** on the server and the
key; without them About still shows Wikipedia's or Navidrome's words. Both are **[key]**. As for 476-502: both phones
and the Mac, deadwax's plain `http://` address, logins on. Say "pass", or what you saw.

- **503 [key] About on an artist.** **Not done yet.** Open Portishead: under Play and Shuffle (on the Mac, in the
  band under their name), "About", Wikidata's quiet line saying what they are, then Last.fm's words in three lines.
  **More** opens them
  all and **Less** closes them; **More on Last.fm** opens their page in Safari, beside the app (on the Mac, in your
  browser). Does anything above it move as it comes in? At the largest text sizes, is any of it cut off? With
  VoiceOver, "About" is a heading - the rotor's Headings stop on it - then the words read as one, that line and every
  word, with More and More on Last.fm as its actions.
- **504 [key] About on an album.** **Not done yet.** The same on Dummy's album page, above its songs, the words
  coming in once and never swapped for others; on the phone, tap beside **More on Last.fm** in its row - nothing
  happens; only the words open the page. On the Mac, beside the cover under its badge: the three lines stay three,
  **More** opens every word in a popover beside the page (long words scroll inside it) with the link; make the window
  as short as it goes, at each Row Size - About is one row, "About" and **More…** (the same popover), and the songs
  still show in their box, scrolling inside it. An album
  whose folder has no MusicBrainz tags shows Navidrome's words, or no About at all - nothing empty. Turn on Airplane
  Mode (and WireGuard off): an album opened before still shows its About; one not opened since the app started has
  none.

### The Mac redesign's checks (518-614)

The new look, drawn on the design canvas and built a slice at a time (still app 0.13 (13)): the Mac's first, and the
phones' from the slices after 524-525, each screen redrawn in its own slice. No server change is needed. Until a slice
redraws a phone screen it should look and work exactly as before - each slice's last check is the phones'. As for
404-458: deadwax's plain `http://` address, the home Wi-Fi, signed in as an admin with logins on, installed with
`ios/scripts/install-mac.sh`. Say "pass", or what you saw.

#### The frame and the shared pieces (518-523)

**Not done yet.** The first slice: the title strip, the sidebar as drawn, and the colours, corners, type and controls
every later slice builds its pages from. The pages themselves are still the phone's.

- **518 The title strip.** **Not done yet.** Along the top of the window, 28 points tall with a gradient: the traffic
  lights at its left and the page's name in its middle (Albums, an album's name, Settings, ...). Drag the window by
  the strip: it moves. Open a few pages: does the **Window** menu name each one? Rename a playlist in its Edit: the
  strip and the Window menu take the new name. Sign out: the Window menu says Sign in.
- **519 The sidebar.** **Not done yet.** At its top **deadwax**, then the search field, then text rows with no glyphs.
  Click every row: each opens its page, and the row is lit in purple with its edge. ⌘F puts the cursor in the search
  field; the field's edge turns purple while it has the cursor.
- **520 The look.** **Not done yet.** Open the canvas's Albums beside the Mac app: do the sidebar's colours, the title
  strip's and the purple of the lit row match it?
- **521 Buttons and fields.** **Not done yet.** So far only the sidebar has the Mac's own controls. The search field
  is sunken, and its edge turns purple while it has the cursor. **Yours | All** is drawn as the canvas draws a
  segmented control: a dark well with a thin grey edge, the words grey, the chosen one in light purple on a faint purple
  fill inside its own purple edge - flat, nothing raised. Tab to the switch: its edge turns purple, and ← and → turn
  it. (The raised buttons - glossy, pressed in while held, faded while they can't be used - and the purple one that
  takes Return come with the first page that has them.)
- **522 Everything still works.** **Not done yet.** Every page opens from the sidebar and goes back as before - an
  album, an artist, a playlist, Search, Requests, Settings and each of its pages, Manage's pages and Edit album. Make
  the window as small as it goes (880 x 600): the strip, the sidebar, the page and the bar all fit, nothing cut off.
- **523 The phones.** **Not done yet.** On Green Anole, every tab, the player, Now Playing, Edit album and the EQ are
  as before. The same on Ethan's phone, or "not done yet".

#### The shared look, and the phone's pieces (524-525)

**Not done yet.** The second slice moves the Mac's buttons, fields, chips, switches and colours to where both devices
can use them, and makes the phone's own pieces, which are drawn nowhere yet. Nothing on either screen should change.

- **524 The Mac as R1 left it.** **Not done yet.** The title strip, the sidebar, the colours and the buttons are as
  518-521 found them.
- **525 Both phones.** **Not done yet.** On Green Anole, every tab, the player, Now Playing, Edit album and the EQ are
  as before. The same on Ethan's phone, or "not done yet".

#### Albums and Artists, and the Library's top (526-531)

**Not done yet.** The Mac's Albums and Artists become column lists under their own toolbar - Play, Shuffle, Sort,
Grid | List and Find - with their counts in the status bar. On the phone the Library's top is redrawn as one row: the
magnifying glass at the left, the ••• at the right - bare white glyphs (612) - and between them the switch of the
pages, in the order you keep (Edit order), the page you're on white over a purple line - no "Library" title and no
row of buttons under it. Under the row each
page has one quiet line of words: how many, its order (tap it to change it) or Playlists' **New Playlist…**, and at its
end Albums' grid and list marks, then **Yours | All** with a library of your own - white where you are, purple what a
tap goes to (since 654, grey until chosen and the chosen one underlined). **All** shows the whole collection's albums,
artists and songs as the pages, where the •••'s All music
used to push them. The ••• is Shuffle, **Downloaded**, Refresh and Edit order.

- **526 Albums as a list.** **Not done yet.** On the Mac, choose **List** in the Albums toolbar: every other row is
  faintly striped, and a clicked row is lit purple inside a purple edge. ↑ and ↓ move the lit row, ⌘↑ and ⌘↓ to the
  first and the last; Return, or a double-click, opens the album; a right-click gives the album's menu. Play is
  dimmed until the lit album's songs have come, then plays it - and the playing album has a purple ▶ after its
  title. Hold ↓ down a long list: the lit row runs down it, and Play wakes only once it stops. Choose **Grid**:
  the lit album is still lit, and Play plays it (see 961); with nothing lit, Play is dimmed and its tooltip says
  "Select an album to play it." Shuffle still shuffles.
- **527 Grid and List.** **Not done yet.** On the Mac, choose Grid or List, quit the app and open it again: it is as
  you left it. The phone keeps its own choice: changing one doesn't change the other.
- **528 Artists.** **Not done yet.** On the Mac's Artists, as a list, pick an artist: their Songs, Plays and Last played
  agree with Navidrome's own pages for them (Last played says today, yesterday, "3 days ago", "last week" or a date).
  An artist on a split album or a compilation whose album artist is someone else counts it in their Albums but not
  in their Songs or Plays - Navidrome's own count against the album's own artist. The status bar's albums count
  each album once. Left open past midnight, "today" becomes "yesterday".
- **529 The Library's top.** **Not done yet.** On the phone, the Library's top is one row - the magnifying glass, the
  switch of the pages and the •••, 16 points in from each edge - clear of the Dynamic Island, and still clear after
  opening Now Playing and going back (the island's part is
  [652](#the-librarys-top-out-of-ioss-bar-again-652)'s since 27 Nov). The page's quiet line is under it, its words and
  marks bare, nothing boxed.
  VoiceOver reads the magnifying glass by the page's Find ("Find in albums"), the switch as "Library pages" with the
  page you're on selected, then "More for the Library"; on the line, Grid and List with the one showing selected, and
  Yours | All as "Your library or all music" with the side you're on selected. At the largest text size (and the
  accessibility sizes) on a narrow phone, nothing is cut short: with four pages (logins off) the switch moves under
  the glyphs - at the standard text size too, on most phones - and Yours' three pages at the two largest standard
  sizes, All's at the largest (VoiceOver then reads the magnifying glass and the ••• before the switch under them), and
  a line too long for one first drops its count's word ("140 · Recently added"), then goes on to a second.
- **530 The pages.** **Not done yet.** Tap each page in the switch: the page moves to it and it lights. Swipe between
  the pages: the lit page follows. **••• > Downloaded** opens Downloaded; turn WireGuard off on Yours and the ••• has
  **Your Albums** in its place instead. The order on a page's line changes the order, the grid and list marks at the
  end of Albums' line switch it (the one showing white, the other purple - grey since 654), and pulling a page down
  still shuffles. With a library of your own, **All** at the end of a page's line shows the whole collection's Albums,
  Artists and Songs, and **Yours** your own again - Songs never beside your own albums; the side you're on is white,
  the other purple (grey since 654). On All's Songs, turn WireGuard off: All and its Songs stay; tap Yours, and
  Yours | All goes until deadwax is back. The magnifying glass opens Find under the top; Cancel closes it.
- **531 Both phones.** **Not done yet.** On Green Anole, the rest - the other tabs, the player, Now Playing, an album,
  Edit album and the EQ - are as before. On Ethan's phone, 529 and 530, or "not done yet". At the standard text size,
  Albums' line on Green Anole drops its count's word with a count in the thousands and **Year, Newest First**, or
  while Find finds under a longer order ("12 of 140 · Recently added") - say whether the bare number reads well. Should
  either be 375 points wide (an SE or a mini), the line keeps to one line for a library's count under any order;
  Find's count still sends grid, list and Yours | All on to a second line as you type under **Year, Newest First**,
  or under **Recently Added** or **Year, Oldest First** in a library in the thousands ("12 of 2318") - say whether
  that reads well.

#### The side panel's tabs, and the Now Playing sheet (532-538)

**Not done yet.** The third slice: on the Mac the side panel becomes one panel with tabs along its top - Queue, Lyrics,
Info and EQ - and on the phone Now Playing's Queue, Info and the EQ become one sheet with a strip of its own, opened
from a new row of five buttons along Now Playing's foot. Every word that said Up Next says **Queue** now, on the phone
and the Mac (the web app keeps Up Next). Each tab's page is still the one it was until a later slice redraws it.

- **532 The tabs.** **Not done yet.** On the Mac, open the side panel (**View > Queue**): along its top four tabs,
  **Queue**, **Lyrics**, **Info** and **EQ**, the one showing lit, and the panel 400 points wide. With the window 1280
  points wide or more it sits beside the page, which narrows for it; narrower, it lies over the page's right edge with
  a shadow. Click each tab: its page shows, and only its.
- **533 The keys.** **Not done yet.** ⌥⌘U, ⌥⌘L, ⌘I and ⌥⌘E each show their tab - opening the panel if it's shut,
  switching to it if another tab shows - and the View menu ticks it. The same key again closes the panel, as Escape
  does (with the cursor in a text field, Escape leaves the field first). The bar's Queue, Lyrics, Info and EQ buttons do
  the same (since the bar's redraw, 546).
- **534 Info's subject.** **Not done yet.** With nothing selected, Info's heading says **Playing** and the song playing's
  Info is under it. With Lyrics showing and nothing selected, let the last song play out (Repeat off), then click the
  **Info** and **Queue** folder tabs: each says **Nothing playing** under its name, never a blank page. Once the
  Library's lists select a row on a click (the next slice), select an album: the heading says **Selected Album**, with
  the album's Album info under it - and an artist: **Selected Artist**, their name and **Go to Artist**. Until then,
  "not done yet".
- **535 The EQ in the panel.** **Not done yet.** On the EQ tab, every control works as on the EQ page: the switch,
  Preset, the sliders, Correction, Other outputs, Advanced. Settings > Playback's **EQ** row opens the tab. **Import…**
  on it opens its preview as a sheet over the window. With the panel shut, or on Lyrics, choose a file in **File >
  Import EQ File…**: the panel shows the EQ tab and the preview comes up over the window, as before - one EQ, never a
  second EQ page over the tab. Again by dropping a `.txt` on the window, and with Finder's **Open With**. Import and
  Cancel each put the preview away and leave the tab showing.
- **536 The bottom row.** **Not done yet.** On the phone, Now Playing's foot has five, each an icon over its name:
  **Queue**, **Lyrics**, the output (AirPlay, the name of where it's playing under it), **Info** and **EQ**. Each opens
  what it names. **Lyrics** shows the lyrics in the cover's place, and again puts the cover back - it never opens the
  sheet. The **•••** is at the top right beside the look button (**Turntable** since R4b). Tap the output's name, not its icon: AirPlay's list
  opens. With VoiceOver, the output reads "AirPlay", then where it's playing. Set a speed off 1x on the turntable:
  back on the cover, the chip shows just above the row, over the gap between the output and Info. Tap the very left
  and right of Info and the output's right edge, close beside the chip: each opens what it should and the speed stays;
  only a tap on the chip goes back to 1x. Is the band it sits in a gap that looks meant, with the chip off 1x and at
  1x? On the phone with the smaller screen, is the cover (and the turntable) still a comfortable size? Download the
  Queue from the •••: "Downloading 23 songs from the Queue" stays between **Close** (the arrow until R4b) and the look
  button, and the look button works while it shows. With Shuffle on, VoiceOver reads the Queue as "Queue - Shuffle on" and the EQ as "EQ,"
  and its setting.
- **537 The sheet.** **Not done yet.** **Queue**, **Info** or **EQ** opens one sheet: **‹ Now Playing** at its top,
  then the strip - **Queue**, **Info**, **EQ** - and the page. Tap the strip: the sheet moves between its pages without
  closing. The EQ works there as on its own page. Share an EQ `.txt` file to deadwax while Now Playing is up, with the
  sheet on the Queue: it moves to EQ, the file's preview over it. Again with the cover full screen: the cover closes,
  then the sheet opens on EQ with the preview. A swipe down from Now Playing's top still closes Now Playing.
- **538 Both phones.** **Not done yet.** On Green Anole, everything else - every tab, the player, Edit album, Settings'
  EQ - is as before. On Ethan's phone, 536-537, or "not done yet".

#### The Queue, Info and the EQ inside (539-542)

**Not done yet.** The sheet's three pages in the new look, on the phone: the **Queue**, **Info** and the **EQ** as
drawn, each with **‹ Now Playing** and the strip at its top. On the Mac the side panel's Queue and Info tabs get the
time left and Played. Play an album with songs still to come, and add a song or two with Add to Queue.

- **539 The Queue.** **Not done yet.** On the phone, open **Queue**: **History**, **Clear** and **Edit** at the top
  right; the song playing first, lit, with no heading over it; the songs you added after it, each with its artist and
  album; then "Next from" the album with each row its title (since 2 Dec over its artist); and along the foot
  **Shuffle**, **Repeat** and the time left ("8 songs · 33 min left"). Count the songs after the one playing: the
  number matches, and the minutes come down as the song plays - what you've played isn't counted. History scrolls up to what you've played; a tap on a
  song there goes back to it, as before. Clear takes Playing Next out. Edit's handles move songs and its minus takes
  one out; Done ends it. A tap on a song plays it. At the largest text sizes History and Clear are in the **•••**
  beside Edit, nothing at the top is cut off, and the time left goes under Shuffle and Repeat. Near the end of the
  last song it says "under 1 min left", never "0 min". On the Mac, the panel's Queue tab shows the time left at the
  left of its foot, in the status bar's type.
- **540 Info.** **Not done yet.** On the phone, open **Info**: the song at the top, then **This song** - Format,
  Track, Length, Size ("24 MB · 921 kbps"), Played ("19 times · today", or the day it last played) and the rest - and
  **The Album**, then **Go to Album** and **Go to Artist**, each opening its page with Now Playing put away. A song
  never played has no Played row. Leave Info up past midnight (or set the phone's clock past it): "today" becomes
  "yesterday". As an admin, choose **Debug**, move to the Queue and back: Debug is still chosen. On the Mac, the
  panel's Info tab has Played among the song's rows.
- **541 The EQ.** **Not done yet.** On the phone, open **EQ**: the output's button at the top - "Output" and its
  name - opens AirPlay's list, and VoiceOver reads it as the output, "Connected now" or "Not connected"; **EQ on** at the
  top right is a purple switch, and VoiceOver reads it as a switch, "EQ for" the output, on or off - at the largest
  text size the switch alone, nothing cut off. Touch and hold a filter in Advanced: **Delete**; an output under Other
  outputs: **Rename** and **Forget**; Correction, after changing an AutoEq correction in Advanced: **Back to
  AutoEq's** - none of them opens the filter or the output first. The filters' switches are purple. The curve sits on
  the page, with no well; Correction, Tone and Advanced are groups, each a grey heading over its rows with no panel;
  the output's name and its caret are purple, with no face; the sliders' tracks are sunken and their knobs round.
  Every control does what it did, and the sound is as before: the switch, Preset, the sliders, Correction, AutoEq's
  suggestion and its **Not Now**, Other outputs, Advanced and its filters. Connect other headphones with the EQ up:
  the page follows the output - but not with Preset's list or a filter's page open over it, and it catches up when
  you come back. In Advanced, open a filter, type a frequency and go **Back** without tapping elsewhere: the new
  frequency is kept. Again with the strip, and with the sheet swiped away. From Settings > Playback > EQ the page is
  the same, with the switch under the output's button. On the Mac, the panel's EQ tab in Advanced: each filter's row
  in the List's own type, its switch in the app's colour, as before.
- **542 Both phones.** **Not done yet.** On Green Anole, everything else - every tab, the player, Now Playing, Edit
  album, the EQ from Settings - is as before. On Ethan's phone, 539-541, or "not done yet".

#### The player bar, the mini player and the tab bar (543-549)

**Not done yet.** On the Mac the player bar along the window's foot is redrawn: the five keys in one row, a display
the bar's whole height, and the tools - Queue, Lyrics and Info joined in one strip, then the EQ, where it's playing and
the **•••**. On the phone the mini player and the tab bar take the new look. Queue an album or two first.

- **543 The bar.** **Not done yet.** On the Mac the display fills the bar's height, its three lines as drawn. (The bar
  is 66 points tall. The display's cover sits flush at its left, the bar's height, with no gap round it; beside it the
  title, with **Next** and the song that then plays at the right; under it the artist and album, with a readout like
  "3 of 11 · FLAC 16/44.1" at its right; then the time played, the scrubber and the time left. Click the artist and
  album: the album opens. Click the cover: it opens full size. Hold the pointer over a cut-short title: it shows
  whole. Narrow the window: the first line leaves out Next when it has no room for it, and the second line its
  readout, each on its own - so either can go first, by how long the names are; nothing runs past the display.)
- **544 Next.** **Not done yet.** Under shuffle, both repeats and at the last song, it names the song that then plays,
  or nothing. (With Shuffle on, Next is the song Next on the keys plays. At an album's last song with Repeat off it
  names nothing; with Repeat all, the album's first song; with Repeat one, nothing - the song plays again. A shuffled
  album's last song with Repeat all names nothing until the next round is shuffled, a moment later. The readout's "3
  of 11" is the song's place in what you queued: played in order, its place in the album or playlist; shuffled, in the
  order they play; a song you added with Play Next has none. Quit and reopen the app some 50 songs or more into a
  shuffle, in a list of more than 2,000 songs shuffled, or in a library's shuffle you took a song out of: no number
  until the next time round, never a wrong one. A list played in order keeps its number, however long.)
- **545 The keys.** **Not done yet.** All five work. Space plays and pauses, except in a field. (Shuffle and Repeat
  light while on; Repeat goes off, all, one. Play shows a spinner while a song loads. During a library's shuffle,
  Shuffle is dimmed. With the cursor in the sidebar's search field, Space types a space.)
- **546 The strip and the output.** **Not done yet.** Each button opens its tab. The output names the route; AirPlay
  picks another. (Queue, Lyrics, Info and EQ each open their tab of the side panel and light while it shows; the same
  button again closes the panel. Lyrics is dimmed for a song with none. The **•••**'s Info and EQ show theirs too.
  The output's name is the one the EQ uses. In a window under 1000 points wide the name is left out, the AirPlay
  button kept, and the name shows when you hold the pointer over it.)
- **547 The mini player.** **Not done yet.** On the phone, as drawn. A tap or a drag up opens Now Playing; across the
  title skips, across the top seeks; VoiceOver offers Next and Previous. (60 points tall, black under a thin line,
  the cover flush at the left with no line at its right, a thin purple line along the top for the time played, and
  Play and Pause alone at the right with no circle round them. There is no skip button. A drag across the very top
  seeks, the time shown over your finger.)
- **548 The tab bar.** **Not done yet.** The lit line over the shown tab, the badge, at the largest text size too.
  (The bar is black under a thin line. The shown tab is purple, with a short purple line on the bar's top edge over
  it; the others grey. Requests' count sits over its icon's top right corner. At the largest text sizes the bar
  grows only so far; touch and hold a tab to see it bigger.)
- **549 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 547-548, or "not done yet".

#### Now Playing's face (550-552)

**Not done yet.** On the phone alone (the Mac never opens Now Playing): Now Playing's top, its cover, its title and its
scrubber take the drawn look - the phone's flat look was drawn from this screen. Queue an album of a dozen songs or so,
FLAC if you have one, and open Now Playing.

- **550 The face.** **Not done yet.** As drawn. "3 of 11" and the format match the song; the transport works as
  before. (Along the top, **Close** at the left, **Turntable** and **•••** at the right: purple, with no box round any
  of them, each easy to tap. Close closes Now Playing; so does a swipe down from the top row or the cover. The cover
  is as wide as the screen less the same margin either side as everything under it. The title is white and bold,
  "Artist — Album" under it in purple - tap it: the album opens. Nothing is beside the title (since 655): between the
  scrubber's two times, one small typewriter line a shade dimmer than they are, "3 of 11 · FLAC 16/44.1" (or "3 of 11 ·
  MP3" for a lossy song) - skip a song: the number moves on; add a song with Play Next and play it: no number, the
  format alone. At the largest text sizes it goes under the times, on a line of its own (655). The scrubber is
  sunk into the page - a dark track with a thin line round it, the part played grey inside it - and grows under your
  finger as before; tap and drag still seek where you let go, and VoiceOver still reads "Position in the song" and
  moves 5 seconds a swipe. Its times under it are in the typewriter figures and hold still as they count. Shuffle,
  previous, play/pause, next and Repeat look and work as they did. Download the Queue from the •••: the notice shows
  between Close and the buttons at the right and covers none of them. Make the text two sizes up from the default
  (xxLarge) and do it again: the notice lies across the screen just under the top row, over the cover, no word broken
  in half - and at the largest accessibility size it is no bigger than at the largest standard one. Touch and hold
  Close, Turntable or the ••• at the accessibility sizes: each shows large.)
- **551 The turntable.** **Not done yet.** Turntable swaps the look, the speed shows, and Lyrics take the cover's
  place, as before. (Tap **Turntable**: the record, with **Cover** where Turntable was; tap Cover: the cover again.
  VoiceOver reads them "Show as a turntable" and "Show the cover", as before. On the turntable the title and "Artist —
  Album" are as they were - centred, "Artist — Album" grey - with no number or format beside them. Set a speed off 1x: the readout on the turntable, the
  chip above the bottom row on the cover. Tap **Lyrics**: they take the cover's place, the top, the title and the
  buttons stay put, and scrolling them never closes Now Playing; tap Lyrics again: the cover. A song whose lyrics
  can't be fetched shows **Try Again** as a purple word, with no box.)
- **552 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 550-551, or "not done yet".

#### An album, Playlists, a playlist (553-558)

**Not done yet.** On the Mac an album's page, Playlists and a playlist's page become its own: a toolbar, a column list
of the songs (or the playlists) and the facts in the status bar. On the phone an album's page and a playlist's are
redrawn: square, the cover at the top, **Play** and **Shuffle** side by side, and the bar's **•••** holding Download
where the download button was. Nothing is played, added or downloaded any differently.

- **553 An album.** **Not done yet.** On the Mac every toolbar action works. Plays match Navidrome's; Properties matches
  the folder. (The toolbar: **Play**, **Shuffle**, **Add to Queue**, **Add to a Playlist…**, **Download** and, if you
  may edit the album, **Edit** at its end; it fits a window of 880 and one of 1280 with the side panel open - should it
  ever not, it folds to Play, Shuffle and a **•••** with the rest. Download downloads at once with nothing of the
  album on this Mac, otherwise it is a menu saying how far it has got. A song played no times shows no number under
  **Plays**, never 0. An album of several discs, or with a disc titled, has a heading row above each disc's first
  song ("Disc 2 · Live"), its songs numbered 1, 2, 3 under it. A double-click or Return plays from a song; a
  right-click on a song, or on the top of the page, gives its menu. **Properties** shows Released, Added, Format, Size
  - only when every song gives its size - and, for an admin, the Folder (Folders for more than one) as Album info
  shows it, with logins off too. Under the album's name: "Played yesterday · 12 times", once it has been played.)
- **554 Playlists.** **Not done yet.** The columns are right. On a playlist, Play, Edit order, Rename and Delete work.
  (Playlists' columns: Playlist, Songs, Length, Whose - Yours, the owner's name, or From a file - Changed and On this
  Mac, the name keeping room in a window of 880 and one of 1280 with the side panel open. Yours come first, then
  those shared with you, then those from files. **New Playlist…** makes one and opens it; Play and Shuffle play the
  playlist selected once its songs have come - type in Find until it's hidden and they dim. Offline with nothing
  downloaded, the status bar says nothing, never "0 playlists". A playlist's **Edit** opens the form - drag the songs
  into order, change the name, **Delete Playlist** at its foot - and **Done** saves it.)
- **555 Played.** **Not done yet.** Albums' Info and the album page agree on when and how often it was played. (Leave
  the page open past midnight: "today" becomes "yesterday" on both.)
- **556 An album on the phone.** **Not done yet.** As drawn. The ••• adds to the queue, to a playlist, and downloads,
  saying the download's state. Play, Shuffle, the pull and a row's swipe work. (The top row: ‹ back, **Edit** if you
  may edit the album, then the **•••**: Add to Queue, Add to a playlist…, Download - headed with how far it has got -
  then Album info and Refresh. No Play Next or Play Last. Play and Shuffle are 48 points tall, side by side - Play
  the purple button, Shuffle its word in purple with no face; at the
  largest text sizes they stand one over the other. At the largest text size a song's number - even 100 or more - has
  its room before the title. With VoiceOver a song reads its number first, then its title, and its actions hold
  **Add to Queue** once.)
- **557 A playlist on the phone.** **Not done yet.** Edit, Play, Shuffle and Download work. (The •••'s Download items
  are headed with the playlist's line; each song's album shows under its title. A playlist that has gone, or has no
  songs, still offers **Remove Download** in the ••• while a download of it is here. **New Playlist…**'s Create and
  Cancel stand one over the other at the largest text sizes.)
- **558 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 556-557, or "not done yet".

#### An artist (559-563)

**Not done yet.** On the Mac an artist's page becomes its own: a toolbar, a band with their picture, name and facts, Top
Songs, the discography as a table, and the songs of theirs you have played most. On the phone the page under the top is
redrawn flat: **Play** and **Shuffle** side by side, a strip of Studio only and Everything, and the albums on thin lines.
Nothing is played, asked or opened any differently. Open an artist with a few albums of yours and some you don't have,
with Last.fm on.

- **559 The band.** **Not done yet.** On the Mac: the name, the facts, the listeners and the chips. (Their round
  picture, their name, who they are on MusicBrainz - "Group · Sydney · since 1973" - under it, then "2.3M listeners"
  once Last.fm answers, and at the band's right the chips: "6 in your library" in green, "2 in the collection", "10
  more to get". The toolbar: **Play**, **Shuffle**, then Studio only | Everything once their albums on MusicBrainz are
  asked, and - only for someone who may - **Artist Images…**, **Move Albums…** and **Which artist is this?** at its end;
  in a window of 880 those three fold into a **•••**. The status bar: "16 albums", "6 in your library", "59 songs".)
- **560 Top Songs and Your most played.** **Not done yet.** Each plays from the tap; Your most played matches the
  albums' plays. (On the Mac a double-click or Return plays from a song, as an album's songs do; a top song you don't
  have opens the album you don't have, its row spinning while it's asked; a right-click on a song you have gives its
  menu. Top Songs shows all ten, with "From Last.fm" under it, and comes after the discography when Last.fm answered
  late. Your most played lists each song once - a song on two pressings is one row, its number the most-played copy's, the number its album's
  page shows under **Plays**. A song you have never played isn't listed.)
- **561 The discography.** **Not done yet.** Each album shows its format; Play, Open and Get work. (Columns: Album,
  Year, Songs, In your library - the chip, then the album's format, "FLAC · 24-bit / 96 kHz", once its songs have come,
  or "2 pressings" for one of theirs you hold twice, or "not in your library" - and the buttons. An album of yours has
  **Play** and **Open**; one nobody has, **Get**, which opens the album you don't have; one of theirs the library holds,
  **Open**. A double-click or Return opens a row; a right-click on an album of yours gives its menu. Studio only and
  Everything change the rows. Offline an album with nothing on this Mac is dimmed and does nothing. The table is as
  tall as its rows at every View > Row Size: the page scrolls, never the table.)
- **562 An artist on the phone.** **Not done yet.** As drawn. Top Songs plays; Get opens the album you don't have; the
  managers' two open their sheets. (Under the round picture and the name, who they are on MusicBrainz and the
  listeners; **Play** the purple button and **Shuffle** its word in purple, side by side - one over the other at the
  largest text sizes; Top Songs' five on thin lines with **See All**; then the strip: **Studio Only** and
  **Everything**, the chosen one white over a short purple line, then - only for someone who may - **Artist Images…**
  and **Move Albums…**, which open their sheets and are never shown chosen; then **Albums** with its count at its end,
  "16 · 6 yours", and each album on a thin line: yours and theirs the library holds with the chevron, one nobody has
  with **Get** in purple words. The bar's **•••** holds Which artist is this?. With VoiceOver an album is one item -
  "Low, 1977 · not in your library" - its actions holding Get; a top song you have is one item whose actions hold Add
  to Queue and Add to a playlist….)
- **563 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 562, or "not done yet".

#### Search, Get and Sources (564-569)

**Not done yet.** On the Mac, Search is one table under a toolbar, an album you don't have's page has its own toolbar
and tracklist table, and Choose a source opens in the side panel as its **Sources** tab. On the phone Search, an album
you don't have's page and Choose a source are redrawn flat. Nothing is searched, played or got any differently. Have
a search in mind that finds your music and albums you don't have ("portishead" does), and a pressing you could get.

- **564 Search.** **Not done yet.** On the Mac the groups and the kinds are right; Play, Open and Get work on the rows.
  (Under "Results for “…”" in the toolbar: All, Artists, Albums and Songs, and **Search Soulseek by Hand…** at the
  end. The table: Top results, then Artists, Albums and Songs as heading rows, each row its cover and name, its kind,
  artist, year and where it is in your library - "in your library" a small green chip - and its button: **Play**
  plays the song from its album, **Open** opens your album or artist, **Get** opens an album you don't have's page. A
  kind narrows the search itself - Albums finds up to 50 albums and the albums you don't have - not just the rows
  already shown, and the one chosen stays lit. Double-click or Return does a row's button - a double-click on a button
  is that button's alone; ↑ and ↓ move; a right-click on a song or an album gives its menu. Every other row is striped,
  starting again under each heading. Scroll down, then choose another kind or type other words: the list starts at
  its top again. Make the window 880 wide, then open the side panel at 1280: the year, then the kind, then the artist
  give way, nothing scrolls sideways, and the toolbar's kinds fold into one pop-up where they don't fit. View > Row Size
  changes the rows. The status bar counts what's shown.)
- **565 Get.** **Not done yet.** Sources opens beside the page; its chips, Sort and Get work; leaving the page closes
  the tab. (An album you don't have's page: **Get the Album**, **Pressing** and its pop-up, "7 pressings", **Open
  Artist** in the toolbar; the cover, title, artist and the pressing's facts; the tracklist's #, Title, Against the usual
  tracklist and Length, a song you searched for in purple and selected. Get the album opens **Sources** first among the
  side panel's tabs - the page stays put. Beside Sort is **Sample Rate** ▾ (any, or at least 44.1, 48, 88.2 or 96 kHz:
  a folder whose worst file is under it, or that says no rate, is hidden), and at the right how many were found - "14
  found", or "3 of 14" while the filters hide some. Under the cards, "Speeds are each peer's own average." (or, where a
  card shows what you got from that peer before, that it's that, else their own average). Switch to the Queue and
  back: the chips, Sort and Sample rate are as you left them. Choose another pressing: the Sources tab goes, and Get the
  album searches for the one chosen. Go back to Search, or to another page or sidebar row: the Sources tab is gone, and
  Get the album again searches afresh. A card's Get closes the tab and shows Requests with the download in it. With
  VoiceOver, a Search row reads as one, its buttons as its actions, and its own action is its first button's.)
- **566 By hand.** **Not done yet.** On the Mac, Search's **Search Soulseek by Hand…** opens Requests with the cursor
  in its toolbar's Artist field; type an artist and album and Search: Choose a source opens as it does from Requests.
  (Without Get albums, the button isn't there.)
- **567 Search on the phone.** **Not done yet.** As drawn: each kind narrows the search; a song plays from its ▶. (The
  chips are words on a thin line, the chosen one white over a short purple line, and choosing one asks for that kind
  - Albums lists up to 50, with the albums you don't have after yours. Top results and each section have a heading,
  **See All** in purple at its end. Each row is flat on the black page with a thin line under it, ending in a small grey
  ▶ for a song that plays, **Get** in purple for an album you don't have, › for a page. Tap a song with ▶: it plays at
  once from its album. A song's swipe right adds it to the queue; its ••• is as before. The field at the top is a square,
  sunken box with a magnifying glass, its edge purple while you type - not iOS's rounded one - and stays put as the
  list scrolls; type and the list follows as before, ✕ empties it, the keyboard's Search key puts the keyboard away.
  (26 Nov) The big **Search** title is in the top bar's own row, at its left, with the field straight under it - no
  empty row above the title - and stays as the list scrolls; nothing is under the Dynamic Island, before and after
  opening Now Playing and coming back. At the largest text sizes a title takes up to three lines.)
- **568 Get and Sources on the phone.** **Not done yet.** As drawn. Get, the pressing, the filters, Sort and a card's
  Get work. (An album you don't have's page: the square cover, its title and artist, its line ("1997 · Album · not in
  your library") in small grey type - only a "maybe in your library" in a dashed box - **Get the Album** the purple
  button across the page, then **Pressing** and the chosen pressing in purple with a ▾ - tap it for the picker - then
  the facts in small grey type ("Cat. no. … · 7 pressings", at the largest sizes on as many lines as they take), what
  deadwax already has as words on the page with no box, and **Tracklist** with "11 songs · 49 min" beside it, a song
  you searched for in purple with a purple bar. Choose a source: **Close** at the top left, the filters as words on a
  thin line, **Sort** and its pop-up, then **Sample Rate** ▾, with "14 found" at the right ("3 of 14" while the filters
  hide some - under the pop-ups where the text is large), and each source a card with no grey face and a thin line
  under it; the best match's **Get** the purple one. Close, or a swipe down, stops the search as before.)
- **569 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 567-568, or "not done yet".

#### Requests (570-573)

**Not done yet.** Requests in the new look: on the Mac a table of its own, with Search Soulseek in the toolbar and the
counts and speed in the status bar; on the phone the drawing's cards with their meters. Start a download or two first,
so something is downloading, waiting and done.

- **570 The table.** **Not done yet.** On the Mac the groups, the progress and the speeds match slskd. Cancel and Next
  peer work. (The groups are Downloading, Waiting, Needs attention and Done, each only with rows; All | Active | Done
  narrows them; the status bar counts each and sums the speed. Next peer is the row's **Another Source**; **Same Source
  Again** is in its **•••** and its right-click. ↑ and ↓ move between rows. A word cut short in Progress shows whole
  when you hold the pointer over it. In a narrow window the toolbar's fields narrow, and beside a side panel All,
  Active, Done and Clear done fold into one pop-up.)
- **571 Manual search.** **Not done yet.** Search from the toolbar; a Done row opens its album. (Artist, Album and
  **Search** open Choose a source - Return in Artist goes to Album, Return in Album searches; a Get from it shows in
  the table. A done row's **Open**, a double click or Return opens the album; **Play** plays it.)
- **572 Requests on the phone.** **Not done yet.** As drawn. Meters and speeds match slskd; Cancel, Next peer and the
  manual search work; a Done row's ▶ plays. (A card has no grey face, a thin line under it, the cards one under
  the other; the ✕ and the ▶ are bare purple glyphs; everything is square; the line under a meter reads like "3 of 11
  files · 244 KB/s". Next peer is **Another Source**; Search Soulseek… is the first row.
  At the largest text sizes a card's two buttons stand one over the other, their words on more than one line.)
- **573 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 572, or "not done yet".

#### Downloaded, Settings and Sign in (574-579)

**Not done yet.** Settings, Downloaded and the sign-in in the new look. Settings keeps every page and every row it has
today, drawn flat on the phone, as boxes on the Mac - nothing new to set, and nothing gone. Download an album or two
first, and start one more so something is coming.

- **574 Downloaded.** **Not done yet.** On the Mac the counts, the sizes and the free space agree with Finder. (The
  sidebar's **Downloaded** is a list: **Albums | Playlists** at the top left, **Remove All…**, which asks first, and
  **Find** at the right - type part of an album's name or its artist. Until you've answered it, the phone's **Download
  your library?** question sits over the albums. The columns are Album, Artist, Songs ("7 of 13" when only some are
  here), Size and On this Mac - a meter while it downloads, amber words if some of it didn't, otherwise the day its
  last song came: today, yesterday, 4 days ago, 21 Nov. A double click or Return opens it; a right click has its
  page's ••• items, Remove Download among them. **View > Row Size** makes the rows and covers bigger. The status bar
  says the albums, songs and size on this Mac, how many are downloading, and the free space at its right - compare the
  size with the deadwax folder's in Finder, and the free space with Finder's.)
- **575 Settings.** **Not done yet.** On the Mac each row does what the phone's does; Sign out works. (Settings is one
  page of boxes, each note under its control - one column in the window's first size and beside a side panel, two
  only when the window is about 1300 points wide or more: Playback - Gapless (a fact, not a
  checkbox), Normalization's four, **Open the EQ** opening the side panel's EQ; Getting albums - When I click Get,
  Quality floor and Format (empty and dimmed until deadwax answers), **Confirm before cancelling**, its note naming
  Requests' **Cancel** and **Leave**; This Mac - what's downloaded, the free space, Storage limit, Download over,
  **Show Downloaded**, **Downloading and Downloaded…** (the full Downloads page - its two switches the Mac's own and
  clickable, its rows not squashed), the address with **Change
  Address…**, and **Debug…** for an admin; Account - who you are, **Admin** for an admin, that your sign-in is kept in
  a file on this Mac, **Change Password…** and **Sign Out**; About. **Server Settings** and **Sign Out** are in the
  toolbar too. Change a choice here and see it on the phone - Getting albums' three follow you; Normalization, the
  storage limit and Download over are this Mac's own.)
- **576 Sign in.** **Not done yet.** On the Mac: Sign out, then back in through one dialog; a wrong address says so at
  Check. (The dialog has Where deadwax Is - the address and **Check** - and Who You Are - Name and Password - and
  **Sign In** stays dim until Check has found deadwax at that address. Type a wrong address and Check: the dialog
  says what went wrong, in the words the server address screen used. Return in the password checks until Check has
  answered, then signs in. With logins off, Check opens the app.)
- **577 Settings on the phone.** **Not done yet.** Every page and every row is there, flat; the switches work with
  VoiceOver. (Settings opens on a card with your initial in a circle, your name, the address in the typewriter face,
  **Admin** for an admin and **Sign Out**; then Getting albums, Playback and Downloads; Manage; Account, This phone and
  About - each a row with a › that opens its page, none of them a grey box. Each page is the same: its rows on thin
  lines, its notes under them in grey. The switches - Confirm before cancelling, Pause winds the record down, Download
  your library and Only while charging - are the purple ones; with VoiceOver each reads as a switch, on or off, and a
  double tap turns it. Settings > Downloads keeps its storage bar, Storage limit and Download over, and its albums and
  playlists are rows like the Library's Artists: a cover, the name, a line under it. Change password's three
  boxes and its purple **Change Password**.)
- **578 Sign in on the phone.** **Not done yet.** Sign out, then back in on one screen: Where deadwax Is, **Check**,
  then Who You Are and **Sign In** - which stays dim until Check has answered for the address in the box. (A wrong
  address says what went wrong under the box. The cursor starts in the first empty box, and at the largest text
  sizes Check goes under the address. This phone > Change Address is the old screen, in a box now.)
- **579 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 577-578, or "not done yet".

#### Edit album, the folder list and Release (580-584)

**Not done yet.** Edit album in the new look: on the Mac one page, Settings' **Edit an Album** - every album folder at
the left, the one you pick at the right; on the phone the sheet's first page drawn flat, with a strip across it and
**Revert** and **Apply** at its foot. Tags, Artwork, Lyrics and Delete are tabs beside Release - 585-589 go
through them. Have an album whose tags you don't mind changing and changing back, and one or two in Needs a look.

- **580 Edit an album.** **Not done yet.** On the Mac pick a folder: the header and Release fit one screen, with Apply
  in view. (Settings' **Edit an Album** opens the page: the folders down its left in the Library's order - by artist,
  "AC/DC" after "Abba", "dEUS" among the D's - **Find folders** to narrow them, **All | Needs a Look** to show only
  what Needs a look lists, an amber count on each with something to look at and **New** on one just added, and the
  status bar saying how many folders show and how many need a look - the same number as the sidebar's **Needs a
  Look**. Click one and, a moment later, the right shows it: its
  cover, the album, the artist, the formats and size, its path in the typewriter face, **Matched to MusicBrainz** or
  **Not matched**, and **Open Album**; then **Release | Tags | Artwork | Lyrics | Delete** as tabs, and Release's
  boxes - Pressing (search and Find releases, the pressings to click), Fields, Cover and What Apply does - two columns
  in a wide window, one in a narrow one. **Revert** and **Apply** are at the foot whatever the window's size. Tab goes
  through the search and the five fields in order. Tags, Artwork, Lyrics and Delete: 585-587.)
- **581 Apply.** **Not done yet.** What Apply does shows the change; after Apply, the album and Navidrome show it;
  Revert undoes it. (Change the edition, say: What Apply does says what will change - **Show Every Change** lists
  each file's. **Apply** says what it's waiting for while it runs; while it does, the window can't be closed, there's
  no Back, and clicking another folder does nothing. Then the album's page and Navidrome show the change. Type
  something else and **Revert** puts the fields back as the folder has them - nothing is written. With something
  typed, clicking another folder, or another album page's **Edit**, asks **Discard changes?** first; **Keep Editing**
  is Return's.)
- **582 From an album.** **Not done yet.** An album page's **Edit** opens this page on that folder. (The Edit album
  page comes to the front with the album's folder picked in the list. **Open Album** goes back to the album's page,
  with the Edit page under it. (A Needs a look row opens the editor on Needs a look's own page, beside the list - 590.)
  Open it from
  an album and, while it's still finding the folder, click another tab and come back: it finds it - it never stays
  finding it for good. An album you don't mind losing: its **Delete** tab, **Delete Permanently**, delete it - is its
  album page gone from the Library too, not left behind?)
- **583 Edit album on the phone.** **Not done yet.** As drawn; Release is the strip's first tab (the rest: 588);
  Apply at the foot works; Close with typed work asks first. (The top has **Close**, Edit album and a green
  **Matched** - or **Not matched**. Under the header - its byline and its path, in the typewriter face, a line each,
  cut short with … when long - is the strip: **Release** is this page; Tags, Artwork, Lyrics and Delete are
  tabs of it too (588). Release is four groups with a heading each and no grey boxes: Release (**Choose a
  Release** or **Change…**), Fields (Artist, Album, Year and Original on one line - the years in the typewriter face -
  Edition, each a box you type in), Cover (the two covers, the purple switch, **Compare**) and What Apply does, its
  line to every change an easy tap. **Revert** and **Apply** sit at the foot and stay there under the keyboard -
  none of the fields is hidden behind them. Type, then Close: it asks **Discard changes?**; a swipe down doesn't close
  it. At the largest text sizes each field's label sits over its box, and the two buttons' words take more than one
  line.)
- **584 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 583, or "not done yet".

#### Tags, Artwork, Lyrics and Delete (585-589)

**Not done yet.** Edit album's other four tabs in the new look: on the Mac each is a tab of the Edit an album page,
its button in the foot under it; on the phone each is a tab of the sheet's strip, drawn flat, nothing pushed. What
each writes is what it wrote before. Have an album whose tags you don't mind changing and changing back, one matched
to a release with no cover, no CD art and some tracks without lyrics, and one you don't mind losing.

- **585 Tags.** **Not done yet.** On the Mac tick three tracks, change a field, and **Apply to 3 Tracks** writes
  those three alone. (Tags is the folder's tracks in a list - a checkbox, #, Title, Length, a heading per disc on a
  set - with "Select tracks to edit only those." under it. The box beside it - under it in a narrow window - is
  headed **Edit All Tracks**, then **Edit 3 Tracks** once three are ticked; its fields start at what those tracks
  share, Tab goes through them in order (Title, Artist, Album, Album artist, Track, Disc, Disc title, Year, Original,
  Genre, Composer), each changed one says so with **Undo**, and what Apply would write shows under them. The foot
  says "A field left as it is isn't written." beside **Revert** and **Apply to 3 Tracks** - **Apply to All 10
  Tracks** with none ticked. With something typed, tick another track: it asks **Discard changes?** first, **Keep
  Editing** Return's. Click a row and **See a File's Every Tag…** - or double-click the row - shows everything in
  that file, the pictures inside it too; Done or Escape closes it. With something typed for other tracks, its **Edit
  This Track…** closes the sheet and then asks **Discard changes?**. After Apply the album shows the new tags and no
  file is renamed. With VoiceOver a row is one item - "Track 3, Shoot to Thrill, 5:17, checked" when ticked - its
  actions Select or Deselect and See a file's every tag….)
- **586 Artwork.** **Not done yet.** On the album with no cover or CD art: **Get Cover**, then **Get CD Art** - each
  box shows what came. (The Cover box: the folder's cover - click it to see it full size - and where it is; **Get
  Cover** while there is none; **Compare with This Pressing…** opens the folder's cover beside the pressing's - until
  the pressing's cover has been found, "To replace it, compare it with the release's in the Release tab." instead. The
  CD art box: each picture round (an empty disc, with its hole, while it loads), or an empty disc and "No picture of
  the disc beside the tracks.";
  **Get CD Art** beside "deadwax never replaces CD art it saved." The two boxes sit side by side in a wide window.
  The foot says "Pictures are saved into the album folder." Getting a cover changes no tag and picks no release. On
  an album matched to no release, each box says so and **Go to Release** shows the Release tab. Lyrics: "8 of 12
  tracks have lyrics saved beside them, as a .lrc." with **Get Lyrics** - after it, the line says the new count.)
- **587 Delete.** **Not done yet.** The Delete tab: the question and its guards are as they were; Cancel it.
  (The box says what goes - the cover, the album, its folder, then "10 tracks · 290 MB" and, in amber, "and 3 other
  files:" over their names - who has the album in their library, the whole sentence in amber, and "This deletes the
  folder and everything in it, permanently. There is no undo." in red. The foot says who has it short ("In a
  library: Yours only") and **Delete Permanently**, red, which stays off until the folder has been read. Click it:
  **Delete <album>?** / "There is no undo.", **Cancel** the default - Return cancels. Cancel: nothing is deleted,
  and the tab still says what would go. Deleting a folder picked in Edit an album's list closes the album's page
  wherever it was open, as deleting from the album's own Edit does.)
- **588 The four on the phone.** **Not done yet.** 585-587 on the phone, and Get lyrics. (Tags is a row per track
  run to the screen's edges: a tap on the row ticks it, its › shows everything in that track's file; VoiceOver reads
  the row as one, a double-tap ticking it, See a file's every tag… among its actions. The foot has **Select All** -
  **Deselect All** once every track is ticked - and **Edit 3 Tracks…** (every track with none ticked), which opens
  Edit tags: each field a box you type in, **Apply** at its foot, staying under the keyboard; at the largest text
  size the foot's two sit one over the other, nothing cut off. Artwork: the cover beside what it is, **Get Cover**,
  **Compare Covers…**, CD art round, each 112 across. Lyrics: the line and **Get Lyrics** beside "Nothing saved is
  replaced." - after it runs, the line says the new count. Delete: Tracks, then "and 3 other files:" in amber over
  their names, In a library and Folder, the warning in red, **Delete Permanently** red at the foot - its question
  the phone's action sheet; Cancel it. No grey boxes on any of the four, and the ticks grow with the text.)
- **589 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 588, or "not done yet".

#### Needs a look (590-593)

**Not done yet.** Needs a look in the new look: on the Mac one page, the queue at its left and the album's editor at
its right; on the phone a flat page of cards, the steps over Edit album's foot. What it lists, how it counts and what
each step does are as they were (349-354). Have three or four albums in Needs a look you don't mind fixing - one
needing a release, one you can mark fine - and a test album filed from a download.

- **590 The queue.** **Not done yet.** On the Mac, step through it; Apply moves on. (The sidebar's **Needs a Look**: the
  list at the left - Show and its pop-up, "Every Issue · 4 Albums", **Marked Fine · N** when any are; Album with its
  cover and its issues in amber, Artist, Issues - and "Choose an album at the left to look at it here." at the right.
  Click the first album: its editor opens beside the list with ‹ (dimmed), "1 of 4" and **Skip ›** under its chip,
  and the row stays selected. Skip: "2 of 4" and the second row selected; ‹ goes back. Click the fourth row: "4 of 4".
  Type in a Release field and click another row: **Discard changes?** - Keep editing keeps the field and the row you
  were on; Discard steps. On the album needing a release, pick one and **Apply**: once it's written and the folder read
  again, the purple button says **Next Album** and the foot's line says "After Apply, Next album takes its place.";
  click it - the next album, Apply back. On the last album, Apply stays Apply. Pick another kind in Show with
  something typed: it asks first, and Discard ends the run - the editor gone, the list read again. The status bar
  says "4 need a look" - the sidebar's number - and "N marked fine". Press ⌘R with an album open, as it opens and
  while it reads: nothing is read over it, and Apply and the steps come back as they would have. Make the window as
  narrow as it goes, then open the side panel: the foot's line, It's fine and the buttons are all whole - the line over
  the buttons, or each on a line of its own - on every tab.)
- **591 It's fine.** **Not done yet.** The album leaves the queue; Marked fine counts it. (On the Mac, with an album
  open, the foot's **It's Fine as It Is** - on any tab - marks that album's issues fine, and no other album's: its row
  says **Marked fine**, the rows round it keep theirs. At once **Marked fine · N** is one more, the pop-up's numbers
  and the status bar say the same, and the sidebar's number is one less. Step on, or end the run: once the library has
  been read again the album is gone from the list. Click Marked fine · N: it lights, and the list is the albums marked
  fine; click it again, every issue. Signed in as someone who can look after the library but not edit albums, there is
  no It's fine, as on the phone. On the phone the same: Release's **It's Fine as It Is**, then back on the page.)
- **592 Needs a look on the phone.** **Not done yet.** The strip filters the cards; stepping and Apply work in the
  sheet. (Settings > Manage > **Needs a Look**: the large title, **Marked fine · N** at the top right when any are,
  then **All 4 | No cover art 1 | …** - All's number the one at Settings' row - and the cards: cover, album, artist,
  folder in the typewriter face, a ›, and the issues under them as amber dots and words, running onto a second line
  when long; no grey boxes. Tap a kind in the strip: only those cards. Tap a card: Edit album, with ‹, "1 of N" and
  **Skip ›** in purple over Revert and Apply - on Artwork and Lyrics, alone at the foot. Skip and ‹ step; with
  something typed, **Discard changes?** first. Apply a release: **Apply** becomes **Next Album**, which steps. Delete
  a test album from its Delete tab: the sheet stays, saying so, the steps still in reach. At the largest text sizes
  each issue is a line of its own and nothing is cut off; with VoiceOver a card is read once, the strip as tabs.)
- **593 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 592, or "not done yet".

#### Library care and the Event log (594-597)

**Not done yet.** Library care, In nobody's library and the Event log in the new look - the Mac's toolbar and boxes,
the phone's flat pages. Nothing works any differently: a run still fetches one album at a time, and Stop still lets
the album under way finish. Have a few albums without a cover (or CD art, or lyrics), and a warning or an error in the
log.

- **594 Library care.** **Not done yet.** On the Mac, run Get covers, then Stop after this album. (The sidebar's
  **Library Care**: the toolbar has **Rescan the Library**, then **Get covers · N**, **Get CD art · N** and **Get
  lyrics · N** - dimmed with nothing to get - and the page has boxes: Rescan, with when the library was last read;
  Covers, CD art and lyrics, with Narrow to and a row for each; and, with logins on, In nobody's library and Flagged
  downloads - at the right in the window as it opens, under the rest in a narrower one. Click Get covers: it lights
  up - "Getting Covers · 1 of 14" - the row's meter moves album by album with the album being fetched under it, and
  **Stop After This Album** shows at the toolbar's right. Click it: it says "Stopping After 4 of 14", the album under
  way finishes, the run stops there and its result shows under the row. Get covers again carries on with the albums
  still without. The status bar says how many album folders there are and what each Get would take, and the run at its
  right. Hold the pointer over anything cut short - the album being fetched, an album or its artist in In nobody's
  library, a flag's name or who asked - and its whole words show, an album's folder too; an album without tags reads
  "Unknown album", its artist only in the Artist column.)
- **595 The log.** **Not done yet.** Live, the filters, Copy and Clear work. (On the Mac, the sidebar's **Event Log**:
  the chip says **Live** once deadwax is sending, and new lines come in at the top. **Everything | Warnings | Errors**
  narrows the lines - Warnings shows the errors too - and **Find in the log** narrows them to the lines holding every
  word you type. Click a line, ⇧- or ⌘-click more, and **Copy** (or ⌘C) puts those on the clipboard - with none
  selected, every line shown: paste into a note to see. **Clear This View** empties it; nothing is cleared on deadwax,
  the cleared lines don't come back under any level, and new ones still come. Select an INFO line and pick
  **Errors**: it's let go of, so Copy and ⌘C take the errors shown, and it isn't selected when you go back to
  Everything. The stripes stay with their lines as new ones come in at the top, and a From cut short shows the whole
  part under the pointer. The status bar counts the lines kept, the warnings and the errors.)
- **596 Both on the phone.** **Not done yet.** 594-595 on the phone. (Settings > Manage > **Library Care** is flat:
  **Rescan the Library** with the scan's short facts beside it, "7 albums · 3 min ago" - VoiceOver reads the whole
  line; Narrow to in its box; a row each for Covers, CD art and
  Lyrics with what it would take and **Get · N** - tap one and its row has a meter, "4 of 14 · Post · Björk" and
  **Stop**, which turns to **Stopping…** and lets that album finish. The Collection's two rows, In Nobody's Library and
  Flagged Downloads, both open In Nobody's Library. The **Event Log** has the chip, **Copy** and **Clear** in its bar
  and **Everything | Warnings 2 | Errors 1** under it - the counts the lines each shows; a line's long press still has
  Copy. At the two largest Text Size steps and the accessibility sizes, the chip is under the bar instead, over the
  levels, with Back, Copy and Clear all in reach; Try Again, on either page, goes under its words. Show all in In
  nobody's library scrolls smoothly with a few hundred albums.)
- **597 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 596, or "not done yet".

#### People and Server settings (598-602)

**Not done yet.** People and Server settings in the new look: on the Mac one page each, on the phone flat. What they
do hasn't changed - People still opens with your own Navidrome password, Save permissions still sends the boxes as
they show, and a setting is still changed in drafts that one **Save Changes** sends. Have a second Navidrome account
that isn't an admin, and a setting you can safely change and put back (the lyrics lead, say).

- **598 People.** **Not done yet.** On the Mac: unlock, change a permission and save; the person's next sign-in has it.
  (Manage > People shows **Unlock People** until you type your Navidrome password. Unlocked, the list is at the left -
  each person's round initial, their name and user name, **Role** (Admin or Person) and **Last Signed In** (now,
  2 hours ago, never) - and the person you click is at the right: their initial, name, user name, sign-ins and library,
  their chips, and **Make Admin** or **No Longer Admin**, which asks first. In a small window or beside a side panel
  the list leaves out Last signed in, then Role, so a name always has room, and the chips and Make admin go under the
  name; hover over a name for all of it - display name, user name, role and sign-ins. Under that **Permissions** - a
  box per permission, hover for what it lets them do, every box ticked and dim for an admin - and **Account**: their
  user name, **Reset Password…** and **Remove…** (red), each opening its sheet, whose boxes are the Mac's own small
  fields. Side by side in the window's first size; one over the other in a small window or beside a side panel. Tick or
  untick a box: **Revert** puts the boxes back as saved, **Save Permissions** sends them. If People locks again while
  you're on someone, unlocking brings you back to them. Sign in as that person on the phone and check the page the
  permission opens. **Add a Person…** and **Lock** are in the toolbar; the status bar counts the people and admins and
  says Navidrome's version.)
- **599 Server settings.** **Not done yet.** On the Mac: override a setting and see its chip, then Revert it. (Manage >
  Server settings has the three tabs - Library, Downloads, Connections - a tab with something to look at saying so after
  its name. Each setting is a box with its name in the typewriter face set into its top edge; under it the value, its
  chips (**Set here** in purple for one you've overridden, **From the container environment** for the rest, **Unsaved**,
  **Needs Attention**) and, for one set here, **Revert to …** (under the chips when it doesn't fit beside them, and cut
  short if it's longer than the box - hover for all of it). Two columns of boxes in the window's first size, one in a
  small window or beside a side panel. Change a value: **Unsaved** shows and the bar at the foot offers **Discard** and
  **Save Changes** (⌘S too). Save, and the chip is **Set here**; Revert, then Save, and it's back to the environment's.
  The status bar counts the settings and those set here, and says deadwax's version.)
- **600 People on the phone.** **Not done yet.** (People is flat now - no grey rows: Unlock People's password in a box
  and the purple **Unlock**; then Everyone in Navidrome as rows like the Library's Artists - a round initial, the name,
  the user name and chips under it, a ›. A person's page has their initial, name and sign-ins at the top with **Make
  Admin**, **Permissions** as purple switches with no lines under them (VoiceOver reads each line as the switch's hint),
  **Account**'s rows (**Remove…** in red; with nothing to change, only why, there's no Account heading), and **Revert**
  and **Save Permissions** fixed at the foot. Make someone an admin from far down their page: the foot goes and the
  page stays where it was. Add a person, Reset password and Remove are sheets on black, each field a box, the button
  across the sheet - **Make Account** and **Reset Password** purple, **Remove** red.)
- **601 Server settings on the phone.** **Not done yet.** (The three tabs are a strip of words over the chosen tab's
  groups, each a row with a ›. A group's page has each setting on a thin line: its name in the typewriter face, its
  value in a dark box (its edge purple while it's set here) or, for one with choices, its choice in purple with a
  small ▾ - a tap anywhere along that line opens them - its chips as a dot and words, **Revert to …** in purple
  words, and its note. The save bar at the foot is black under a thin line, **Save Changes** the purple one. At the
  largest text sizes a button too long for the screen - **Revert to …**, **Re-Time Saved Lyrics** and its running
  words, **Clear MusicBrainz's Saved Answers**, the save bar's - goes across it and wraps instead of running off the
  edge. **Set Up Navidrome** on the Library, when Navidrome isn't set up, is on black too.)
- **602 Both phones.** **Not done yet.** Green Anole: the rest as before. Ethan's: 600-601, or "not done yet".

#### Row Size (608-609)

**Not done yet.** On the Mac, **View > Row Size** makes every list's rows Small, Medium or Large, and ⌘+ and ⌘− step
between them. Nothing on the phone changes. Have a few albums, a playlist and a request or two to look at.

- **608 View > Row Size and the keys.** **Not done yet.** Each size works, the tick follows it, the ends dim, and it's
  kept after a quit. (The submenu, under View's **Refresh**: **Small**, **Medium** and **Large**, the one in use
  ticked, then **Make Bigger** ⌘+ and **Make Smaller** ⌘−. A new install starts at Small, the rows as they were. ⌘+
  grows the rows one size - typed as ⌘⇧=, or as ⌘= in the main window - and ⌘− shrinks them one; at Large Make Bigger
  is dimmed and ⌘+ and ⌘= do nothing, at Small Make Smaller is dimmed and ⌘− does nothing. After each key the tick
  has moved to the new size. Choose Large, quit with ⌘Q, open deadwax again: still Large, still ticked. Tab through
  the main window with keyboard navigation on: nothing invisible takes a stop. Say what ⌘+, ⌘− and ⌘= do with a sheet
  open, and before you sign in. With VoiceOver the submenu and its items read as any Mac menu's.)
- **609 Every list follows it.** **Not done yet.** Albums, Artists, an album, Playlists, a playlist and Requests all
  change together, and Large still fits at the smallest window with the side panel open. (Albums and Artists in
  List, an album's songs, Playlists, a playlist's songs and Requests: at each size the rows and their covers grow and
  shrink, the words stay their size in the middle of the row, and the column headings and a disc's heading row don't
  change. An album's songs box is as tall as its songs at each size, scrolling inside only when the window is too
  short. Requests' meters stay readable, nothing in a cell touches its edge. At Large, with the window at its
  smallest (880) and the side panel open over the page, Playlists shows every column with the names readable, and
  Requests scrolls sideways as it does at Small; in a window as it first opens (1280) Requests fits without
  scrolling. An album with many songs in a window made short (about 600 tall) at Large: Properties is still on the
  page, the songs scrolling inside their box. Select a row far down a long list, then change the size: the row is
  still in view. Rows still select, open and right-click as before, and VoiceOver reads each as before.)

#### The faces of 25 Nov (610-611)

**Replaced before they were checked:** the app's faces changed again on 1 Dec, to M PLUS 1 and M PLUS 1 Code - check
those with 700-707 instead.

#### The phone, flat (612-614)

**Not done yet.** The phone is redrawn flat, as Now Playing is drawn (James: "get rid of all the grey boxes"): words
and glyphs on the page, thin lines between things. Only the purple button (and the red ones), a sunken
track, a picture and anywhere you type keep a face. Nothing works any differently, and the Mac doesn't change. Have a
download or two on Requests and something queued.

(The EQ's own pages - Correction's search and a filter's editor among them - are flat since 625-630; Settings' Debug
page, an artist's Artist images, Move albums and Which artist is this? sheets, and the pages Edit album's Release
opens since 645-648.)

- **612 The flat look.** **Not done yet.** Go through the Library (Albums, Artists, Songs, Playlists and Downloaded),
  Requests, an album, a playlist, an artist's page, Now Playing's sheet, Search Soulseek…'s sheet, Search, an album
  you don't have, Choose a source, Settings and its pages (Debug aside), Settings > Downloads, Library care, In
  nobody's library, the Event log, the sign-in, Edit album's tabs (Release, Tags, Artwork, Lyrics, Delete), a track's
  page and Edit tags, People and Server settings (598-602), and Needs a look (590-593) - not the screens above that
  aren't flat yet: is
  anything still a grey box laid on top? Is every button still plainly a button, and
  does a tap show? (Any button that isn't purple is its words or its glyph in purple, as tall as before, faded while
  your finger is on it - an album's Shuffle, **Same Source Again**, a card's ✕, the EQ's output, Downloaded's **Not
  Now**, an empty library's **See All Music**. A group - Info's This song, the EQ's Correction - is a grey heading
  over its rows, with no panel; a download's card, and Downloaded's question about downloading your library, are words
  on the page with a thin line under them. The Library's magnifying glass and ••• are bare white glyphs; its switch,
  and the sheet's Queue, Info and EQ, are words over a thin line, the chosen one white over a short purple line as
  wide as it. **In your library** is green words after a green dot; the **New** mark on a cover keeps its small
  purple box, as the count on Requests' tab keeps its own. The mini player and the tab bar are black under a thin
  line, the same black as the page under them - an album's and a playlist's page too, with no seam where they meet -
  and the mini player's cover has no line at its right; drag along its line and the time over your finger is in a
  small dark box. A Done row's ▶ is a bare purple glyph. An artist's page opens on their round picture beside their
  name, and its albums and top songs sit on thin lines.) A tap a little beside a small button still takes: between two of the sheet's Queue, Info and EQ, the nearer
  one opens; just beside the Queue's Edit or its •••, that button. With four pages (logins off), the Library's switch
  sits under the glyphs at the standard text size on a narrow phone: say whether that's all right. On the Queue,
  Shuffle and Repeat are purple words, bold while on: can you tell on from off? With the •••'s menu open, the •••
  stays white (the drawing has it purple): say if you miss it. VoiceOver reads every button, switch and strip as
  before; at the accessibility sizes, touch and hold a page's word in the Library's switch: it shows large.
- **613 Every place you type is still a box.** **Not done yet.** None of them has gone flat: the Library's Find (a dark
  sunken box, its edge purple while it has the cursor), Search's field, Requests' **Search Soulseek…** sheet's Artist
  and Album, a playlist's Edit name and description, Edit album's fields, Server settings' values, the sign-in's
  three, Change address's, People's and Change password's (the sign-in's, Change address's and Change password's are
  boxes of their own since 574-579; People's and Server settings' since 598-602). (The manual search's two and a playlist's Edit two are now dark sunken boxes like
  Find's, square, the edge purple while you type in one, and a tap on the box or just above or below it puts the
  cursor there; a playlist's description grows a line at a time as before. Apart from those and Find, each is drawn as
  it was before this build.) Requests' **Search Soulseek…** row itself is purple words on a thin line, with no box -
  James's rule is about where you type - and its sheet is black with no grey rows: the two boxes, the note under them
  in grey words, and the purple **Search**. Return in Artist still goes to Album, and Return in Album searches.
- **614 Both phones.** **Not done yet.** On Green Anole, 612-613, and the menus, toggles, covers, the scrubber, the
  meters, Now Playing and the turntable as before. On Ethan's phone, 612-613, or "not done yet". On the Mac nothing
  has changed: the buttons glossy and raised, the chips tinted, the segmented controls in their wells - say if
  anything looks different.

### Find in the Library, fixed, and the greys lifted (615-616)

The Library's magnifying glass froze the app on 26 Nov's builds: Find's field and keyboard set off the code that keeps
the Library's top clear of the Dynamic Island, and the app stopped answering. Now the top stays exactly where it is
while Find is open. And the grey words were faint on the black at the app's small sizes, so every grey is brighter now;
the purple is as it was.

**615 is replaced by [652](#the-librarys-top-out-of-ioss-bar-again-652) (27 Nov)**: on that build the magnifying glass still
only changed colour on James's phone, and the code that kept the top clear is gone now, with Debug's Library top line
615 reads. 615 stays below as it was; do 652's Find instead. 616 stands.

- **615 Find.** **Not done yet.** On the phone, from a fresh start: tap the magnifying glass - the field comes up under
  the top with the keyboard, and the app keeps answering. Type a few letters (the page narrows), switch pages, then
  **Cancel**. Then the magnifying glass, the page switch and the ••• each work again, and the top hasn't moved at any
  point. With Find open, Settings > Debug's Library top line ends its reasons with "kept, Find open"; after Cancel it says
  "nothing presented" again. On Ethan's phone too, or "not done yet".
- **616 The greys.** **Not done yet.** Every grey word is brighter - a page's quiet line, a row's second line, the
  headings' small words, the tab bar's other tabs, a field's prompt - and still a step down from white, the brightest
  greys above the dimmer ones as before. Say where a grey still reads faint, and whether any now looks too close to
  white. The purple and white words, the hairlines and the buttons are as they were. On the Mac, the same greys lift
  (the sidebar's small headings and search prompt, a list's column headings, the status bar).

### The panel review's fixes (617-648)

You asked for every panel's design to be reviewed (26 Nov). On the Mac, the tabs in the side panel beside the play
bar still had the old look inside. Info was a rounded grey list. The Queue and Lyrics sat under a bar with a title
and Done, with the old buttons and type: "everything is still rounded". Now every tab is drawn like the rest of the
Mac app: square, on the panel's own dark ground, words in M PLUS 1, numbers in M PLUS 1 Code, and the app's own
buttons. On the phone, an album's Album info is now flat like every other page.

Elsewhere, some screens the redesign hadn't reached were still iOS's: sheets drawn as grey grouped lists, the old
rounded grey buttons, the system's frosted strips behind the notice and the offline strip, a grey box round the
full-screen cover's ✕, and the pages no drawing showed - Settings' Debug, an artist's picture and move sheets, and
the pages Edit album's Release opens. Each is now built from the redesign's own pieces: flat on the black on the
phone, the Mac's boxes, groups and buttons on the Mac. Nothing works any differently.

#### The Mac's dock tabs (617-624)

Have something playing with a few songs queued, and a song with synced lyrics. Open the panel from the buttons beside
the play bar, or from View > Queue, Info, Lyrics and EQ.

- **617 No bar, no Done.** **Not done yet.** On the Mac, open each of Queue, Info and Lyrics. No tab has a bar with
  a title or a **Done** across its top: its page starts right under the panel's tabs. **Escape** still puts the
  panel away from any tab, the EQ's too, and so do the View keys and a click on the open tab, as before.
  - While you're typing in a field (the Library's Find, say), Escape belongs to the field, as before.
  - In the Queue's **Edit**, the first Escape ends Edit and the next one puts the panel away. (Since 3 Dec the Mac's
    Queue has no Edit: check its Escape with 829 instead.)
  - The EQ keeps its old bar for now, with its **•••** (Rename…) and **Done**, on every page: its own redraw comes
    next. Check that **•••** > **Rename…** still renames the output.
- **618 Info, a song.** **Not done yet.** (Since 2 Dec the facts line, the Properties group and Album info's place are
  replaced: check those with 735 instead.) With nothing selected in the Library, Info shows the song that's playing.
  - At the top: its cover, square; the title, large and bold; the artist in purple; the album and year under them;
    and a line of the file's facts in M PLUS 1 Code (format, size, rate).
  - Under that, **About** and **Debug** are the app's own switch, not the system's.
  - About has **Go to Album** (purple), **Go to Artist** and **Album Info**.
  - Below those, a **Properties** group: labels on the left, values beside them, numbers in M PLUS 1 Code, with Plays
    from and the EQ among the rows. **The Album** group follows.
  - Nothing is rounded or in a grey box, and Debug's groups read the same way.
  - **Album Info** opens the album's info in the panel, with **‹ Info** in purple at its top. Click it to go back.
- **619 Info, an album.** **Not done yet.** Select an album in the Library with Info open.
  - At the top: the album's cover, title, artist (purple) and year.
  - Then **Play** (purple), **Shuffle**, **Add to Queue** and, if you can edit albums, **Edit**. Each one plays or
    queues at once, and Edit opens Edit album.
  - Under them: the tracks in a thin-lined box (number, title, length), then the album's groups on thin lines. A
    purple link opens beside the app, and a copy button copies.
  - Right-click an album > **Album Info…**: its sheet shows the same groups, keeps its **Done**, and has no buttons or
    tracks.
- **620 Info, an artist.** **Not done yet.** Select an artist.
  - You see their round picture, their name large and bold, a line counting their albums, and **Go to Artist**.
  - Under those is the same About as on the artist's own page: the description and its source.
  - There's no Play or Shuffle here yet, because the panel doesn't have the artist's songs to hand.
- **621 The Queue.** **Not done yet.** (Since 3 Dec the Mac's Queue has no **Edit**, and its rows work as the Mac's
  lists do: check the top row and the rows' clicks with 823 to 831 instead, the rest here.)
  - **The top row:** **Shuffle**, **Repeat** and **Autoplay** (when Last.fm is on) are small buttons, lit purple
    while on. Then **History** and **Clear**, and **Edit** at the right. When the three toggles leave no room,
    History and Clear fold into a **•••** menu.
  - **Below it:** the small grey headings (Playing, Playing Next, the list's own name, Autoplay). The song that's
    playing is in a 44-tall row with a purple edge and its small cover. The rows under it are 40 tall at View > Row
    Size's Small and Medium and 52 at Large, each with its cover (since 2 Dec).
  - **Edit** turns into **Done**, and each row gets a minus to remove it, as before.
  - Everything the Queue did before is still there.
  - While older songs load, the small box at the top of the list no longer has frosted glass.
- **622 Lyrics.** **Not done yet.**
  - At the top: the song's title and artist, with a small green **synced** chip when the lines are timed.
  - Each line has its time at the left in M PLUS 1 Code.
  - The line being sung is white on a purple ground, and the page follows it as the song plays. There's no Follow
    button.
  - Click a line to play from there, as before.
  - A song with plain lyrics shows its lines with no times and no chip.
  - If the lyrics fail to load, **Try Again** is the app's own button.
- **623 Album info on the phone.** **Not done yet.** On the phone, open an album's ••• > **Album Info**, or Info >
  Album info. The cover, title and artist are at the top. Each group is a grey heading over rows on thin lines, with
  no grey cells. A link row opens and a copy button copies, as before.
- **624 Both phones.** **Not done yet.** On Green Anole, check 623. The Queue, Info and Lyrics should look exactly as
  before, except that while older songs load, the spinner at the top of the Queue sits on the page's own ground, with
  no frosted glass or box. On Ethan's phone, check 623, or say "not done yet".

#### The EQ on both devices (625-630)

The EQ was the last tab of the Mac's side panel still drawn the old way, and its pages the last on the phone still in
iOS's grey grouped lists. On the Mac its tab is drawn like the rest of the panel now - the output and its switch along
the top, the curve in a sunken box, then its groups in boxes - and every page it opens has **‹ EQ** at its top. On the
phone the EQ page is exactly as before, and the pages it opens are flat. Nothing the EQ does is any different: the
same presets, corrections, filters and files, kept the same way. This replaces 617's last point: the EQ has no bar
of its own on the Mac any more.

Have something playing on headphones, with a correction from AutoEq and a preset of your own.

- **625 The Mac's EQ, its top.** **Not done yet.** On the Mac, **View > EQ**. There's no bar, title or **Done**: the
  first row is **Output** and the output's name, then **EQ on** (a checkbox) and the **•••**. Click the name: the
  other outputs the Mac has met are listed, each with its setting, and picking one opens its own page, with **‹ EQ**
  at its top to come back (no pop-up on that page: it's another output's). **•••** > **Rename…** renames the output
  (629), and in Advanced **Back to AutoEq's** is there too for a changed correction. Escape puts the panel away, as
  from the other tabs.
- **626 The Mac's EQ, its page.** **Not done yet.** Under the top row: the curve in a sunken box, its line under it
  in M PLUS 1 Code ("Preamp -6.1 dB, …"). Then the groups, each a thin-lined box with its name set into its top edge:
  - **Correction**: the correction's name (bold) and where it's from, and **Find Your Headphones…** (for headphones;
    **Choose a Correction…** for anything else), which opens the picker. AutoEq's suggestion, when there is one,
    sits under it with **Not Now** beside it.
  - **Tone**: **Preset** and the tone's button, which opens the presets - as wide as the tone's name, its words at
    its left; **Save as Preset…** while the tone is Custom; then the ten sliders, shorter than the phone's: each a
    sunken track with a small grey cap, the scale and the held value in M PLUS 1 Code. A preset of yours with a long
    name is cut short, its whole name in the tooltip.
  - Tick **Advanced** (under the groups): it becomes the name set into the top edge of the filters' box - "Advanced"
    once on the page - and unticking it there puts it back. The curve grows its handles, and the filters follow, one
    row each in the box - its checkbox, its type, its numbers in M PLUS 1 Code, **Left** or **Right** before the width.
    A filter above what the output plays is amber, with "Above what this output plays, so it's left out." under its
    row. Click one for its editor; right-click it for **Delete**. Under them **Add Filter**, **Import…**, **Paste** and
    **Export…**. Then **Preamp**: **Automatic**,
    a checkbox, with its value in M PLUS 1 Code; untick it for the stepper. Right-click the Correction row for
    **Back to AutoEq's**.
  - On an output's own page (from the pop-up), **Forget This Output** is red at the foot, and asks first.
  Nothing on the page needs scrolling sideways, and everything works as before.
- **627 The Mac's EQ pages.** **Not done yet.** Open each from the EQ page: the presets (**Preset**), the picker
  (**Find Your Headphones…**), a correction's page (a result of the picker's), and a filter's editor (in Advanced).
  Each has **‹** and the page it came from at its top in purple - **‹ EQ**, and on a correction's page opened from
  the picker **‹ Correction** - and its name under it, large and bold, and its parts in the same boxes. The page's
  edge lines up under the EQ page's **Output**.
  - **The presets**: opening them changes nothing - the tick stays on the tone you had until you click another.
    Right-click a preset of yours for **Rename** and **Delete**.
  - **The picker**: its search field is the Mac's sunken field at the top, with a ✕ at its end once you've typed
    that empties it; type a name and the results come as before. **None** and the correction you have are at the
    top.
  - **A correction's page**: its curve in a sunken box, **Use for …** purple and as wide as the page, Other
    measurements, and **AutoEq on GitHub**.
  - **A filter's editor**: its curve in a sunken box; **Type**, a pop-up; Frequency, Gain and Q in sunken fields -
    type a number out of range and it goes red, with what's allowed under it; **Ear** (for one ear's filters) the
    app's own segments; **On**, a checkbox; **Delete Filter**, red.
- **628 The phone's EQ pages.** **Not done yet.** On the phone, the EQ page itself looks exactly as before. Open
  each page from it - the presets, the picker, a correction's page, a filter's editor, and an import's preview (Paste
  in Advanced) - and each is black, with grey headings over rows on thin lines and no grey boxes.
  - **The presets**: a tap chooses, as before, and opening them chooses nothing. Swipe a preset of yours left for
    **Rename** and **Delete**, as before - or touch and hold it for the same two.
  - **The picker**: the search field is a dark sunken box at the top, its edge purple while you type, and a ✕ at its
    end once you've typed empties it.
  - **A correction's page**: **Use for …** is the purple button across the page.
  - **A filter's editor**: each number in a dark sunken box, red when it's out of range; **Type** a menu, **Ear**
    the app's segments, **On** the purple switch, **Delete Filter** red.
  - **An import's preview**: **For** is a menu of the outputs; Import and Cancel as before.
- **629 Naming.** **Not done yet.** **•••** > **Rename…**, and Tone's **Save as Preset…**: a sheet, the name in a
  dark sunken box (on the Mac the Mac's field), with **Cancel** and **Save** at its top. Save a preset under a name
  already used ("Bass Boost"): the sheet stays, with why under the box - and VoiceOver says why. A good name saves and
  closes it. On the Mac the sheet is small (not the window's height); Escape cancels it and leaves the panel open;
  Return saves it once.
- **630 Both phones.** **Not done yet.** On Green Anole, 628 and 629. On Ethan's phone, 628 and 629, or "not done
  yet".

#### Sheets, faces and banners (631-638)

- **631 Add to a playlist and New playlist.** **Not done yet.** From an album's or a song's •••, **Add to a
  Playlist…**: the sheet is black, with no grey rows - **New Playlist…** and your playlists down it, each a cover, its
  name and its count over a thin line, as the Library's rows are. Only playlists you can change are there, as before.
  Tap **New Playlist…**: the name goes in a dark sunken box, its edge purple while you type, with **Create** purple
  beside **Cancel** in purple words; a tap on the box puts the cursor in it. Add to a playlist that already has some of
  the songs: the question's two answers are the purple button and purple words. Library > Playlists' **New Playlist**
  opens the same black sheet. On the Mac, the playlists sit in one bordered box, a row each, and the name in the Mac's
  own sunken field, Create and Cancel the Mac's glossy buttons; Escape still cancels until you've typed a name.
- **632 Downloaded playlists and Edit order.** **Not done yet.** Library > Downloaded > Playlists: the playlists down
  the black page on thin lines, no grey list. The Library's ••• > **Edit Order**: the pages on black over thin lines,
  their handles to drag as before, the note under them in grey words.
- **633 Choose the folder.** **Not done yet.** Settings > Manage > Edit an Album: the folders down the black page,
  each its cover, album, artist and path (in the typewriter face) over a thin line, the count above them in grey
  words; the search field at the top is iOS's own, as before. Opened while deadwax can't be reached, it says so in
  the app's own words and greys, not iOS's.
- **634 The Navidrome gate and Can't reach deadwax.** **Not done yet.** If the Library shows **Can't reach Navidrome**
  (or **Connect Navidrome**), its heading and lines are the app's words and greys and **Try Again** (or **Set Up
  Navidrome**) is the purple button. With deadwax out of reach as the app starts (WireGuard off): **Try Again** is
  the large purple button, **Change Address** large purple words under it, the address in the typewriter face, on
  black.
- **635 The old buttons.** **Not done yet.** Each is now the purple button or purple words, never the old grey
  rounded one: Downloaded's question about downloading your library (**Turn On** purple, **Not Now** words), an empty
  library's **See All Music**, Library > Songs' **Shuffle** (its line under it in grey words when it can't), and an
  album's **Add to My Library** (purple) and **Remove from My Library** (words). At the accessibility sizes, two
  buttons side by side go one over the other, each across the page.
- **636 The notice and the strips.** **Not done yet.** Play Next on a song: the notice over the mini player is black
  inside a thin line - no frosted glass - and the list under it doesn't show through. It sits a little above the mini
  player at every text size, and a tap where it lies still reaches what's under it. With WireGuard off, the offline
  strip at the top of each page is solid black with its amber words over a thin amber line (on the Mac, the window's
  ground with an amber tint); tap it, then **Try Again** (purple words). Open Edit album and go out of reach: its
  amber line at the top is drawn the same way. Neither covers anything on the page.
- **637 The cover's ✕.** **Not done yet.** Tap Now Playing's cover for it full screen: the ✕ is a bare white glyph,
  no grey box, and a tap near it still closes. On the Mac it is a round glossy key.
- **638 Both phones.** **Not done yet.** On Green Anole, 631-637. On Ethan's phone, 631-637, or "not done yet".

#### Get, and old type left in redrawn pages (639-644)

**Not done yet.** Get's box for an album already in the store is drawn like the rest of Get now, and on the Mac
Choose a source has no bar of its own in the side panel. The last of the old type and colours is gone from pages
already redrawn: an artist found on MusicBrainz, Downloaded, an album's download line, a playlist's Edit, a pressing's
rows, the lines that say what went wrong, and the Mac's Server settings. Nothing works any differently, and every word
is the same.

- **639 Sources on the Mac.** **Not done yet.** Get an album you don't have: the **Sources** tab has no bar across its
  top - the album and pressing at the left, and once folders are found **Search Again** at the right, a small button
  lit while its words are open above the chips (click it again to close them). There's no Close: Escape puts the
  panel away and ends the Get, as Close did - open the album's page again and Get the album searches afresh. Get it
  again and click the open **Sources** tab: the panel goes away and the Get ends the same way. Click in the search
  words and press Escape: the panel stays. Change the words without searching, then press Escape or click the open
  **Sources** tab: nothing happens, and the words are still there. Switch to the Queue and back: the Get is as you left
  it.
- **640 The box for an album you have.** **Not done yet.** Get a pressing that's already in the store (or already
  downloading): on the Mac its box is the cards' box - the dark card, a thin edge and square corners (since 1 Dec) - with its
  title in white (green when it's yours), the lines under it in grey, and **Add to My Library** or **Join This
  Download** the Mac's own button. On the phone the same words and button sit flat on the black, with no box. Both
  still do what they did.
- **641 Sources' words.** **Not done yet.** On both devices: "Looking for “…”…" while it searches, "Nothing found for
  “…”.", "41 sources found - none match your filters." and Soulseek's refusal are in the app's own type, white with the
  smaller lines under them in grey; "Searched for “…”" under the cards too. Tap **Search Again**: the words are in a
  dark sunken box, square on both (the Mac's since 1 Dec), its edge purple while you type; a
  tap anywhere on the box puts the cursor in it. **Search Again** under the cards is the app's own button.
- **642 Manual search and the Mac's pop-ups.** **Not done yet.** Search > Search Soulseek by hand: **Search** is the
  large purple button across the page, dimmed until both fields are filled. On the Mac, Settings > Manage > Server
  settings: a setting with choices is the Mac's own pop-up, its value at the left with a small triangle; choose
  another and the setting is drafted exactly as before. On the Mac, Settings > **Downloading and Downloaded…**:
  **Storage limit** and **Download over** are the same pop-ups, and choosing does what it did.
- **643 The old type left.** **Not done yet.** In the app's own type and greys, with no iOS grey or red: an artist
  found on MusicBrainz (its albums' rows over thin lines, **Studio Only** a small button lit while on, no shadow
  under the picture); Downloaded (the rows' names, a failed download's detail in small grey words); an album's
  download line under its badge (amber when it didn't); a playlist's **Edit** (the notes and songs heading small and
  grey, "Needs a name" red, the songs' (-) a red circle); a pressing's rows in Choose a pressing; what went wrong
  (the line, and "For Whoever Runs deadwax" with its detail in small grey words); and the black behind Sign in
  after a sign-out. On the Mac, the shadow down the side panel where it lies over the page, and the line beside it,
  look as before. Add to a playlist's rows follow View > Row Size.
- **644 Both phones.** **Not done yet.** On Green Anole, 640-643. On Ethan's phone, 640-643, or "not done yet". On
  the Mac, 639-643.

#### The known holdouts (645-648)

**Not done yet.** The last pages that kept iOS's grey grouped lists are flat now: Settings' Debug, an artist's
**Artist Images**, **Move albums to …** and **Which artist is this?**, and the pages Edit album's Release opens.
Nothing on them works any differently. The EQ's Correction search and a filter's editor followed in 625-630.

- **645 Debug.** **Not done yet.** Settings > Debug is black, with grey headings over rows on thin lines and no
  grey boxes. Every line it had is still there, in the same order: deadwax's **Check** and its report, Test sounds
  (with the record's engine beside the song), Hi-res, Playing and its three buttons, Turntable, EQ and **Muffle what
  plays**, the Engine log with **Copy** and **Share**, Downloads, Your library, Library, and how long this install
  runs. Every measurement (times, counts, sizes, the clock of what plays, the log's lines) is in the typewriter face,
  on its label's line; the words stay in the app's face. Check, the test songs, **Record 20 s**, Copy, Share and both
  switches work as before, and Muffle still goes off when you leave the page. At the larger text sizes two buttons that
  don't fit side by side (the recording's two, or Download all and Remove the downloads) sit one over the other, each
  across the page. On the Mac (Settings > Debug), each
  section is a box with its name set into its top edge, each label right-aligned at the left: say if anything reads
  cramped.
- **646 An artist's sheets.** **Not done yet.** From an artist's •••: **Artist Images**, **Move albums to …** and
  **Which artist is this?** are each black with no grey rows. Each search field is a dark sunken box, its edge purple
  while you type. In Artist images, **Use Another Picture** opens the grid, the chosen picture has a square purple
  outline, **Replace pictures that are already there** is a switch (on the Mac a checkbox), and **Save** is the purple button. In Move albums,
  where every album goes is still shown first, **Move N albums** is the purple button under it, and nothing moves until
  you tap it. On the Mac the same, in boxes.
- **647 Release's pages.** **Not done yet.** Edit album > Release, then each page it opens. **Choose a Release** is a
  black list on thin lines, with the search field at the top as before; the chosen pressing has a purple tick, and a
  tap only chooses (the fields fill, and nothing is written until **Apply**). Each pressing's row looks exactly as it
  did. **Changes** shows each file's name in the typewriter face over its changes. **Compare Covers** shows the two
  covers on black: a missing one is a thin square with words in it, and **Replace Your Cover with This One** (**Save
  This Cover** with no cover file there - its words since 650) is purple and as wide as the page. Tap a cover: it opens
  full screen on black with **Close** in purple words (on the Mac, since every cover opens full size there, the
  zoomable viewer with ✕ instead - 857).
- **648 Both phones.** **Not done yet.** On Green Anole, 645-647. On Ethan's phone, 645-647, or "not done yet". On
  the Mac, 645, 646 and the full-screen cover.

#### The cover's words (649)

You asked (27 Nov) for Edit album to say plainly when it would replace a cover the album already has: Ethan replaced
a cover that came with a download, one he liked, without realising. Only the words changed - nothing works
differently, and an album with no cover reads as it did. The web app's editor says the same.

- **649 Your cover, in plain words.** **Not done yet.** Open Edit album > Release on an album with a cover file in its
  folder. The switch (on the Mac a checkbox) reads **Replace your cover with this pressing's**, off, and under it "This
  album already has a cover. With this on, Apply deletes it and saves this pressing's cover in its place — at 1200 ×
  1200. It can't be undone." (the size is Server settings' cover size). Change a field: under "1 of 12 files would
  change" (its own numbers) is a line of its own, "Your cover is kept." Turn the switch on: it says "Your cover will be
  replaced with this pressing's.", the summary no longer says "the cover would be replaced", and on the phone Changes
  says it at the top. Don't Apply - turn the switch off, or Revert. **Compare Covers** (on the Mac, Compare full size…)
  has **Replace Your Cover with This One**, with "Deletes your current cover and saves this one. Nothing else changes.
  It can't be undone." under it. On the Mac the two covers' captions read "Your cover now" and "Would
  replace it". Then an album with no cover: "Save this pressing's cover", "From the Cover Art Archive, saved into the
  album folder", the summary's "the cover would be downloaded" with no line of its own, **Save This Cover** - and on the Mac
  "In the folder" and "This pressing", as before. Then an album whose only cover is inside its music files (tagged
  with its picture, no image file beside the tracks): the switch's line and Compare covers' both read "This album's
  cover is stored inside its music files. This one will be saved beside them … and shown instead. The files keep
  theirs, so nothing is lost." On the Mac, open an album with a cover file and look at the captions before the first
  "Working out the changes…" has finished: "Your cover now" already (and "This pressing", not "Would replace it", until
  a pressing's cover is shown). On both phones and the Mac.
- **650 What a replace really removes.** **Not done yet.** Needs a server that removes the cover it replaces (the
  server's own commits); with one from before, every word reads as in 649. In an album folder whose only image is
  cdart.png, open Edit album > Release: the switch reads **Save this pressing's cover** (no "Replace"), and Compare
  covers' button **Save This Cover**. With the switch off and then on, its line reads "This folder already has an
  image (cdart.png). This pressing's cover will be saved beside it, at 1200 × 1200, and shown instead. The image
  already there stays." (no "deletes it", no "It can't be undone"), and, on, What Apply does "This pressing's cover
  will be shown instead. The image already there (cdart.png) stays." Compare covers' line there reads "This folder
  already has an image (cdart.png). This one will be saved beside it and shown instead. The image already there
  stays." Then an album whose only cover file is folder.jpg, a link to a file elsewhere: the switch's line, What Apply
  does and Compare covers' line each say "Your cover (folder.jpg) is a link to somewhere else, so it stays." (Compare
  covers' adds "Nothing else changes."), none says it deletes, and the labels read **Save this pressing's cover** and
  **Save This Cover** again. Then a folder with two cover files (Cover.jpg and cover.jpeg on a disk that tells case
  apart, say) where the one left would still outrank the new one: the labels say "Replace" there; on, What Apply does
  reads "Your cover will be replaced with this pressing's." and then "cover.jpeg will still be the cover you see. It
  isn't removed." (at full size, "… may still be the cover you see."), and Compare covers' line ends with it too.
  **Replace Your Cover with This One** there says "Replaced your cover (Cover.jpg) with this pressing's. cover.jpeg
  will still be the cover you see. It isn't removed." - cover.jpeg in lower case, as it is on disk. On both phones and
  the Mac.

#### Damaged downloads (651)

Some songs came to deadwax from Soulseek damaged: extra bytes after the end of the music. The app's sound check
caught each one, deleted it and downloaded it again - every time it opened, about 40 times a song in a week. Now a song
whose copy fails the check three times (a sound that doesn't match the file's fingerprint, or one that stops short of
its end) stays as it is, saying so, and the app downloads it again only when the file on deadwax changes, or when you
ask for it: **Try Again**, **Download Again**, or a playlist's **Download**. A song that failed for any other reason (no
connection, the wrong size, a copy the phone couldn't open) is tried again each time the app opens, as before. The app
never trims or repairs a file.

The check itself was wrong about two kinds of good file, and isn't now: a FLAC with an ID3v1 or APEv2 tag after its
music (iOS counts the tag as music, so the check stopped short at the end and called the copy unreadable - Random
Access Memories disc 1), and one with a large cover in the ID3v2 tag in front (over about 64 KB, so it was kept
"checked by size", never checked - disc 2). A file of the first kind also played two seconds short: the app skipped to
the next song with a "Skipped" notice, losing the seamless join. It now plays to its very end, downloaded or kept whole
from streaming, and so does the turntable's record of it. Streamed the first time, as it arrives, it still loses its
last hundredth of a second (no skip, no notice), and the next song starts that much early. The first time this build opens, each song an earlier build
gave up on after its check is asked for afresh once, so those come down and stay. Settings > Downloads' **Checked** line no longer
counts a FLAC that was only checked by size; a copy already here that was kept that way stays so until it is
downloaded again (Remove Download, then Download).

- **651 A damaged song stays put.** **Not done yet.** The first time this build opens, Settings > Debug > Downloads'
  log says "launch: N given up on after a check, asked again once (carry-over)" if any were - Random Access Memories
  disc 1 among them - and those come down and stay: Info's **Plays from** says "This phone - checked". Disc 2,
  removed and downloaded again, says "checked" too, not "checked by size". A song whose copy really is damaged fails
  three checks, then says, under Settings > Downloads > **Didn't
  Download** and in the album's download menu, **"Can't keep this song: the copy on the server is damaged."** (an
  admin is told to replace the file on the server, then Try Again). Close the app from the app switcher and open it
  again: it isn't downloaded again (the log says "launch: N damaged, kept given up on", with no new "here" line for
  it). Replace its file on deadwax, then open the app: if the new file's size is different it comes down once, by
  itself (the log says "1 damaged, changed on the server since, asked again"), and stays; a replacement of exactly the
  same size isn't seen, so **Try Again** for it. **Try Again** downloads a damaged song at once. A song of disc 1
  downloaded (or played twice, the second time from what streaming kept) plays to its very end - its last seconds
  heard, no "Skipped" notice, and the next song joining with no gap - and the turntable plays its last second. Stream
  a song of disc 1 the first time (not downloaded, nothing kept yet) into the next: on the Mac's own test it loses its
  last 544 samples (12 ms) with no skip or notice, so say whether the join sounds clean or clicks. On the Mac, the same.
  On Ethan's phone too, or "not done yet". Only the phones and the Mac can tell all of this: the tests here play files
  offline, through the same code, but not the App around it, nor a phone's own iOS, nor a real stream.

#### The Library's top, out of iOS's bar again (652)

The app froze as it opened (1 Dec): the Library's pages, laid side by side, never finished laying themselves out under
iOS's own bar, where the Library's top had been put on 27 Nov - and the whole app stopped answering. So the top is the
Library's own row again, with iOS's bar hidden over the pages, as it was until 27 Nov: the magnifying glass, the
switch and the •••, looking just as they did in the bar - two bare white glyphs and the switch, on black, with no
circles. The pages you open from the Library (an album, an artist, Downloaded, All songs) keep iOS's bar, with their
title and the way back. This time nothing measures the row itself: the app reads from the screen how much of its top
the status bar and the Dynamic Island take, and where the Library's page starts, and brings the row down by the
difference. It reads them again only when the screen says something changed, never while anything is open over the
Library (Now Playing, a sheet), and nothing the row does can change what it reads, so it can't chase itself. If the
row is ever wrong, Settings > This Phone > Debug's Library **Row** line has the three numbers - write them down. This
replaces the 27 Nov 652 (the top in iOS's bar), and still replaces 249 and 615. On the Mac nothing has changed.

- **652a Ten opens.** **Partly done** (Green Anole, 1 Dec, 22f2e130: it opened every time, swiped away between, and opened offline; the open after an hour closed not yet). Open the app ten times, swiping it away in the app switcher between each: it
  opens every time and answers at once - no frozen screen. At least once after it has been closed for an hour or
  more, and at least once with the phone offline (Wi-Fi and WireGuard off): then the offline banner shows under the
  row, not over it. From the second open after installing, the row is in its place from the first moment the Library
  shows; it doesn't start at the very top and drop down (on the first open after an install it may, once).
- **652b Clear of the island.** **Done on Green Anole** (1 Dec, 22f2e130: the row in place, below the island). Each of those times, the magnifying glass, the switch and the •••
  sit wholly below the Dynamic Island and the status bar's time and battery, on black, with no glassy circles behind
  them, and the page's line (its count, its order, Yours | All) wholly below the row; "Library" never shows large and
  then jumps as it opens. Scroll a page up: the list goes under the page's line, and the row stays put. Note Debug's
  Library **Row** line once when the row is right, and every time it isn't.
- **652c Find.** **Done on Green Anole** (1 Dec, 22f2e130). Press the magnifying glass: the field opens under the row with the keyboard up,
  and the row doesn't move. Type a few letters: the list narrows. With Find still open, switch to another page (swipe,
  or tap its word): the field shows that page's own words. **Cancel**: the field closes and the whole list is back.
  Afterwards the magnifying glass, the switch, the ••• and the line's choices (the order, Grid and List, Yours | All)
  all still answer.
- **652d Away and back.** **Done on Green Anole** (1 Dec, 22f2e130). Leave the app for some minutes (another app, or the phone locked) and come
  back: the row is where it was, clear of the island, and Find works as in 652c.
- **652e What comes and goes.** **Not done yet.** Open Now Playing and close it; open the •••'s **Edit Order** and
  close it with **Done**; open an album and go back, once with **‹ Library** and once with a swipe from the screen's
  left edge. Each time the row is clear of the island the whole while, and it doesn't jump down or up as the page,
  the sheet or Now Playing goes. The album's top has iOS's bar, its title and **‹ Library**, as before.
- **652f The largest text size.** **Not done yet.** At the largest standard text size, with three pages on a narrow
  phone (or four - logins off - on most phones at the standard size): the switch moves onto its own row under the two
  glyphs, no word cut short, the whole of it below the island. VoiceOver reads the magnifying glass and the ••• first,
  then the switch.
- **652g Both phones.** **Not done yet.** 652a-652f on Green Anole and on Ethan's phone, or "not done yet" for one. On
  the Mac, the Library's top is as it was.

#### No circles in the bars (653)

On the iPhone, iOS 26 put every button in a page's top bar on a round grey glass - the back button, **Edit** and the
**•••** on an album's page and a playlist's, the **•••** on an artist's, the back on the album you don't have and on
an artist you don't have. You asked for them gone (27 Nov): now they're the app's own words and marks, straight on the
page as the drawings have them - the back is **‹** and the name of the page it goes back to in purple (**‹ Library**),
**Edit** is purple words, and the **•••** is bare. The way back is the app's own on every page you push in a tab,
since iOS has no way to take the glass off its own: it still goes back with a swipe from the screen's left edge or
from the middle of the page, and VoiceOver still calls it "Library, Back". What it can't do is iOS's long press on the
back button that listed the pages behind it. If iOS's own back - with its circle - shows on one of those pages, the
app couldn't keep the swipe there, so it left iOS's back as it was; say which page. On iOS 18 and earlier there's no
glass, and nothing changes; the Mac doesn't change.

- **653 No circles.** **Not done yet.** On Green Anole: from the Library, push one page (open an album), then swipe
  from the screen's left edge, and once more from the middle of the page: each follows your finger and goes back, and
  coming back halfway and letting go keeps the page. Then open the album again. Its top row is **‹ Library** in purple
  at the left - just the **‹** for a moment as it opens, never "Back" turning into the name - and **Edit** in purple
  words and a bare **•••** at the right, with no circle or capsule behind any of them; the same as you scroll the
  cover away (the album's name in the middle). Swipe right from the album's cover: it goes back. Swipe right on one of
  its songs: it still adds the song to the queue, not going back. Open its artist: **‹** and the album's name (or **‹
  Back** for a long one), and a bare **•••** when it holds Which artist is this?, no circles. Search for an album you
  don't have and open it: **‹ Search**, no circle; and an artist you don't have: **‹ Search**, and their name in the
  middle once you scroll, no circle. Open one of your playlists: **‹** and the page you came from, **Edit** in purple
  words and a bare **•••**, no circles. Tap **Edit**: the back is gone, with **Cancel** at the left and **Done** at
  the right in words, no circles - and a swipe from the edge or the middle does nothing while it's open; **Cancel**
  brings the back again. On each, tap the back: it goes back; swipe from the edge and from the middle: it goes back.
  In the EQ's filter editor (Settings > Playback > EQ, **Advanced** on, tap a filter or **Add Filter**), drag the
  filter's handle on its curve to the right: it moves, and the page doesn't go back - and the same with a handle on
  the EQ page's own curve. With VoiceOver on, the back reads "Library, Back" (the page it goes back to, then Back),
  and a two-finger scrub goes back - from the page, and with the back itself selected. At the largest text sizes,
  touch and hold the back: it shows large, as the tab bar's buttons do. In Settings > Manage > People, while a change
  is being saved the back is gone and a swipe from the edge or the middle does nothing, as before. On Ethan's phone
  too, or "not done yet". The Library's own top (652) still has no circles behind the magnifying glass, the switch or
  the •••. On the Mac, an album's, an artist's, a playlist's and the album you don't have's toolbars are as they
  were, and a playlist's **Edit** still has **Cancel** and **Done**.

#### The Library's line shows what is chosen (654)

You said it wasn't clear which of Yours and All was chosen on the Library's line, nor which of the grid and list
marks (27 Nov), and chose the underline. Each of the four is grey now until it's the chosen one, which is white over
a short purple line, the same line the switch above it marks its page with; a chosen word is bold too. There's no
thin line between Yours and All any more: the two words sit side by side. Purple words on the line are only what
opens something or takes you somewhere, the order with its little arrow and **New Playlist…**. The grid and list
marks are a little smaller than before, the size the design draws them, and grow with the text size; otherwise
nothing on the line has moved and nothing works any differently.

- **654 Which one is chosen.** **Not done yet.** On each Library page - Albums, Artists, Playlists, and on All the
  Songs page - say at a glance which of the grid and list marks (Albums only) and which of **Yours** and **All** is
  chosen: the chosen one white over a short purple line, the other grey. Tap the other one: the white and the line
  move to it. The order (Albums' and Artists', with its little arrow) and Playlists' **New Playlist…** are still
  purple, and still open their menu and their sheet. With VoiceOver on, the chosen one is read as "selected". Then
  at the largest text size (the iPhone's Settings > Accessibility > Display & Text Size > Larger Text, at its end): the
  same, nothing cut short, and where a line is too long it still drops its count's word first, then puts the marks
  and Yours and All on a line of their own under the words. Say if the grey reads too faint beside the white, if the
  purple line is easy to miss under a small word like **All**, if the grid and list marks look too small beside the
  words, and whether a tap just between two of them takes the nearer. On Ethan's phone too, or "not done yet". On the
  Mac, the Library while deadwax can't be reached (its Downloaded albums) shows the grid and list marks this way too,
  at the size they were; nothing else on the Mac changes.

#### Now Playing's readout under the scrubber (655)

**Not done yet.** On the phones alone: Now Playing's "3 of 11 · FLAC 16/44.1" has moved from beside the title to
between the scrubber's two times. The Mac's player bar keeps its own, as it was. Nothing plays any differently.

- **655 The title's row, and the readout between the times.** **Not done yet.** On Green Anole, then on Ethan's phone:
  queue an album and open Now Playing. The title, and "Artist — Album" under it, have the whole width with nothing
  beside them - a long title runs on to the right-hand margin before it is cut short. Under the scrubber, one line:
  the time played at the left, "3 of 11 · FLAC 16/44.1" in the middle, the time left at the right, all in the same
  small typewriter figures, the middle one a shade dimmer than the times. The times are at the bar's two ends, as
  before. The middle one is centred on the screen's width rather than in the gap the times leave, so it sits about
  3.6 points off that gap's middle (the time left has its minus sign): that way it holds still as the clocks count and
  gain or lose a figure. Skip a song: the number moves on. Play a song added with Play Next: the format alone, still
  centred. With VoiceOver on, after "Position in the song" it reads "3 of 11, FLAC, 16-bit, 44.1 kHz", as before. Make
  the text the largest accessibility size: the readout takes a line of its own under the times, centred - never
  beside the title - and the bar and its times rise by that line, the titles with them; the play buttons and
  everything under them stay where they were. Tap **Turntable** and back at that size: nothing jumps - the titles and
  everything above them stay put through the swap. The turntable shows no readout of the song's place, and at that
  size alone its record has a line less room. (Say whether the middle line reads well between the times, or sits too
  close to either.)

#### Credits on Info (656-665)

Info now shows who played on a song, from MusicBrainz (see [Info](#info)): on the phone a **Credits** group between
This song and The album, on the Mac a Credits box above the song's facts. And Info can be opened for any song of an
album page, not only the one playing: its **•••** has **Song Info**. None of this needs a setting.

- **656 A song's own credits.** **Not done yet.** Play Back in Black (AC/DC's album of 1980) and open Info: under This
  song, "Credits · On This Song", then the five of them - lead vocals first - each with what they did at the right,
  then **Written by** and **Produced by** a line each, and "From MusicBrainz" with
  **N More Credits** beside it. The rest of Info was there before the credits came ("Loading credits" while they do).
  Someone with a long list of instruments has it on two or more lines at the right, never more than a little over half
  the row, and their name beside it shows at least its first word. Say if a long list wraps badly, or a name is cut
  short.
- **657 More credits, and a person's page.** **Not done yet.** Tap **N More Credits**: the engineers, mix and
  mastering appear under Produced by, where they are, and the button goes. Tap Brian Johnson: Now Playing goes down and
  his MusicBrainz artist page opens. Come back and open Info on the next song: its credits are its own, folded again.
- **658 The album's credits, and the band.** **Not done yet.** Find a song MusicBrainz credits only on its album
  ("Credits · On the Album", "MusicBrainz lists these for the whole album, not song by song."), and one with no credits
  but a band ("The Band in 1978" or the album's year, never "on this song"; "These were the band's members that year;
  others may have played."). Where MusicBrainz doesn't say when each was in the band: "The Band's Members", and
  "MusicBrainz has no credits for this album, and doesn't say when each member was in the band. Everyone listed has
  been a member at some time; not all of them will have played on this." Say what you found, and whether the words
  read right.
- **659 Nothing, and the way on.** **Not done yet.** A song of an album MusicBrainz knows but credits nothing on:
  "MusicBrainz has no credits for this album yet." and **Add Them on MusicBrainz**. Tap it: the release's page opens in
  Safari, beside the app, and the music doesn't stop; come back and Info is where you left it.
- **660 An album with no release.** **Not done yet.** A song of an album not matched to a release: "This album isn't
  matched to a release, so its credits can't be looked up." As an admin (or someone with **Edit albums**), **Choose a
  Release in Edit Album** under it opens Edit album for that album; signed in as someone who may not - **Look after
  the library** alone included - there is no button. Choose a release in Edit album, then wait for Navidrome's scan (a
  few seconds) and open Info on that song again: its credits are looked up afresh, and the note and the button are
  gone.
- **661 Out of reach.** **Not done yet.** Open Info on two songs, then turn WireGuard off and open Info on each again:
  their credits are there at once. On a third song you hadn't opened, there is no Credits group - not even "Loading
  credits" for a moment as Info opens - and nothing else in Info is missing. Turn WireGuard back on: the third song's
  credits come.
- **662 Song info on the phone.** **Not done yet.** On an album page, a song's **•••** (not the one playing) >
  **Song Info**: a sheet titled Info with **Done**, that song's cover and facts, its Credits, and The album - no Go to
  album, no Debug tab, and the music playing doesn't change. The sheet is one grey all over, its bar too - the grey Now
  Playing's Info has. **Go to Artist** puts the sheet down and opens the artist.
  With VoiceOver, the song's row has **Song Info** among its actions.
- **663 The Mac's Credits box.** **Not done yet.** On the Mac, play Back in Black and open the side panel's Info: a
  **Credits** box between the buttons and the song's facts, with **On This Song** and the five of them (click a name:
  their MusicBrainz page), **Written By**, **Production** with every job and **Recorded** "April to May 1980" last, and
  "From MusicBrainz". Nothing is folded away. Each person's row is at least as tall as a fact's, and a long list of
  instruments wraps at the right with the name still showing.
- **664 The Mac's Info follows the song selected.** **Not done yet.** On an album page, click a song that isn't
  playing: Info says "Selected Song" and is about it, its credits a moment later. Move with ↑ and ↓ through a few
  songs quickly: Info follows, and the credits are of the song you stop on. Right-click a song > **Song Info**: the row
  is selected and Info opens. Click away so no song is selected (another page): Info is the song playing again. Click
  the song that's playing: Info says "Playing", with its Debug tab (as an admin), Gapless and Normalization. Then
  double-click a song (or select one and press Return): it plays, no row stays selected, and Info says "Playing" about
  it. Select a song, then click **Play** in the toolbar, and again with **Shuffle**: each time the selection goes and
  Info says "Playing". An album or an artist selected on their pages still shows theirs, as before.
- **665 Both phones.** **Not done yet.** On Green Anole, 656-662 and at the largest text size (the iPhone's Settings >
  Accessibility > Display & Text Size > Larger Text, at its end): the credits' rows put what each person did under
  their name, **N More Credits** goes under its line, and nothing is cut short. On Ethan's phone, 656, 657 and 662, or
  "not done yet". On the Mac, 663 and 664.

#### Faster (670-676)

The app asks deadwax for less of what it already had, so pages you've seen before open sooner. Nothing plays any
differently.

- **670 Covers after a restart.** **Not done yet.** Scroll your Albums, quit the app (swipe it away), open it and scroll
  the same albums: the covers are there at once, not grey squares filling in (some may be asked again and come back
  unchanged - a cover is kept a day at most before deadwax is asked whether it still stands). Quit again, turn WireGuard
  off and open it: the covers you'd seen still show, where they were grey; turn WireGuard back on and they're asked
  again. Replace an album's cover in Edit album and wait for Navidrome's scan (a few seconds): its page and its tile
  show the new one. Then quit, open the app again and look at that album's tile and its page: still the new cover, never
  the old one. Do the same for an artist with Artist images, Save: once Navidrome has scanned, their tile in Artists
  shows the new picture, after a quit and an open too. If one ever still shows the old picture, it's right again within
  a day at the latest.
- **671 An album opened again.** **Not done yet.** Open an album, go back, open it again: its songs are there at once,
  with no wait. Open an artist, wait for Play to light up, then open one of their albums: its songs are there at once
  too, and Play plays them straight away. Change something in Edit album (a title, say) and go back to the album: it
  shows the change, not the old songs - and the same when you opened Edit album from Settings > Manage rather than from
  the album, once Navidrome has scanned. Add an album to your library (or remove it), from its page or from Get's store
  line, then open its artist: the album's "in your library" mark follows. Sign out and in as someone else: nothing of
  the first person's albums shows before deadwax answers.
- **672 Edit album after a restart.** **Not done yet.** Quit the app, open it, and open Edit album on an album (or
  Settings > Manage > Edit an Album): the folder is found sooner than it was on the first try after a restart. Change
  something in it, quit, open it again and edit it: it shows the change.
- **673 Artists, switching back and forth.** **Not done yet.** In the Library, switch between Albums, Artists and Songs
  a few times within a minute: Artists doesn't flicker or redraw each time you come back to it (the server's log shows
  one `/navidrome/artists` for the minute, not one per switch). Wait over a minute and switch again, or pull down on
  Artists: it asks again. Move an artist's albums under their current name, then go back to Artists: the new name shows
  once Navidrome has scanned the move (a few seconds; go back to Artists again if it hasn't yet).
- **674 Artist pages in a row.** **Not done yet.** Open an artist, go back, open another, and another: each page's
  albums you have are marked as quickly as the first (the server's log shows one `/library/owned` for the run, not one
  per page). Pull down on an artist page: it asks again. Play and Shuffle light up as soon as they did before.
- **675 Requests, nothing moving.** **Not done yet.** Open Requests with nothing downloading: the server's log shows
  `/download/jobs` about once a second, not twice, and the list sits still. Start a download: from the next look the
  progress moves as smoothly as it did before.
- **676 The Mac, and someone else.** **Not done yet.** Do 670 to 675 on the Mac app too - in Albums and Artists as a
  list as well as tiles: open an album or artist by selecting it, select another, then the first again, and its songs
  are there at once. Then sign in as someone else (or on the other phone): their albums, artists and Edit album show
  only theirs, never the first person's.

#### Pins (680-689)

Albums and artists can be pinned to the top of the Library's Albums and Artists, in your own order, and to the Mac's
sidebar - the same pins as the web app's Home (see [Pins](#pins)). None of this needs a setting.

- **680 Pin an album.** **Partly done** (Green Anole and the Mac, 2 Dec, 735589c4: "pins work on both, sidebar shows
  them on mac" - pinning works; the Pinned part at once on reopening, and nothing moving or redrawing, not yet). Open an
  album of yours and tap the **pin** at the right of the top row: it fills. Go to the Library's Albums: under the line,
  **Pinned** with **Edit** in purple at its end, the album as a tile, then **All Albums** over the whole list - and the
  count on the line is what it was. Switch to List: the pin is a row, as the list's are. Open the web app's Home: the
  album is pinned there too. Quit the app (swipe it away) and open it again: on Albums the Pinned part is there with the
  list, not dropped in above it a moment later. Back on the album's page, tap the pin again: it empties, and Albums is
  just as it was before, with no Pinned and no All albums. Say if anything on the page moved or flickered as the Pinned
  part came or went, or if the albums under it redrew (covers blinking) rather than just moving down or up.
- **681 The •••, and an artist.** **Not done yet.** On another album's **•••**, tap **Pin**: the menu closes and the
  notice says "Pinned" and its name; the ••• now says **Unpin**. Open an artist: the ••• has **Pin** too, and the pin
  glyph is beside it. Pin them with the glyph, then go to the Library's Artists: **Pinned**, the artist as a row like
  the list's, then **All Artists**. Tap the row: their page.
- **682 Your order, whatever the sort.** **Not done yet.** Pin three albums, one after another: the last pinned is
  first. Change Albums' order (Title, Recently added, Year): the three never move, only the list under All albums
  does. Tap **All**, then **Yours**: the same three, in the same order, on both. Tap the magnifying glass: the pins
  stay until you type; type, and the Pinned part goes, Find finding only in the list ("12 of 3012 albums"); clear
  what you typed (or Cancel), and it's back. On a server or a person with nothing in their library (or an empty
  Yours), pin something from All, then look at Yours: the pin is there above "Nothing in your library yet.".
- **683 Edit.** **Not done yet.** Tap **Edit** (it reads **Done** now): each pin is a row with a red **−** and a
  handle at its end. Drag the last one to the top by its handle - the rows make room as you go, and a finger anywhere
  else still scrolls the page. Tap the **−** on another: it goes. Tap **Done**: the new order shows, the one unpinned
  gone, and the web app's Home has the same. Tap Edit and Done again with nothing changed: nothing is sent (the
  server's log shows no PUT). With VoiceOver on, a row's actions are Move up, Move down and Unpin, and after one it
  reads where the pin went ("Dummy: 2 of 3") or "Dummy unpinned". Tap Edit, drag a row by its handle and, still
  holding it, pull down Notification Centre (or have someone call): back in the app the rows are where they were, and
  a handle drags again. Tap Edit, move a row, then type in Find: the pins go; clear Find: Edit is still open with
  your move - tap Done and it's saved. Quit the app, drag the last pin to the top on the web app's Home, then open the
  app on Albums: the old order shows with **Edit** dimmed until deadwax answers (perhaps too quickly to see), then the
  web's order; tap Edit and **−** one pin, then Done: the others keep the web's order, here and on the web. Tap Edit,
  and with it open pin another album from its page (or on the web app, then go to another tab and back): it joins
  Edit's rows at the top, and Done keeps it there - or where you dragged it.
- **684 An album you don't have.** **Not done yet.** Search for an album nobody has and open its page: the pin is at
  the top right. Pin it: on Albums it's under Pinned, dimmed, "Not ready to play yet" under its name; tap it and the
  notice says so, and nothing opens. Get the album, and once it's filed and Navidrome has scanned it, go back to
  Albums: the pin is lit and opens the album - the pressing you chose.
- **685 A pinned album that's gone.** **Not done yet.** Pin an album you can spare, then delete it (Edit album >
  **Delete Album…** > Delete permanently): under Pinned it stays, dimmed, "Removed from the collection" under its name; tap it and the notice says
  "…: Removed from the collection." and nothing opens. Edit, **−**, Done: it's gone from the pins, here and on the
  web app.
- **686 Out of reach.** **Not done yet.** Away from home's Wi-Fi, on the Library's Albums, turn WireGuard off and
  stay on the page: the pins stay, and Edit is dimmed; Artists keeps its pins, its Edit dimmed too; the pin on an
  album's and an artist's top row and Pin in the ••• are dimmed - tapping them does nothing. Turn WireGuard on, tap
  **Edit** on Albums and move a row, then turn it off again and tap **Done**: Edit stays open with your move, and
  "Not saved. Can't connect to deadwax. Check your connection, then try again." shows under the pins. Now go to
  another tab and back (or put the app in the background and bring it back): Albums is Downloaded, with no Pinned
  part - Downloaded has none. Turn WireGuard back on, go to another tab and back: Albums, with its pins and Edit
  still open with your move; tap Done and it's saved. The controls light, and pinning works again.
- **687 The Mac's toolbars and right-clicks.** **Partly done** (the Mac, 2 Dec, 735589c4: "pins work on both, sidebar
  shows them on mac" - pinning works on the Mac; the folded •••, the right-clicks and an album you don't have, not yet).
  On the Mac, an album's toolbar ends with **Pin**: click it and it reads **Pinned**, lit as a chosen thing is; click
  again and it's Pin. Narrow the window until the toolbar folds: the ••• has Pin or Unpin. Right-click an album's tile
  or row anywhere: Pin or Unpin is in its menu. An artist's page: **Pin** at the toolbar's end (in its ••• when narrow).
  The Library's Artists: right-click an artist's row or picture - Pin or Unpin is all it offers. An album you don't
  have: **Pin** at its toolbar's end. Known, not new: just after an album's tags are edited, until Navidrome has scanned
  it again, a right-click may offer Pin for an album that's pinned, and pinning there makes a second pin of it - Unpin
  one.
- **688 The Mac's sidebar.** **Partly done** (the Mac, 2 Dec, 735589c4: "pins work on both, sidebar shows them on mac" -
  the sidebar shows them; Unpin, a gone album, quitting and reopening, and following a phone's reorder, not yet). With
  nothing pinned, the sidebar has no Pinned heading at all. Pin an album and an artist: **Pinned** appears between
  Library and Playlists, one row of words each, the newest first. Click each: its page opens. Right-click a row >
  **Unpin**: the row goes, and with the last one gone the heading goes too. Click a pinned album that's gone (685): the
  notice says why, and nothing opens. Quit the Mac app and open it again: Pinned is there at once, as you left it. Rows
  can't be dragged; reorder on the phone (683) and the sidebar follows the next time the Mac asks for pins - when you
  switch back to the Mac app, or open an album or an artist - but only once the pins it has are more than 30 seconds
  old: switch back within 30 seconds of its last ask and it keeps what it has; wait, switch away and back again, and it
  follows. Quit the Mac app, drag the last pin to the top on the web app's Home, then open the Mac app and right-click a
  pin at once: **Unpin** is dimmed until the Mac has deadwax's answer (perhaps too quickly to see), and the sidebar then
  has the web's order; Unpin one, and the others keep the web's order, on the web too. Known, not new: a pinned row
  isn't drawn as the chosen row while its page is open, as a playlist's row is.
- **689 Both phones.** **Not done yet.** On both phones and the Mac, each signed in as its own person: James's pins
  are James's and Ethan's are Ethan's, on the phones' Library and the Mac's sidebar alike. Leave the other phone,
  signed in as the same person, on Albums and lock it; pin an album on the first phone, then unlock the other and
  bring the app back: the pin is there (Albums asks each time it shows, and as the app comes back to the front). Unpin
  it on the Mac's sidebar, then go back to Albums on the phone: it's gone. Sign out and in as the other person: none
  of the first person's pins shows, not even for a moment - their own (if they've opened the app on this phone
  before) show with the page.

#### The Mac is square (690-695)

James, 1 Dec: the Mac's album art had rounded corners - "Yes, square covers" - and then its buttons and boxes too: "Yes,
square them". The Mac now has the phone's corners. Only the Mac changed: nothing on the phone should look any different.

- **690 Covers.** **Not done yet.** On the Mac, look closely at a cover's corners at its largest (an album's page) and its
  smallest (a row in Albums as a list): square, its thin grey edge square with it, no rounding at any size. An album
  with no cover, and a playlist with none: the empty square is square too.
- **691 Buttons, fields and boxes.** **Not done yet.** On the Mac: the toolbar's buttons and the joined **Queue |
  Lyrics | Info** of the player bar, the sidebar's search field and a lit sidebar row, a selected row in a list, the
  **Albums | Playlists** switches, the boxes of Settings and Edit album, Edit album's folder tabs (**Release | Tags |
  Artwork | Lyrics | Delete**), chips ("FLAC", "Needs a look"), Requests' count in the sidebar, a checkbox, Shuffle
  and Repeat while on, a download's bar, and the ✕ over a cover shown full size (click the player bar's cover): every
  corner square. Say if any reads badly square.
- **692 What stays round.** **Not done yet.** On the Mac: the player bar's play, previous and next keys and their rings
  are round; the dot under Shuffle or Repeat while it's on is round; artists' pictures (Artists as a list and as tiles,
  an artist page's band, Similar Artists, an artist in Search) and people's (the sidebar's Manage > People) are circles;
  the sidebar's magnifying glass is as it was.
- **693 Nothing else moved.** **Not done yet.** On the Mac: nothing changed size or place - no words cut short, no
  button wider or narrower than before. A pressed button still sinks, a chosen folder tab still has its purple line, a
  field still turns purple at its edge while you type, and Tab still rings what it reaches.
- **694 The phone.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): the Library's tiles
  and rows, an album's page, Now Playing, the Queue, Info, Search, Requests and Edit album look as they did before this
  build - square covers and buttons, round artist pictures and your initial in Settings.
- **695 The Mac.** **Not done yet.** Where to look for any rounding left, on the Mac:
  - Albums and Playlists, as tiles and as a list; an album's page and a playlist's page;
  - an artist's page: its band's picture (round), their albums, top songs and Similar Artists;
  - Search (an album, a song, an artist) and an album you don't have (Get);
  - Requests, and Downloaded (albums and playlists);
  - the side panel: the Queue's song playing, Lyrics, Info (a song's and Album info) and the EQ;
  - Add to a playlist (its **New Playlist…** square and each playlist's cover);
  - Edit album: its header, Release (both covers), Tags (a song file's picture), Artwork, Lyrics and Delete, and the
    folder list beside it;
  - the sidebar's Manage: Edit an album, Needs a look, Library care, Server settings, the event log and People;
  - the sign-in screen, and Settings' own boxes.

#### The app's fonts: M PLUS 1 and M PLUS 1 Code (700-707)

James, 1 Dec: "let's switch it all to m plus 1". The app's words are now in M PLUS 1 and its readouts in M PLUS 1 Code,
on the iPhone and the Mac, in place of the faces of 25 Nov (610-611, never checked). The sizes and weights are as they
were, and lines are spaced as the design canvas spaces them. Japanese titles now draw in the app's own face.

- **700 The faces.** **Not done yet.** On both phones and the Mac, look at a page of each kind - the Library, an album,
  Now Playing, the Queue, Info, the EQ, Search, Requests and Settings: the words are M PLUS 1 and the readouts M PLUS 1
  Code, as the design canvas draws them. Lines are taller than in the 25 Nov build - words' lines about 11%, a line of
  readouts alone about 20% - so a row as tall as its text (Info's facts, a note, a description, Now Playing's times) is
  a point or two taller: that is the design's spacing, not a fault. A title or a note that wraps onto a second line sits
  as close as on the boards, not further apart - except where iOS draws the text itself: a navigation bar's title, the
  search field, a segmented control and a box you type in (a tag, the lyrics editor) keep the font's own, taller
  spacing; say if one of those looks out of place beside the rest. Where a readout sits beside words - Settings'
  Downloads row, the EQ's preamp, Info's facts, the Mac's tables and status bar, the player bar's line under the title -
  both sit on one line, the readout not higher or lower. The readouts look a little larger than before at the same size,
  and narrower. Say anything that looks too heavy, too light, too big or out of place.
- **701 Japanese titles.** **Not done yet.** Find an album or a song with a Japanese title (in Search, if the library
  has none): in its row, on the album's page, in Now Playing and in the player bar, the kana and kanji are in the same
  face as the Latin letters beside them, not a different or heavier one (all but a rare kanji, outside the faces' some
  5,300, which iOS draws in its own face), and the row is no taller than its neighbours.
  A Greek or Cyrillic name still draws - every letter, none a box - in iOS's own face.
- **702 The tab bar.** **Not done yet.** On both phones: Library, Search, Requests and Settings each whole under its
  symbol, at the standard text size and at the largest, none cut short or crowding its neighbour; Requests' count
  still sits on its symbol.
- **703 Now Playing's times.** **Not done yet.** On both phones, play a song: under the scrubber the two times and,
  between them, the readout ("3 of 11 · FLAC 16/44.1") sit on one line at the standard text size, and the times'
  figures hold still as they count. At the first accessibility size the readout goes under the times on a 375-point
  phone (an iPhone SE or mini) and stays between them on a wider one; at no size does anything overlap or get cut.
  On the Mac, the player bar's clocks hold still as they count.
- **704 A long title truncating.** **Not done yet.** A song or an album whose title is too long for its row: on one
  line ending in "…", as before, the row no taller than one with a short title - in the Library's rows, an album's
  songs, Search, the player bar, the Queue and the Mac's lists. On an artist's page, under Similar Artists, "Not in
  your library" under a tile is whole, not cut to "Not in your libr…" (its letters may sit a hair closer than
  elsewhere: that is how it fits).
- **705 The largest text size on the phone.** **Not done yet.** Under the iPhone's Settings > Accessibility > Display
  & Text Size > Larger Text, at the largest size before the accessibility ones and at the largest of all: nothing is
  cut off or overlapping. In particular, the Library's switch folds under its circles with each word whole - with no
  library of your own, all four, "Playlists" not cut; the Queue's History and Clear go into its ••• from one size
  above the standard, and the EQ's "EQ on" goes at the largest size before the accessibility ones; and in Server
  settings, Revert with the address it brings back goes across its card and wraps, at the standard size too.
- **706 The Mac's status bar and fixed frames.** **Not done yet.** On the Mac: the status bar's readouts (a
  download's speed, Settings' line and version) whole; the lists' fixed columns (Albums and Playlists as lists,
  Requests, an album's songs, the event log) hold their numbers whole. Settings shows two columns of boxes only in a
  window about 1304 wide or wider (1705 with the side panel open), every button whole in both columns; Server
  settings two from a page of 1006. In Needs a look, an album's Tags at the narrowest (the side panel open in the
  window as it first opens): It's fine on a line of its own over Revert and Apply to all, nothing cut.
- **707 Both phones and the Mac.** **Not done yet.** 700-706 on Green Anole, then on Ethan's phone (or "not done
  yet"), and on the Mac where they say so.

#### Every missing track (710-715)

James, 1 Dec: "when a source is missing a bunch of tracks, it just says "and x more" but I would like to be able to
click or tap on that to see exactly what's missing" (see [Getting an album](#getting-an-album)). Still app 0.13 (13).
Every track is listed with **deadwax 2.1.64 or later** on the server; on an older one the list stops after five, with
"and N more" under them. None of this needs a setting.

- **710 The arrow.** **Not done yet.** Get an album (**Get the Album** on an album you don't have) and find a source
  missing more than three tracks: its amber line ends "and N more", with a small amber arrow at its right. A source
  missing one to three has no arrow (713).
- **711 Every track.** **Not done yet.** Tap anywhere on that line: it reads "Missing 10 tracks" (however many), the
  arrow points up, and under it every missing track is listed with its number on the left, in the album's order, each
  title on one line - nothing named "track 7" unless MusicBrainz has no title for it. Tap the line again: the list
  closes and the line is as it was. Open the list and tap the score too: **Why it's a …% match** opens under the list,
  and both stay open; close either and the other stays. Then **Search Again**: every card comes back closed. Say if the
  list is hard to read, or if anything above it on the card moves as it opens.
- **712 Two discs.** **Not done yet.** On a two-disc album (The Wall, say) find a source missing tracks from both
  discs: the list is split under **Disc 1** and **Disc 2**, and Disc 2's numbers start again at 1, as on the album
  page (Hey You is 1, Comfortably Numb 6). On a one-disc album the list has no headings.
- **713 One to three.** **Not done yet.** A source missing one, two or three tracks: the line names them all, as
  before, with no arrow, and tapping it does nothing.
- **714 Never a download.** **Not done yet.** Tap the line of a source - open it, close it - then look in Requests:
  nothing new is there. The card's **Get** still gets it, as before.
- **715 Both phones and the Mac.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): 710 to
  714. The line is easy to hit anywhere along it, the whole of its height. On the Mac, in the side panel's Sources:
  the same with a click - the arrow, the list, Disc headings, nothing gets. With VoiceOver on (a phone): the line is
  one button, read as it's written, then "collapsed" or "expanded", and "Shows every missing track" while it's
  closed; open, each row reads "Track 3, …" and **Disc 2** is a heading. At the largest text size, the numbers stay
  in one column and a long title takes up to three lines.

#### About at the top (720-727)

James, 2 Dec: "sometimes the description is at the top and sometimes at the bottom. Let's make it consistently at the
top." [About](#artists) is at the top of every artist's and album's page now - three lines long, two on the phone's
album page - and what's under it moves at most once as it comes in, smoothly. Still app 0.13 (13); any deadwax that
has About (Last.fm's words need **deadwax 2.1.42 or later** and the key). None of this needs a setting.

- **720 An artist, on the phone.** **Not done yet.** Open Portishead: their picture and name, **Play** and
  **Shuffle**, then **About** - its heading, Wikidata's quiet line, three lines of words and **More** with the link -
  then Top Songs and the albums. **More** opens every word where they are, **Less** closes them. Open an artist whose
  Top Songs come late: About is still under Play and Shuffle, never at the foot.
- **721 An album, on the phone.** **Not done yet.** Open Dummy: the cover and its lines, **Play** and **Shuffle**,
  then About, short - no heading, two lines of words, **More** and the link - then the songs. At the standard text
  size the first songs should be on the first screen: worked out, not yet seen, they start about 513 points under the
  top bar, with about 606 to see above the player. Then open an album that isn't in your library (Add to my library
  showing under Play) and one with a download line under its badge: those push the songs down - about 22 points for
  the download line, about 65 to 90 for Add to my library - so the first song may sit just under the first screen
  there. Say what you see. **More** opens Wikidata's line and every word in place; the songs move down for them and
  come back with **Less**. If you come across an album with only Wikidata's quiet line and no words, About is that
  line alone, with no **More** - say if you see one.
- **722 The room, held.** **Not done yet.** Quit the app and open it again, then open an artist and an album you
  haven't opened since: under Play and Shuffle an empty space About's usual size, and the words fade into it. What's
  under it - Top Songs and the albums, the songs - moves at most once, smoothly, never a jump: not at all when the
  words fill the space as usual; up a little for words with no Wikidata line (about 24 points on an artist's page) or
  fewer lines (about 20 a line), down a little for a two-line Wikidata line (about 18), up about 50 for short words
  with no link, and more - about 73 on an album, 117 on an artist - for Wikidata's line with no words under it.
  Back, then open the same page again: the words are there at once, no space and no fade - and **More**, where it
  shows, is there from the start; where the words fit, there's no **More** fading away and nothing sliding up under
  it.
- **723 Nothing to say.** **Not done yet.** An album with no description (one whose folder has no MusicBrainz tags,
  say, and nothing from Navidrome): the empty space closes once, smoothly, and the songs move up to Play and Shuffle.
  Back, and open it again: no space at all, the songs right under Play and Shuffle from the start.
- **724 Reduce Motion.** **Not done yet.** Settings > Accessibility > Motion > Reduce Motion on, and 722 and 723
  again (quit the app first): the words appear with no fade, and the space closes at once.
- **725 Offline.** **Not done yet.** Turn on Airplane Mode (and WireGuard off): a page opened before shows its About
  at once; one not opened since the app started holds no space - the songs right under Play and Shuffle. At the
  largest text sizes (Settings > Accessibility > Display & Text Size > Larger Text), About is whole - nothing cut -
  and **More** and the link are easy to tap.
- **726 The Mac.** **Not done yet.** An artist's page: About in the band, under their name, its lines no wider than
  the drawing's, the band growing to hold them; **More** opens the rest in place. An album's page: About beside the
  cover, under its badge, no wider than 420 points; **More** opens every word in a popover. On the artist's page, as
  About's space closes or the words land, their picture, name and chips don't move - only what's under the band; with
  VoiceOver, their name and its lines come first, then the chips ("6 in your library"), then About - swiping right
  through the band, one after another; if VoiceOver stops on a group you have to step into instead (VO-Shift-Down),
  say so. Make the window as
  narrow as it goes (880) and wide (1280): nothing cut, the songs still on the page; as short as it goes, at each View
  > Row Size: the album's About is one row, "About" and **More…**, and the songs keep their box. Then drag the album's
  window slowly from short to tall: About stays one row until the songs lose nothing by its lines, then opens to them
  once, smoothly - never flickering between the two. Open an album with the window just under that height: About
  comes in already as its row (or just over it, its lines) - never its lines for a moment and then the row. The
  side panel's Selected artist shows three lines too. With VoiceOver, the rotor's Headings stop at "About" on both
  pages.
- **727 Both phones and the Mac.** **Not done yet.** 720-725 on Green Anole, then on Ethan's phone (or "not done
  yet"), and 726 on the Mac. With VoiceOver on a phone, an album's About is still in the rotor's Headings, though
  no heading is drawn: VoiceOver says "About", the words, then "heading".

#### Info, sorted (730-738)

James, 1 Dec: "the info in "about" could be organized a bit better overall, it's not easy to find what i'm looking
for"; of the Mac's, "can we make the titles more distinct from the text?"; and "why is the body text two different
fonts?" (see [Info](#info)). Still app 0.13 (13), any deadwax; none of this needs a setting. Play an album you've
played before, with a song whose credits MusicBrainz has (an AC/DC or Wilco album, say), and open Info.

- **730 The order, on the phone.** **Not done yet.** Top to bottom: the song's row; (an admin) **About** and
  **Debug**; **Go to Album** and **Go to Artist**, just under them; **Credits**; **The Song** (Track, Disc, Length,
  Played); **The Album** (Released, Label, Songs, This pressing, then **Album Info**); **Sound** (Format, Size, Plays
  from, Normalization, Gapless, and EQ while it's on); and, for an admin, **On the Server** with the Folder. Nothing
  is missing that was there before, and nothing is in two places. Say if anything is hard to find.
- **731 The headings.** **Not done yet.** On the phone each group's heading is white and larger than its rows - not
  grey - with more room above it than before; Credits' heading still says whose the credits are ("Credits · On This
  Song"). Switch to **Debug**: its groups are headed the same way.
- **732 Written by, once.** **Not done yet.** On a song whose Credits has a **Written by** (or Music by and Words by)
  line, The song has no Written by row. Turn on Airplane Mode, or open a song whose credits weren't looked up: while
  Credits says "Loading credits" or "Credits couldn't be looked up just now.", or isn't there at all, The song keeps
  its **Written by** (when the song has a composer tag). On a song MusicBrainz credits with no writers, The song's
  Written by stays.
- **733 On the server.** **Not done yet.** Signed in as an admin, On the server is the last group, with the album's
  folder in the fixed-width face. Signed in as someone who isn't, there's no On the server group, and The album has no
  Folder row either.
- **734 One typeface.** **Not done yet.** In Info's rows every value - Track's "4 of 10", Length, Played, Released,
  Songs, Format, Size - is in the same face as Label's and Gapless's words, not the fixed-width one, and sits on its
  row as before. Only the Folder is fixed-width. The same in **Album Info** (its ids and barcodes too, a Folder alone
  fixed-width) and, on the Mac, an album page's **Properties** (Released, Added, Format and Size in the words' face,
  the Folder fixed-width; each row as tall as before). The clocks under the scrubber, a track list's lengths, and the
  Queue's lengths are still fixed-width.
- **735 The Mac's order.** **Not done yet.** On the Mac, open the side panel's Info for the song playing: no line of
  format and size under the album and year; **Go to Album** and **Go to Artist** a row of buttons (no Album info
  among them); then the boxes **Credits**, **The Song**, **The Album** - **Album Info** a small button under its rows,
  opening the album's info in the panel with **‹ Info** to come back - **Sound** and (an admin) **On the Server**.
  Select a song on an album page: its Info has no Go to album, and Sound is its Format, Size and Plays from.
- **736 The Mac's headings.** **Not done yet.** Each of Info's box titles is white and bold, larger than before, and
  reads at a glance against the rows. Inside Credits, **On This Song**, **Written By** and **Production** are white
  and bold, each but the first over a thin line, with room between the line and the head. The names and values are a
  shade softer than the headings. **Album Info** in the side panel looks the same - opened from The album's button,
  and for an album selected in a list: its box titles white and bold, its values that softer shade. An artist selected
  in a list looks as before (it has no box titles). An album page's **Properties** box, Edit album's boxes, an album
  page's own Album info (its **•••**, or a right-click) and Settings keep their small grey titles. Say whether the
  headings now stand out enough, or too much.
- **737 A hair higher.** **Not done yet.** On the phone, every list of rows under a small heading - Album info, the EQ
  page and its Presets, Edit album, and Settings' pages with a small heading (Manage, Debug with Artist images and
  Move albums, Server address, Sign in) - has its rows a hair higher under the heading than before, about 1.5 points:
  they now sit where the drawings put them. It's a small change, so look for nothing worse rather than for the change
  itself: no row too close to its heading, nothing clipped, nothing overlapping. Going from the EQ page to **Presets**
  and back, the headings don't shift. Groups with no heading - Account, Playback, This phone, Getting albums, and
  Settings' own first page - haven't moved, and nor has **Settings > Downloads**. (Info's own rows moved up more,
  about 5.6 points; 731 is where to see them.) The Mac's boxes haven't moved.
- **738 Both phones and the Mac.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): 730 to
  734, and 737. On the Mac: 732 to 736. With VoiceOver on (a phone): each group's heading is read as a heading, then
  its rows, each row its label and value as one; Go to album and Go to artist come right after the song's row. At the
  largest text size: each heading wraps rather than cutting off, and each value goes under its label as before.

#### The queue's covers (740-747)

James, 1 Dec: "I would like it if the album art would show up in the queue", then "maybe a little more space in queue
as well, its just a lot of info on the screen at the same time" (see [Queue](#queue)). Still app 0.13 (13), any
deadwax; none of this needs a setting. Play an album, then Add to Queue a song from each of two other albums, and open
the Queue.

- **740 Every row its cover.** **Not done yet.** The song playing's row and every row under it - the two songs you
  added, and the album's own under "Next from …" - has its song's cover at its left, the title in white over the
  artist and album in grey, the length at the right: the two added songs each their own cover, the album's rows all
  the same one (unless a song has art of its own). Under "Next from …" the grey line is the artist alone; the two
  added songs say their artist and album. Every row is the same height, the song playing's too, and taller than
  before. Scroll up into what you've played: the same rows, each with its cover and its artist and album. Say whether
  the queue now feels less crowded, or more.
- **741 Edit.** **Not done yet.** Tap **Edit**: every row keeps its cover, between the red minus and its title. Drag
  a row by its handle - its cover goes with it - and take one out with the minus: the rows close up smoothly. Tap a
  row out of Edit: it plays, as before.
- **742 A long queue, scrolled fast.** **Not done yet.** Shuffle your whole library (or scroll far up into what
  you've played, hundreds of rows), and flick the list fast up and down, then drag it slowly. It moves as smoothly as
  before the covers: no stutter, no jump, no row changing height as its cover lands. Covers fill in as rows come into
  view, each row its own song's - never one row's cover on another - and rows you scroll back to have theirs at once
  or almost. Say if the empty square lingers, or the list catches anywhere.
- **743 Offline.** **Not done yet.** Download an album, play it, Add to Queue a song you haven't downloaded, then turn
  on Airplane Mode (and WireGuard off) and open the Queue: the downloaded album's rows show its cover. The song not on
  the phone is dimmed, as before, with its cover if the queue showed it before, else the empty square. Nothing spins
  or waits.
- **744 VoiceOver.** **Not done yet.** With VoiceOver on, swipe through the Queue: each row reads exactly as before -
  "Roads, play now" (then its download, if any), a song you've played "…, play again", the song playing as it did,
  ending "heading" - never anything for a cover, and no stop on one. In Edit each row reads its title and its artist
  and album, with Move up, Move down and Remove among its actions.
- **745 The largest text size.** **Not done yet.** Settings > Accessibility > Display & Text Size > Larger Text, as
  large as it goes: each row grows taller with its words, the cover stays its size, at the left, in the middle of the
  row's height; the title and the artist and album each stay on one line, cut short at the end, and nothing runs
  into the length.
- **746 The Mac.** **Not done yet.** Open the side panel's Queue: each row has its cover, the title over the artist
  and album in grey - the artist alone under "Next from …" - then the length, taller than before (40 points), and no
  track numbers. The song playing's row, on the selection's ground, is as it was. **View > Row Size**: at Small and
  Medium the Queue's rows stay 40, at Large
  they're 52 with a bigger cover. **Edit**: the covers stay; drag a row and take one out. Scroll a long queue fast:
  smooth, as 742.
- **747 Both phones and the Mac.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): 740 to
  745. On the Mac: 746.

#### Title Case (750-758)

App Design, 2 Dec: both apps' headings, buttons and menu items in title case, the rest in sentence case (see [the
words, in title case](#the-words-in-title-case)). Still app 0.13 (13), any deadwax; none of this needs a setting, and the web app's words haven't changed. Only the
letters' case moves - no word is added, dropped or reworded - but a capital is wider than its small letter, so look
for anything that now cuts off or wraps where it didn't.

- **750 Headings, on the phone.** **Not done yet.** Each page's title: **Settings**, **Getting Albums**, **This
  Phone**, **Needs a Look**, **Library Care**, **Server Settings**, **Event Log**. Each group's heading: Info's **The
  Song**, **The Album**, **Sound** and (an admin) **On the Server**; Credits' "Credits · On This Song" (or "Credits · On
  the Album", "The Band in 1980"); an album's **Album Info** and its **The Release** and **On This Phone**; the EQ's
  **Your Presets** and **Other Outputs**; Search's **Top Results**. The Queue's heading over an album is "Next from" and
  the album's name exactly as it's tagged ("Next from Wilco (The Album)"); over anything else "Still to Play" - and
  under an album's heading each row's grey line is still the artist alone, where every row is that album's.
- **751 Buttons, on the phone.** **Not done yet.** **Add to My Library**, **Try Again**, **Choose a Source**, **Get the
  Album**, **Join This Download**, **Search Again**, **Pick the Best Source for Me**, **Delete Playlist**, **Save
  Changes**, **Make Admin**; a dialog's buttons (cancel a download: **Cancel Download** and **Keep It**); and a button's
  words while it works ("Saving…", "Marking It Fine…"). A button with a name in it keeps the name as typed: People's
  **Remove alex** and "Reset alex's Password", the EQ's **Use for** and your headphones' name exactly as the output
  has it. Album info's links are buttons too: **This Pressing on MusicBrainz**, **Every Pressing on MusicBrainz** -
  on the Mac as well. Server settings' **Revert to the Environment** keeps the value it brings back as it's set
  ("Revert to the Environment (http://navidrome:4533)", never "(Http://…)").
- **752 Menus and choices, on the phone.** **Not done yet.** A song's or album's **•••**: **Play Next**, **Add to a
  Playlist…**, **Go to Album**, **Go to Artist**. The Library's **•••**: **Show as List** (or Show as Grid) and its
  sorts (**Year, Newest First**, **Most Played**). The Queue's **Repeat** button: **Repeat**, **Repeat All**, **Repeat
  One**. A strip or a switch: **Studio Only | Everything** on an artist's page. And a row that reports a choice says the
  choice's name the same way: Settings > Downloads' **Download over** is **Wi-Fi Only** (or **Wi-Fi and Cellular**),
  Settings > Playback's Normalization **By Album** and an EQ filter's type.
- **753 What stays as it was.** **Not done yet.** A row's label ("Download over", "Plays from", "Now Playing opens
  as", "Written by" on the phone's Credits); a value in Info's facts, which says what happened to this song
  (Normalization's "Album volume matching, 3.6 dB quieter" or "Not this time - the album hasn't been measured yet",
  Gapless's "On"); a mark ("In your library", "Already in your library", "Other version");
  a search field's placeholder; a note, an error or an empty page ("Can't reach Navidrome"); a question ("Which artist
  is this?", "Delete this album?", "Discard changes?"); the download menu's line ("Downloaded with your library");
  Edit album > Release's "3 of 10 files would change…" link; and in Artist Images, a slot's heading titles its name
  but not the file beside it ("Square Image · artist.jpg on disk"), and In Their Folder Now's rows name their slot
  as a row's label ("Square image"). With VoiceOver on, every label and announcement is said
  as before - the Repeat menu reads "Repeat Off", VoiceOver still says "Repeat off" - nothing spelled out letter by
  letter.
- **754 The Mac.** **Not done yet.** The sidebar's rows (**All Albums**, **All Artists**, **Needs a Look**,
  **Library Care**, **Server Settings**, **Event Log**); every table's column headings (**Last Played**, **On This
  Mac**, **In Your Library**, **Against the Usual Tracklist**, People's **Last Signed In**); each box's title; the
  side panel's headings (**Selected Album**, **Selected Artist**) and tabs; Edit album's tabs (**Release | Tags |
  Artwork | Lyrics | Delete**) and the folder list's **All | Needs a Look**; Needs a look's **Marked Fine · 2** and its
  pop-up ("Every Issue · 3 Albums"); the EQ's **Find Your Headphones…** (or **Choose a Correction…**), which still
  leaves room for the correction's name beside it. Right-click a row: every item titled, as its **•••** has them.
- **755 What macOS and iOS draw themselves.** **Not done yet.** The Mac's menu bar: deadwax's own items titled -
  Controls > **Repeat Off**, **Repeat All**, **Repeat One**; View > **Row Size** > **Small**, **Medium**, **Large**;
  **Save Changes** on Server settings - beside Apple's own (the deadwax menu, Edit, Window, Help), which are title
  case already. On the phone, what iOS draws from the app's words: a page's title in the bar (**Getting Albums**,
  **Server Settings**), a toolbar's buttons (Requests' **Clear Done**, a playlist's **Edit** and **Done**), and a Back
  button that names the page before it ("‹ Getting Albums"); and iOS's own words - Cancel in a search field, Copy in
  a long press's menu, a share sheet - as they were. Say if anything of deadwax's beside them still reads in sentence
  case.
- **756 Nothing cut off.** **Not done yet.** At the standard text size and at the largest (Settings > Accessibility >
  Display & Text Size > Larger Text): the Library's top, Requests' filters, a card's buttons, Sources' chips, the
  EQ's pages, Settings' rows and their values, and Edit album's buttons - every word whole, nothing cut where it
  wasn't before, a button that wraps still easy to tap. On the Mac, make the window as narrow as it goes (880): the
  toolbars, the folder tabs, the pop-ups' faces and the columns' headings show their words or fold as before.
- **757 A name, as it was.** **Not done yet.** An album, a playlist, an artist or a person whose name is all small
  letters, or oddly capitalized ("dEUS", "alex", "late night"): every page title, heading and button that names them
  shows the name exactly as tagged or typed.
- **758 Both phones and the Mac.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): 750
  to 753, 755's phone part, 756 and 757. On the Mac: 753 to 757.

#### The queue's covers come sooner (760-767)

James, 2 Dec: "queue covers look good on both they're just a little slow to load" (see [Queue](#queue)). Still app
0.13 (13), any deadwax; none of this needs a setting. The covers of the song playing and the next 24 songs are now
fetched as the queue or the song playing changes, two at a time, so they're there before you open the Queue; and a
row shows a bigger copy of its cover the app already has, or one that arrives first, while its own comes.

- **760 Opened a moment later.** **Not done yet.** Play an album whose songs each show a different picture (or
  Shuffle your library), wait two or three seconds on Now Playing, then tap **Queue**: the song playing's row and
  the rows under it already have their covers as it opens - or all but the lowest one or two, which land a moment
  after. Say how it compares with before.
- **761 The song playing, and what you've played.** **Not done yet.** Start an album you haven't played today and
  open the Queue straight away: the song playing's row has its cover no later than the mini player does - at most an
  empty square for the moment before the first copy of it arrives, never longer. Let a few songs play, then open the
  Queue and scroll up: the songs you've just played have their covers at once. None of them looks soft or blurry
  while it waits.
- **762 A long queue, opened cold.** **Not done yet.** Quit deadwax (swipe it away in the app switcher), open it
  again, Shuffle your whole library and tap **Queue** at once, then scroll down slowly: the first rows fill in
  quickly, rows down to about the 25th have their covers by the time you reach them, and past that covers come in as
  their rows scroll into view, as before. Nothing stutters or jumps as covers land.
- **763 What's on screen first.** **Not done yet.** As 762, but as soon as the Queue opens, flick far down and stop:
  the rows you stopped at get their covers about as fast as rows did before this change - never left waiting behind
  the covers being fetched for the rows near the top.
- **764 A row tapped, and Next.** **Not done yet.** With a shuffled queue playing, open the Queue and tap a row
  further down: the rows now under it have their covers at once or almost. Put the Queue away, skip ahead with Next
  a few times and open it again: the same.
- **765 Offline.** **Not done yet.** Download an album and play it, turn on Airplane Mode (and WireGuard off) and
  open the Queue: the album's rows show its cover, and nothing spins or waits. Turn Airplane Mode off (and WireGuard
  on), Shuffle your whole library, wait a few seconds without opening the Queue, then turn Airplane Mode on again
  (and WireGuard off). Open the Queue and scroll down slowly: rows down to about the 25th have their covers; past
  that, empty squares - nothing is fetched while deadwax can't be reached. Pause, put the Queue away and tap **Next**
  five times. Turn Airplane Mode off (and WireGuard on), wait a few seconds, then open the Queue and scroll down
  slowly: rows down to about the 25th already have their covers as you reach them, rather than filling in as they
  come into view.
- **766 The Mac.** **Not done yet.** Open the side panel's Queue: 760, 761 and 762 on the Mac - the song playing's
  row (on the selection's ground) and the rows under it have their covers at once or nearly, at every **View > Row
  Size**.
- **767 Both phones and the Mac.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): 760
  to 765. On the Mac: 766.

#### One typeface, the rest (770-776)

James, 1 Dec: "why is the body text two different fonts?" - "Yes, one typeface" (see [Info](#info)). Info, Album
Info and the Mac album page's Properties had it first (734); this is every other list of facts. Still app 0.13 (13),
any deadwax; none of this needs a setting. "Fixed-width" is M PLUS 1 Code, the readout face; "the words' face" is
M PLUS 1, the face of the row's label.

- **770 Settings, on the phone.** **Not done yet.** On Settings' first page, **About**'s version ("0.13 (13)") and
  **Downloads**' size ("2.1 GB") are in the words' face, grey, as large as the row's own words - no longer smaller and
  fixed-width - and sit on the row's line; **This Phone**'s address ("192.168.1.20") is still fixed-width and smaller.
  Open **About**: **Version** and **App** are in the words' face, as large as their labels, as **Logins**' On or Off is
  (an admin sees Logins). Open **This Phone**: **Server**'s address is still fixed-width. Every row as tall as before.
  (700 named Downloads' row among the readouts beside words: its size isn't one any more.)
- **771 Settings, on the Mac.** **Not done yet.** In Settings' **This Mac** box, **Downloads** ("38 albums · 412
  songs · 11.4 GB") and **Free space** are in the words' face, the same size as **Gapless**'s On in the **Playback**
  box - a hair larger than before - and further down, **Server**'s address is still fixed-width. In the **About** box,
  **Version** and **App** are in that face and size too, as **Logins** is (an admin sees Logins): one face, one size.
  Every row as tall as before, nothing cut short.
- **772 Delete.** **Not done yet.** On the phone, open an album's **Edit**, then **Delete**: **Tracks** ("12 · 412
  MB") is in the words' face, as large as its label - as **In a library**'s words are, with logins on; **Folder** is
  still fixed-width, and so are the other files' names under "and 2 other files:", as before. On the Mac, Edit Album's
  **Delete** tab: in its grey box, the count ("12 tracks · 412 MB") and "and 2 other files:" are now in the words'
  face, at the same size as before, in the same colours; the files' names under them are still fixed-width, and so is
  the folder beside the cover. On macOS 26 the box is as tall as before; on an older macOS each of those two lines is
  a little taller (about 2.6 points). Don't delete anything: look, then close.
- **773 A track's every tag.** **Not done yet.** On the Mac, Edit Album's **Tags**, click a row, then **See a File's
  Every Tag…**: under **Tags**, **Audio**, **MusicBrainz** and **File**, every value is in the words' face at the
  size of **Artist**'s and **Album**'s - the numbers (**#**, **Disc**, **Date**, **Original date**, **BPM**,
  **Length**, **Bitrate**, **Sample rate**, **Bit depth**, **Size**), the codes (**Catalog #**, **Barcode**,
  **ISRC**) and every MusicBrainz id, each a little larger than before; each of those rows is a hair taller (about 0.7
  points), as tall as a row of words. Only **File name** is still fixed-width and smaller. Whether a long id fits on
  one line in that window or wraps hasn't been seen: say which, and that none is cut short. On the phone, Edit
  Album's **Tags**, a track's **›**: the same, its values as large as its words, File name alone fixed-width - and
  each MusicBrainz id is whole on two lines, never cut short with "…": its row is taller than before (about 8 to 13
  points, depending on the phone's width). An id may break anywhere on its line, even inside a group of letters;
  that's expected. The label stays level with the id's first line.
- **774 What stays fixed-width.** **Not done yet.** Open the EQ (on the phone **Settings > Playback > EQ**, on the
  Mac Settings' **Playback** box, **Open the EQ**) and turn **Advanced** on: with **Automatic** on, the **Preamp**
  row's value is still fixed-width and still ticks as you drag a band. If deadwax asks you to sign in again with the
  app open (a session that ended - after **Sign Out** the address is a box to type in instead), deadwax's address at
  the top is fixed-width; say if you never see it. The clocks under the scrubber, a track list's lengths and the
  Queue's lengths are fixed-width as before.
- **775 The largest text size.** **Not done yet.** On the phone, in iOS's Settings > Accessibility > Display & Text
  Size > Larger Text, as large as it goes: Settings > About's versions, Delete's Tracks and a track's values each
  wrap onto more lines beside their label, in their own column at the right, rather than cutting off - a row is taller
  only where its value now wraps - and the first page's About and Downloads values stay on their row's line, cut in
  the middle only if they must be.
- **776 Both phones and the Mac.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): 770,
  772's phone part, 773's phone part, 774 and 775. On the Mac: 771, 772's Mac part, 773's Mac part and 774.

#### The Library's pull plays a random album (780-792)

James, 27 Nov: "Also I think pulling down in library should pick a random album to play, not shuffle everything." (see
[A random album from the pull](#a-random-album-from-the-pull)). Still app 0.13 (13), any deadwax; the phone, on iOS 18
or later - the Mac keeps its shuffle pull (791). The band's words, and VoiceOver's Play a Random Album, are App
Design's, which James hasn't seen yet - say if any read wrong.

- **780 Yours.** **Not done yet.** On Albums, with Yours chosen, pull down slowly: a band opens above the first row
  with an album's cover, "Pull to play a random album", its name and "artist · year · N songs" under it. At the line
  the phone ticks and the words turn purple: "Release to play". Let go: that album plays from its first song, in
  order - the Queue shows its songs as its own page's Play would, not shuffled. Is it one of your albums? Does the
  band sit in the gap the pull opens, at your text size, and does the music start the moment you let go?
- **781 All.** **Not done yet.** Choose **All** and pull again: the album comes from all music, not only your library
  (pull a few times until it shows one that isn't yours).
- **782 Every page.** **Not done yet.** Swipe to Playlists, then Artists, and pull on each: the band, and the album it
  shows, play an album - never a playlist or an artist. With logins off (or on a person without a library of their
  own), the Songs page too.
- **783 A new pick each time.** **Not done yet.** Pull and play an album, then pull again (straight away, and again a
  few times): each time a different album, never the one playing and never the one just played. Right after a release,
  the band may say "Finding an album…" for a moment, without a tick - let go then and nothing plays, and the band
  shows nothing purple as the page settles. Pull past the line and push back up before letting go: nothing plays, and
  the next pull shows the same album. When a pick fails - open the Library just as WireGuard connects, or with deadwax
  stopped for a moment - the band says "Finding an album…", and the phone tries once more about five seconds later
  while the Library is on screen: if deadwax answers by then, an album shows by itself. If that try fails too, the
  band stays on "Finding an album…" until you start a pull or use ••• > Refresh, which try again at once (so does
  going to another tab and back, or the app coming back to the front).
- **784 Started some other way.** **Not done yet.** Note the album the band shows, push back without playing it, open
  that album and tap **Play**, then go back to the Library and pull: a different album - and not the album the pull
  played before it either.
- **785 Offline, with downloads.** **Not done yet.** Turn on Airplane Mode (and WireGuard off), open the Library and
  pull: only albums downloaded on this phone are shown, and the one released plays only its songs that are here.
- **786 Offline, with nothing downloaded.** **Not done yet.** As 785 on a phone (or as a person) with nothing
  downloaded: the band says "Nothing on this iPhone to play", with no cover, no tick, and nothing plays.
- **787 One album, and two.** **Not done yet.** Signed in as a person whose library holds one album, on Yours: the pull
  plays it - and pulled again while it plays, plays it again from its first song. Add a second album to their library:
  each pull plays the one not playing, turn and turn about. With no albums at all on Yours, the band says "No albums
  here to play" and nothing plays.
- **788 An album's and a playlist's pull.** **Not done yet.** Open an album and pull down on its page: the ring and
  "Pull to shuffle", "Release to shuffle" - the album plays shuffled, as before. The same on a playlist's page.
- **789 Shuffle in the •••.** **Not done yet.** On the Library, ••• > **Shuffle** still shuffles your whole library (on
  All, all music; offline, **Shuffle Downloads** the songs on the phone). On the Mac, the Library's toolbar
  **Shuffle** does too.
- **790 VoiceOver.** **Not done yet.** The action is set on each page's scrolling list, not on its rows, and whether
  VoiceOver hands it to the rows is what this check finds out. With VoiceOver on, on Albums, swipe to a row and swipe
  up or down through its actions: say whether **Play a Random Album** is among them - and if not, whether it's offered
  anywhere on the page (the list itself, a note, the count), or not at all. Where it is, double-tap it: an album plays
  from its first song, in order, as a release would - nothing new on the screen, and no new item in the •••. On
  Playlists, Artists (and Songs with logins off) the same. Offline with nothing downloaded, it says "Nothing on this
  iPhone to play" and plays nothing; on a side with no albums, "No albums here to play".
- **791 The Mac's pull, as it was.** **Not done yet.** On the Mac (macOS 15 or later), with logins off, open Songs in
  the Library and pull down on the trackpad, a good way past the top: the shuffle ring, "Pull to shuffle", the purple
  disc and "Release to shuffle" - let go and your library plays shuffled, as before. The same on Albums set to
  Downloaded. No band and no random album anywhere on the Mac.
- **792 Both phones.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): 780 to 788, and
  790.

#### Requests say what happened (800-808)

What a Requests row says of its source and of what happened (see [Requests](#requests)): its quality and size, who it
came from before, the time left, deadwax's message about a damaged copy, and the source Another Source would move it
to. Still app 0.13 (13), with deadwax 2.1.59 or later; both phones and the Mac. Start a download or two, and keep one
that needs attention with **Another Source** offered. The placement and the words are App Design's, which James hasn't
seen yet - say if any read wrong.

- **800 Quality and size.** **Not done yet.** On the phone, a downloading card's third line reads like "FLAC 16/44.1 ·
  318 MB" in the readout face, quiet - the quality as Choose a Source showed it on the card you picked, and a size
  close to the album's. The same on a waiting card, and on a card needing attention. A Done row is as it was.
- **801 The time left.** **Not done yet.** The line under a download's bar ends with its time left: "3 of 11 files ·
  244 KB/s · 6 min left". Watch it for a minute: does it count down about as the download comes, and say "under a
  minute left" near the end? Nothing while the line has no speed yet, nor once it says "adding to your library…", nor
  while it's "cancelling…", nor once it says "2 failed" (the peer refused some of its files - the Mac's Progress the
  same); none on a waiting card. At the largest text size the line wraps to a second line, never cut.
- **802 Who it came from before.** **Not done yet.** On a card needing attention, tap **Another Source**. Once it's
  coming from the new source, its card reads "Earlier: " and the source it left, under its quality and size - and
  "2nd try" is still in the line above.
- **803 The next source.** **Not done yet.** On a card needing attention with **Another Source** offered: between the
  red reason and the buttons, "Next: " with the source, its quality and its match, and under it, in grey, how it
  compares ("Same quality, songs and edition as …" or "A weaker match: …") - wrapped whole, in no colour of its own.
  Does it name the source **Another Source** then moves it to? Signed in as someone without **Get albums**: neither
  the buttons nor the next source.
- **804 A damaged copy.** **Not done yet.** When a download is refused as damaged (the event log says "The copy from …
  was damaged"): its card says deadwax's message under the cover and the words, across the card, in grey, word for
  word as the event log has it, and the source it was refused from in its earlier line without "(damaged: …)". One
  with no other source left needs attention with the message as its red reason line - said once, with no grey copy
  under it. One whose next sources wouldn't send it ("…, and the sources asked next wouldn't send it; asking the
  next.") the same: the whole message is its red line, once - not its first half in red with the whole of it in
  grey under it. If slskd itself can't be reached while it asks (the event log says "slskd couldn't be reached to ask
  the next source"), the card has no grey message: only the red "The copy from … was damaged (…)." line, the next
  source, and the buttons.
- **805 The Mac's rows.** **Not done yet.** On the Mac, a download's Progress reads "3 of 11 · 6 min left" (hold the
  pointer over it for "3 of 11 files · 6 min left"). A row with deadwax's message or a next source has a note under
  its cells, from the album's name to the end of the Speed column, wrapped whole: a click anywhere on the row, the
  note too, selects the whole row, and the stripe and the selection cover both. "Next: …" in white, " - " and how it
  compares in grey. A refused row whose message is why it stopped, or begins with it ("…, and the sources asked
  next wouldn't send it; asking the next."), has it in red in the note and nothing in Progress. Every other row is
  as tall as before.
- **806 The selected download's line.** **Not done yet.** Select a downloading row: above the status bar, "Dummy ·
  Portishead · from glassbeads · FLAC 16/44.1 · 318 MB" (the quality and size in the readout face), then which try and
  "Earlier: …" where it has them, wrapping in a narrow window rather than cut. A waiting and a refused row the same;
  a Done row, or none selected, and the line goes.
- **807 Help and VoiceOver.** **Not done yet.** On the Mac, hold the pointer over a row's album: its title, its
  quality and size, which try and who asked. With VoiceOver, a Mac row says its quality and size after who it's from,
  a download's time left after its files, and its note; a phone card says everything it shows, in the order drawn -
  the message once.
- **808 Both phones and the Mac.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): 800 to
  804, and 807's phone part. On the Mac: 805, 806 and 807's Mac part.

#### Play in one action (810-822)

The usability audit's "play in one action", as App Design answered it on 3 Dec (see [The Library](#the-library) and
[the Mac app](#the-mac-app)): an album played, or added to a playlist, from its menu without opening its page - and a
long press on the phone's albums, which "the iPhone gets no long press" had left out until now. Any deadwax; the
phone on iOS 18 or later, the Mac on macOS 15 or later.

- **810 The phone's long press.** **Not done yet.** In the Library, on Albums in Grid, touch and hold a cover: iOS's
  own menu, with the cover lifted - **Play** and **Shuffle** at the top, a line, then **Add to Queue**, **Add to a
  Playlist…**, the download items, **Pin**, **Album Info** (and **Edit Album** for an admin), as the album page's
  **•••** has them. Then the same on a row (Albums in List), on an album of an artist's page, and on an album in
  Search. Nothing else gets it: an artist's row, a playlist's, a song's - touch and hold one of each: no menu.
- **811 Play and Shuffle from the long press.** **Not done yet.** Touch and hold an album you haven't opened today and
  choose **Play**: it plays from its first song, in order - the Queue shows its songs as its page's Play would. Again
  with **Shuffle**: the same songs, shuffled. Does the music start the moment you tap?
- **812 Loading, then the songs - the open menu.** **Not done yet.** With a fresh start of the app (so nothing is
  kept), touch and hold an album that isn't downloaded and keep holding: say what the menu shows as it opens -
  **Loading** under a dimmed Play and Shuffle, or the album's items already. If it opened on Loading, keep it open a
  few seconds: does it change by itself to the album's items, with Play and Shuffle lit (the app can't tell whether
  iOS redraws an open menu - this is the check that says)? If it stays on Loading, let go, then touch and hold it again:
  the items now. A downloaded album: its items at once, even in Airplane Mode.
- **813 A tap still opens, the scroll still scrolls.** **Not done yet.** Tap covers and rows quickly in the Library,
  on an artist's page and in Search: each opens its album, as before, with no menu and no delay. Scroll the Library
  fast and slowly, starting on a cover: it scrolls as before, and no menu comes up. Pull down on the Library: the
  random album band, as before (780). Touch and hold, then drag away before the menu opens: nothing opens and nothing
  plays.
- **814 Add to a Playlist… from the long press.** **Not done yet.** Touch and hold an album > **Add to a Playlist…**:
  the sheet of your playlists, as the album's •••'s opens it - add it to one, and the app says so.
- **815 Offline.** **Not done yet.** In Airplane Mode (WireGuard off), touch and hold a downloaded album: Play and
  Shuffle play only its songs on this phone. A partly downloaded one: only the songs that are here, in the album's
  order.
- **816 The Mac's right-click: Play and Shuffle first.** **Not done yet.** On the Mac, right-click an album in each
  place: the Library's Albums in Grid and in List, an artist's page (an album of yours), Search, and Settings >
  Downloaded. Each menu starts with **Play** and **Shuffle**, then a line, then the items as before. Right-click at
  once on an album you haven't hovered: Play and Shuffle dimmed over **Loading** - right-click again after a moment:
  both lit, and each plays the album (Play from its first song, Shuffle shuffled). Open an album's page and right-click
  the top of it, and open its **•••**: neither has Play or Shuffle.
- **817 The cover's play button.** **Not done yet.** On the Mac's Albums in Grid, hold the pointer over a cover: a
  small square **▶** at the cover's bottom-left, 6 points in, purple on the page's dark ground. Is it legible over a
  light cover and a dark one? Move straight onto it and click at once: dimmed, nothing happens (the album doesn't open
  either). Wait a moment, then click it: the album plays from its first song, the page stays where it is. Click the
  cover anywhere else: it opens full size (845) - click the album's name under it: the album opens. Move the pointer
  off: the button goes. In List: no button. (VoiceOver: 821.)
- **818 Add to a Playlist as a submenu.** **Not done yet.** On the Mac, right-click an album, a song and a playlist:
  **Add to a Playlist** opens a submenu of your playlists (the one changed last first), a line, **New Playlist…**.
  Choose a playlist the songs aren't in: they're added, and the app says so, with no sheet. Choose one they're all in
  already: the sheet opens on "...are all in Late night already." - **Add Them Again** adds them, **Cancel** goes
  back to your playlists. Choose **New Playlist…**: the sheet, with the name's field open. The album's toolbar's
  **Add to a Playlist…**, the player bar's and every **•••**'s still open the sheet.
- **819 The sidebar's playlists.** **Not done yet.** On the Mac, right-click a playlist in the sidebar: its page's
  menu - the same as right-clicking its row on Playlists - with **Add to a Playlist** a submenu there too.
- **820 Busy, and not yet listed.** **Not done yet.** On the Mac, choose a playlist in a right-click's submenu and at
  once right-click again: while that add is on its way every playlist in the submenu, and New Playlist…, is dimmed.
  Right after signing in as someone else, right-click a song at once: the submenu says **Loading** until their
  playlists have come - right-click again. Quit the app, open it with deadwax out of reach (Wi-Fi off), then bring
  deadwax back: a moment after the banner goes, right-click a song - the submenu lists your playlists, not Loading.
- **821 VoiceOver on a cover.** **Not done yet.** On the Mac, turn VoiceOver on (⌘F5) and move to an album in the
  Library's Albums in Grid you haven't hovered. Open its actions (VO-⌘-Space): **Play** and **Shuffle** are there at
  once, before anything has come. If you choose **Play** before its songs have come, VoiceOver says "Loading" and
  nothing plays. Wait a moment and choose **Play** again: the album plays from its first song. **Shuffle** the same way, shuffled. The play
  button on the cover is never read on its own.
- **822 Both phones and the Mac.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): 810 to
  815. On the Mac: 816 to 821.

#### The Mac's queue without Edit (823-832)

The usability audit's "the queue without Edit", as App Design answered it on 3 Dec (see [Queue](#queue)): on the Mac
the side panel's Queue has no **Edit** or **Done** any more, and its songs work like a row of the Mac's other lists.
**This changes what a click does there.** The phone's Queue is not changed. Any deadwax; the Mac on macOS 15 or later.
Have an album playing with two or three songs added (Add to Queue), and a few songs played before it. Open the panel's
Queue (View > Queue).

- **823 A click selects - it doesn't play any more.** **Not done yet.** **Until now a single click on a song in the
  Mac's Queue played it. Now it doesn't.** Click once on a song under Playing Next: the music you were hearing goes on
  as it was, and the row lights in the same purple as a selected row in the Library's List - its title and its grey
  line turn light on it. Click another song: that one is lit instead, never two. Click a song you've played (above the
  song playing): it's lit the same way, and still nothing plays. Click the song playing: nothing happens. Say if a
  single click ever starts a song. The song playing's row is purple too, as it always was: is the lit song easy to
  tell from it? Say if not.
- **824 A double-click, or Return, plays it.** **Not done yet.** Double-click a song under Playing Next: it plays from
  its start, at once, and once - it doesn't start, then start again. Previous plays the songs it skipped, as a tap does
  on the phone. Click a song in the album's list and press Return: it plays. Double-click a song you've played: it
  plays again from there, as tapping it does on the phone, and the rows under it come back as songs to come.
- **825 The arrow keys.** **Not done yet.** Click a song, then press ↓ and ↑: the lit row moves one song at a time,
  across the song playing (which is never lit), and the list scrolls to keep it in view. Home or ⌘↑ goes to the top
  (the oldest song you've played that's loaded), End or ⌘↓ to the last song. Double-click a song to play it, then
  press ↓ straight away: the first song to come is lit; press ↑ instead: the song just before the one playing. Now
  click a song in the Library's List and press ↓: the Library's selection moves, not the Queue's. While the Queue has
  the keyboard, Space still pauses and plays, and ⌘→ and ⌘← still skip. If the keys do nothing at all, say so -
  that's worth knowing.
- **826 Delete.** **Not done yet.** Keep the pointer over the Queue's songs throughout, unless a step says otherwise.
  Click a song under Playing Next and press Delete (⌫): it's gone at once, with no question, and the next song is lit.
  Press Delete again: that one goes too, and so on - when the last song of the list goes, the new last song is lit,
  and the lit row never lands on the song playing. Try ⌦ (fn-⌫): the same. With a song you've played lit, Delete
  does nothing; with nothing lit (just after a double-click), nothing. ⌘⌫ (or ⇧, ⌥ or ⌃ with ⌫) doesn't take a song
  out. Now the pointer: click a song under Playing Next, move the pointer onto the Albums grid without clicking and
  press ⌫: nothing is taken out of the Queue. Move the pointer back over the Queue's songs and press ⌫: the lit song
  goes. Click another song in the Queue, then click an album tile in the grid and press ⌫: nothing is taken out.
  Last, with four songs under Playing Next, wait for the last few seconds of the song playing, click the second and
  press ⌫ three times quickly: the second, third and fourth go, each once - none comes back, and the lit row doesn't
  jump back and forth - and the first plays next as normal. Is taking a song out with Delete too easy to do by
  mistake? Say if it ever took one you didn't mean. If Delete does nothing at all, even with the pointer over the
  Queue, say so - that's worth knowing.
- **827 Right-click Remove.** **Not done yet.** Right-click a song under Playing Next, and one in the album's list: a
  menu with one item, **Remove** - choose it: the song's gone at once, no question. Right-click a song you've played,
  and the song playing: no menu at all. Right-click a song that isn't lit while another is: it's removed and the lit
  one stays lit.
- **828 Drag to move - the app can't tell if this works.** **Not done yet.** On the trackpad, press on a song under
  Playing Next and drag it up or down (and with a mouse, if you have one): does it lift and move, staying within
  Playing Next, and stay where you let go - the Queue then playing in that order? The same in the album's list. There's
  no handle to drag by: if the row won't move at all, or the list scrolls instead, say so - App Design then decides on a
  handle. A song you've played, and the song playing, don't drag.
- **829 No Edit, and Escape.** **Not done yet.** The Queue's top row: **Shuffle**, **Repeat** (and **Autoplay**, with a
  Last.fm key) at the left, **History** and **Clear** at the right - no **Edit** or **Done**. With Autoplay on and
  Repeat set to Repeat One, History and Clear still fit on the row (they used to fold into a **•••** beside Done).
  Press Escape with a song lit: the panel goes away at once, as from any tab. With the cursor in the Library's Find,
  Escape belongs to the field, as before.
- **830 Offline.** **Not done yet.** With Wi-Fi off, a song that isn't downloaded on this Mac is dimmed. Click it: is it
  lit (selected)? Say if it isn't - the arrow keys reach it either way. Double-click it or press Return: nothing plays.
  Delete (with the pointer over the Queue) and Remove still take it out, and a drag still moves it (if 828 drags at
  all).
- **831 VoiceOver.** **Not done yet.** Turn VoiceOver on (⌘F5) and move through the Queue. A song to come reads
  "{title}, play now", a song you've played "{title}, play again", the lit one as selected. Open a song to come's
  actions (VO-⌘-Space): "Move {title} up" (not on the first of its group), "Move {title} down" (not on the last) and
  "Remove {title}", as in Edit before; Remove takes it out and VoiceOver says "{title} removed" and moves to the next
  song (to **Shuffle** when none is left). VO-Space on a song plays it. Then with Wi-Fi off: a song that isn't
  downloaded on this Mac is read as dimmed, and its actions still have Move up, Move down and Remove - Remove takes it
  out. Say if it isn't read as dimmed, or if its actions are gone.
- **832 Both phones and the Mac.** **Not done yet.** On the Mac: 823 to 831. On Green Anole, then on Ethan's phone (or
  "not done yet"): the phone's Queue is exactly as it was - a tap plays a song, **Edit** at the top gives each row its
  handle and red minus, **Done** ends it, and nothing is selected by a tap.

#### The Mac editor's foot (833-844)

The Mac's Edit album, its Release tab and its foot, as App Design answered them on 3 Dec (see [The Mac
app](#the-mac-app), "Release, on the Mac"). The phone's Edit album is not changed. Any deadwax, except 840-842: those
need deadwax 2.1.70 or later. The Mac on macOS 15 or later, with an account that has Edit albums (and Look after the
library, for 840-842). Open Settings > Manage > Edit an Album and pick an album matched to a pressing.

- **833 Problems in the foot.** **Not done yet.** In Release, choose a pressing with a different number of tracks
  from the folder's. Without scrolling, the foot's line says "1 problem - see What Apply Does" (or "2 problems…") in
  amber, with a small **Show** after it, and Revert and Apply still on one row. Click **Show**: the tab scrolls to
  What Apply Does, and every problem is there in full ("this release has 12 tracks but the folder has 11 - check it's
  the right edition"); the number in the foot is the number of problems listed there. Then, with the window 1280 wide
  and the side panel open (the editor at its narrowest), do the same in Needs a look: the foot stays the height it was
  before, the line on one line - cut short with "…" if it has to be, its whole words on the pointer - and Show beside
  it only if both fit. Say if the foot ever grows a row because of what the line says, or if Show is ever cut.
- **834 A failure in the foot.** **Not done yet.** Stop deadwax on the server (Wi-Fi stays on), then change the Year
  straight away: the foot says "Working out what Apply would do…", then that the changes couldn't be worked out, in
  red. (With Wi-Fi off the app knows deadwax is out of reach and never tries, so the foot keeps the tab's own line -
  that's right too.) Start deadwax again; if you can make an Apply fail (or "not done yet"): its error is in the foot,
  in red. In Needs a look, the same: a long error stays on one line, cut short, and the foot doesn't grow.
- **835 The result in the foot.** **Not done yet.** Apply a harmless change (the Edition, say): the foot says what was
  done in green, with Revert and Apply beside it. An Apply that ended with problems says "1 problem - see What Apply
  Does" in amber instead - never green. If What Apply Does, worked out again after it, finds the same problem, it is
  listed once and counted once. In Needs a look, the same, with **Next Album** in Apply's place.
- **836 The list is capped.** **Not done yet.** Search an album with many releases: five show, then **Show 7 More
  Releases** (however many are left) in a row of its own. Click it: every one shows, and there's no Show Fewer. Choose
  one past the fifth, then search again: the list is five again, and the folder's own pressing (marked Current) and
  the one you chose still show, wherever they are in the list. A search with exactly six shows all six, with no button.
- **837 The changes are open.** **Not done yet.** Choose a pressing: What Apply Does lists each tag once without a
  click - "date 1980 → 2003" where every file changes the same way, "date 1980 → 2003 on 3 files" where only some
  files change and all the same way, "title on 11 files" where they differ, a MusicBrainz id by its name alone. **Show
  Every Change** adds each file's list under it. Open another album: the list is as it first was, each file's changes
  shut.
- **838 Richer pressing rows.** **Not done yet.** Each pressing has a small square cover (or the empty face), its
  title, its facts, and a third line with its label and barcode where MusicBrainz has them - and, for a set, the tracks
  on each disc ("3 + 3 + 3 + 2"); a one-disc pressing has no count there, only the one at the right. Every row is the
  same height, an empty third line included. Rest the pointer on one: its status, full date, packaging and any disc
  titles are in the words that appear.
- **839 Your files beside the tracks.** **Not done yet.** Choose a pressing: **Tracks**, under Pressing, says "Reading
  your files…" for a moment, then "11 tracks · 11 files · all within 2 s" - or "… · 2 differ" with only those lines:
  a file 3 s or more longer or shorter than its track in amber with its seconds ("+4 s"). **Show All Tracks** opens
  every track beside its file and both lengths. A pressing with a track you don't have shows it as **No file**; a
  folder with an extra file shows it as **No track**. Choose a pressing MusicBrainz has no track lengths for: the line
  says "lengths unknown", never "all within 2 s", and Show All Tracks has a dash for each length ("3 lengths unknown"
  when only some are missing). Apply: Tracks says "Reading your files…" again until they've been read again - never
  the verdict from before. Open another album: Tracks is short again. After Apply in Needs a Look, Next Album may
  stay dimmed a moment longer than before while your files are read again. Say if it ever stays dimmed. Then, in
  Needs a look, on Artwork of an album with no cover, click **Get Cover** and stop deadwax on the server while it's
  still getting it (or "not done yet" if it's too quick to catch): ‹, Skip and Next Album stay dimmed, and over the
  tabs - on Artwork itself, not only on Release - the editor says why, with **Look Again**. Say if the steps are ever
  dimmed with nothing over the tabs saying why. Whenever Tracks says your files couldn't be read, Release has one
  **Look Again** - Tracks' own, or the one over the tabs - never two; the same on Tags, and on Delete, which says it
  in words with the Look Again over the tabs (its own Look Again is only for "Couldn't read that folder."). If that
  folder's read and the library's both fail at once, Delete shows two Look Agains, one for each read - that's meant.
- **840 Fine for one issue (deadwax 2.1.70 or later).** **Not done yet.** An album with two issues (Needs a Look at
  the top of Release): each issue has **It's Fine** at the end of its line. Click one: it reads as marked fine ("Marked
  fine: …"), the other stays, and the album stays in Needs a look. If the album was New, it no longer is. With one
  issue left there's no It's Fine on its line - only **It's Fine as It Is** under them (in Needs a look, the foot's).
- **841 An earlier mark is kept (deadwax 2.1.70 or later).** **Not done yet.** Then mark the other issue fine (with
  It's Fine as It Is): both read as marked fine, the album leaves Needs a look, and it doesn't come back after ⌘R.
- **842 The whole album's Fine (deadwax 2.1.70 or later).** **Not done yet.** On another album with two issues, **It's
  Fine as It Is** (Release's Needs a Look box, or the foot in Needs a look): both are marked, the album leaves, and
  **Ask About It Again** brings both back.
- **843 VoiceOver.** **Not done yet.** Turn VoiceOver on (⌘F5). The foot's line is read; Show reads "Show the problems
  in What Apply does". Each pressing row is read whole - title, facts, label, barcode, status, date, packaging. Each
  It's Fine says its issue: "Mark Not matched to MusicBrainz fine". Tracks' lines read their cells in order.
- **844 Both phones and the Mac.** **Not done yet.** On the Mac: 833 to 843. On Green Anole, then on Ethan's phone (or
  "not done yet"): Edit album is exactly as it was - every pressing listed, no Tracks, no It's Fine on an issue's
  line, What Apply Does' Show Every Change as before.

#### Every cover on the Mac opens full size (845-860)

Until now a click on an album's cover in the Grid opened the album. Now it shows the cover; double-click the name to
open the album (a single click lights it, since the pointer's checks, 960-966).

The usability audit's "every cover opens full size", as App Design answered it on 3 Dec (see [the Mac
app](#the-mac-app), Every cover opens full size): a click on any album's cover on the Mac shows it in one zoomable
viewer, and **a click on a list's thumbnail no longer selects its row**. Any deadwax (the Cover Art Archive's
originals need 2.1.72 or later: before it their covers stay at "1200 × 1200 · Preview"); the Mac on macOS 15 or later.

- **845 The Grid's covers.** **Not done yet.** In the Library's Albums, in Grid, click a cover. It fills the window
  on black, with ✕ at the top right. Close it, then double-click the album's name under the cover: the album opens (a
  single click lights it, since 961). Hold
  the pointer over a cover, wait, then click the ▶: the album plays and no cover opens. Right-click the cover: the
  album's menu, as before.
- **846 The viewer.** **Not done yet.** With a cover open:
  - a double-click zooms in about that point, and another goes back;
  - a pinch on the trackpad zooms, and a drag moves it while zoomed;
  - at rest, a drag down closes it;
  - ✕ closes it;
  - with the side panel open, Escape closes the cover first and the panel stays;
  - Space plays and pauses the song beneath, and doesn't move the cover.
- **847 Full size, and preview.** **Not done yet.** Open a cover you know is large: the line at the bottom says its
  own pixels (say "3000 × 3000"). While the picture is still coming, no line. Say if the line is hard to read, or sits
  on the cover.
  - In Search, open the cover of an album you don't have, then Get's cover of one: at once "1200 × 1200 · Preview";
    wait - it can take up to a minute - and the original goes over it, its line its own size with no Preview (or stays
    "1200 × 1200" with no Preview if that's all the Archive has). **If it stays on "Preview"**, say which album, and
    roughly how long you waited.
  - Open one, then close it within a few seconds, and open it again: it starts again, and nothing is stuck.
- **848 List thumbnails, smallest.** **Not done yet.** View > Row Size > Small. In Albums, in List, click a row's
  20-point cover: the cover opens, and **the row is not selected - a click on the thumbnail no longer selects the
  row**. Click the name: selected, as before. Double-click the name: the album opens. Double-click a thumbnail: the
  cover opens and the album does not open behind it - say if it ever does. Click a thumbnail in a list nothing has
  been clicked in yet, close the viewer, then press ↓: does the selection move? Say if it doesn't.
- **849 Search.** **Not done yet.** Click a result's cover (an album you have, and one you don't): the cover opens.
  **The row is not selected - a click on the thumbnail no longer selects it.** Click the title: selected;
  double-click: as before. Double-click a result's thumbnail: the cover opens, and nothing opens or plays behind it -
  say if it ever does. An artist's round picture: see 864 - yours opens; a MusicBrainz artist's person mark selects.
- **850 Requests.** **Not done yet.** Click a row's cover: it opens. **The row is not selected - a click on the
  thumbnail no longer selects it.** Double-click a row's thumbnail: the cover opens, and nothing opens or plays
  behind it - say if it ever does. A row whose cover hasn't come (an empty face): a click selects, as before.
- **851 The queue.** **Not done yet.** In the side panel's Queue, click the playing song's cover: it opens. Click a
  coming song's cover: it opens. **The row is not selected - a click on the thumbnail no longer selects it** - and a
  double-click on the thumbnail doesn't play it. Click its title: selected; double-click: plays. With Wi-Fi off, a
  dimmed song (one not on this Mac): **a click on its cover opens it**. The row stays dimmed: a double-click on its
  title doesn't play it, a click on the title still selects it, and right-click still offers Move and Remove. With
  VoiceOver (⌘F5), the dimmed row's actions (VO-⌘-Space) still have **Show Cover Full Screen**, which opens it.
- **852 Artists and the other lists.** **Not done yet.** On an artist page, click a cover in Top Songs, Most Played
  and the albums: each opens. **None of those rows is selected or played - a click on the thumbnail no longer selects
  the row.** The same on an artist's Top Songs page, an artist you don't have, All Songs, Settings > Downloads and
  Downloaded: the cover opens, and **a click on the thumbnail no longer opens, plays or selects the row** - the words
  still do, as before.
- **853 The album page, Get and Info.** **Not done yet.** Click the album page's cover, Get's cover (an album you
  don't have) and the side panel Info's cover: each opens.
- **854 Album Info.** **Not done yet.** Right-click an album > Album Info, then click its cover. Say what you see:
  does the cover fill Album Info's own window, or the whole window? Is it all right? Close it: Album Info is still
  there.
- **855 The editor's covers.** **Not done yet.** Settings > Edit an Album, an album:
  - the header's cover opens the folder's own picture - its line says its own size (500 × 500 if it was filed at
    COVER_ART_SIZE's 500);
  - on Release, the Cover box's **In the folder** opens the same picture, at its own size;
  - on Release, with a pressing chosen (or the album matched to one), the Cover box's second cover (**This
    pressing**) opens the pressing's front: "1200 × 1200 · Preview" at once, then the original over it, its own size,
    when deadwax has it (up to a minute; deadwax 2.1.72 or later). With no pressing to show, the empty square there
    does nothing;
  - on Delete, its cover opens.
- **856 The pressings' covers.** **Not done yet.** On Release, **Find Releases** (or the pressings already listed):
  - click a pressing row's small cover: it opens, as This pressing's does - and **the pressing is not chosen: a click
    on the cover no longer chooses it**. Close it, then click the row's title: chosen, as before;
  - a pressing whose cover the Archive hasn't got (an empty square): a click on it chooses the pressing, as before;
  - while Apply runs no pressing can be chosen, but a cover shown still opens (say if it doesn't);
  - with VoiceOver, each row is still read whole, as 843 says, and its actions (VO-⌘-Space) have **Show Cover Full
    Screen**, which opens it. The Cover box's two covers are each a button, its caption first: "In the folder, cover
    of Dummy - show full screen" and "This pressing, cover of Dummy - show full screen". In the viewer either is
    "Cover of Dummy, by Portishead", as any cover.
- **857 Artwork, CD art, Tags, and the lists.** **Not done yet.**
  - On Artwork, click the cover, then a CD art picture: each opens in the zoomable viewer. A single click on the
    picture no longer closes it; ✕ or Escape does.
  - On Tags, open a file's every tag and click a picture in it: the same, and the sheet is still there after.
  - On Artwork, **Compare with This Pressing…**: each cover opens (say how it looks, as 854), and Compare covers is
    still there after.
  - In the editor's folder list and in Needs a Look, click a row's cover: it opens, and **the album isn't opened in
    the editor - a click on the thumbnail no longer selects the row**.
- **858 Empty and loading.** **Not done yet.** A cover opens only while it shows a picture; an empty face (the plain
  square) does what a click did before.
  - An album with no cover of its own isn't an empty face: it shows Navidrome's placeholder picture, and a click on
    it opens that, like any cover.
  - A cover still loading (scroll quickly through a large Library in Grid, then click a face before its cover
    comes): in Grid the tile is lit (since 961 - it opened the album before); in List the row is selected.
  - With Wi-Fi off, so deadwax can't be reached, a cover this Mac has never kept stays an empty face: the same - a
    tile is lit, a row is selected. A cover it has kept still shows, and opens.
  - In Search or Requests, an album you don't have whose pressing has no front at the Cover Art Archive: an empty
    face, and a click selects the row, as before.
  - With Wi-Fi off, Downloaded's Grid: a dimmed album's cover, if it shows, opens; its name opens nothing, as before.
- **859 VoiceOver.** **Not done yet.** Turn VoiceOver on (⌘F5).
  - A Grid tile is two stops: "Cover of Dummy - show full screen", and the album, whose actions still have Play and
    Shuffle. Say which comes first.
  - A list row reads as before, and its actions (VO-⌘-Space) have **Show Cover Full Screen**.
  - The album page's cover: "Cover of Dummy - show full screen, button".
  - Edit album's Artwork, a CD art picture: "disc1.jpg - see it full size", as before; once the picture shows, a
    button, and its actions have **Show Cover Full Screen**. On Tags, a picture in a file's every tag: "Front cover -
    see it full size", the same. **Each row is read whole while its picture loads and after it fails**: its words as
    before, not yet a button, no Show Cover Full Screen - never skipped. Move to a row as the tab opens to catch one
    loading, and say if a row is ever skipped or silent.
  - In the viewer: "Cover of Dummy, by Portishead", swipe up and down to zoom, the escape gesture closes.
- **860 Both phones and the Mac.** **Not done yet.** On the Mac: 845 to 859. On Green Anole, then on Ethan's phone (or
  "not done yet"):
  - a tile's tap still opens the album;
  - a row's tap is as it was;
  - Now Playing's cover opens as before, with no size line;
  - Edit album's Artwork cover opens the fitted picture that a tap closes, as before.

#### Artist pictures open full size too (861-868)

Until now a click on an artist's picture in the Artists Grid opened the artist. Now it shows the picture;
double-click the name to open the artist (a single click lights them, since the pointer's checks, 960-966).

James's "Yes, artists too" (3 Dec): an artist's picture on the Mac opens full size in the same viewer as a cover, the
same way - see [the Mac app](#the-mac-app), Every cover opens full size. The Mac on macOS 15 or later, any deadwax.

- **861 The Artists Grid.** **Not done yet.** In the Library's Artists, in Grid, click an artist's picture. It fills
  the window on black, with ✕ at the top right. Close it, then double-click the artist's name under the picture: their
  page opens (a single click lights them, since 963). Click just beside the circle, inside the tile: they're lit. Right-click the picture: Pin or Unpin, as
  before. A picture opens only while it shows one; an empty circle does what a click did before:
  - an artist Navidrome has no picture for shows Navidrome's placeholder in its place, and a click opens that, like
    any picture;
  - a picture still loading (scroll quickly, then click an empty circle): they're lit (since 963 - it opened their
    page before);
  - with Wi-Fi off, so deadwax can't be reached, a picture this Mac has never kept stays an empty circle: a click
    lights them. A picture it has kept still shows, and opens.
- **862 The Artists list.** **Not done yet.** In Artists, in List, click a row's picture: it opens. **The row is not
  selected - a click on the picture no longer selects it.** Click the name: selected; double-click: their page. View >
  Row Size > Small, then Large: the picture still opens, and a click just beside it (in the row) selects.
- **863 An artist's page and the side panel.** **Not done yet.** On an artist's page, click their picture at the top:
  it opens. If you look after the library, save a new square in Artist Images…, then click the picture again: the new
  one opens. Select an artist in Artists with the side panel's Info showing, and click their picture there: it opens,
  and **Go to artist** still goes to their page.
- **864 Search and Similar Artists.** **Not done yet.** In Search, an artist of yours: click their picture in the row -
  it opens, and the row isn't selected. An artist you don't have (from MusicBrainz, the person mark): a click selects,
  as before. On an artist's page, Similar Artists: click the picture of one of yours - it opens; click their name -
  their page. One you don't have (the person mark): a click opens their MusicBrainz page, as before. **See All**'s
  tiles: the same.
- **865 Full size.** **Not done yet.** Open an artist's picture: the line at the bottom says its own pixels, with no
  "· Preview". Say the size you see for two or three artists - it says how large the pictures Navidrome has are. An
  artist you don't have, from Search: their page shows the person mark, and a click on it does nothing.
- **866 VoiceOver.** **Not done yet.** Turn VoiceOver on (⌘F5).
  - An Artists Grid tile is two stops: "Picture of Portishead - show full screen", and the artist. Say which comes
    first. Similar Artists' tiles: the same.
  - An Artists list row, Search's artist row and the side panel's artist: their actions (VO-⌘-Space) have **Show
    Picture Full Screen**.
  - An artist page's picture: "Picture of Portishead - show full screen, button".
  - In the viewer: "Picture of Portishead". Zoom in (swipe up), then scroll with three fingers: it says where, as
    "Showing the top left of the picture" - never "of the cover".
- **867 A question: Artist Images….** **Not done yet.** On an artist's page, the toolbar's **Artist Images…**: a
  click on one of its pictures still chooses it, and nothing opens full size. Say whether you'd want its pictures to
  open full size too - and if so, how you'd then choose one.
- **868 Both phones and the Mac.** **Not done yet.** On the Mac: 861 to 867. On Green Anole, then on Ethan's phone
  (or "not done yet"):
  - an artist's tile and row open the artist, as before;
  - an artist page's picture does nothing new;
  - Similar Artists' tiles open the artist, as before.

#### The Mac editor's keys (869-881)

Until now a click on a row of Tags selected it, and only its checkbox ticked it. Now a click anywhere on the row ticks
it.

Edit album on the Mac by mouse and keyboard, as App Design answered it on 3 Dec, with James's "Yes, step albums" - see
[The Mac app](#the-mac-app), Managing on a big screen. The phone's Edit album is not changed. The Mac on macOS 15 or
later, any deadwax, with an account that has Edit albums and Look after the library. Have an album with eight tracks
or more whose tags you don't mind changing and changing back, one of two discs, a folder with no tags, and four albums
in Needs a look.

- **869 A click ticks.** **Not done yet.** Settings > Manage > Edit an Album, the album, Tags. Under the tracks:
  "Tick tracks to edit only those." Click track 3 - on its title, its length, its box, anywhere on the row: it's ticked,
  drawn as a selected row is, and the box beside the tracks says **Edit 1 Track**. Click it again: unticked, with only
  an edge round it - the row you last clicked. ⌘-click track 4: ticked, as a click does. ↑ and ↓ move the edge and tick
  nothing.
- **870 Shift-click.** **Not done yet.** With none ticked, click track 2, then ⇧-click track 6: 2 to 6 are ticked.
  **Select All**, then **Deselect All**; click track 6, click track 2, then ⇧-click track 6: still 2 to 6, and 6 stays
  ticked. Click track 4 (it unticks), then ⇧-click track 1: 1 to 4 are unticked, 5 and 6 as they were. **Select All**,
  **Deselect All**, then ⇧-click track 6: 6 alone is ticked - Select All and Deselect All start afresh, so the
  ⇧-click after them is a plain click. On the album of two discs, click a track, then ⇧-click across a disc's heading:
  the rows on both sides of it are ticked. Say whether each felt as a Mac list's ⇧-click does.
- **871 One question for a run.** **Not done yet.** With none ticked, click track 2, change Genre, then ⇧-click track
  6: **Discard changes?** is asked once. **Keep Editing**: only 2 is ticked, your Genre still there. Click track 5:
  asked again - **Keep Editing**, and 5 stays unticked. ⇧-click track 8: asked once more, and **Discard**: 2 to 8 are
  ticked - the run from 2, the last click you kept, not from 5 - the fields at what those tracks share.
- **872 Select All.** **Not done yet.** Beside **See a File's Every Tag…**: **Select All**. Click it - every track is
  ticked, the box says **Edit 10 Tracks** (your count), and the button says **Deselect All**; click that - none. With
  something typed, either asks **Discard changes?** first. Make the window narrow: the line moves over the two
  buttons, nothing cut off.
- **873 Return and a double-click.** **Not done yet.** Click a row and press Return: everything in its file opens;
  Escape closes it. **See a File's Every Tag…** opens the same row. Double-click a row: nothing opens - say whether the
  row ends ticked or not (each click turns it over).
- **874 Space.** **Not done yet.** With music playing, press Space in Tags: it pauses, and again plays - it never
  ticks. In a field, Space types a space.
- **875 ⌘S applies.** **Not done yet.** On Release, choose a pressing: File's item reads **Apply** ⌘S; press ⌘S and
  it applies, as the foot's Apply does. On Tags, tick 3 and change a field: File says **Apply to 3 Tracks**, and ⌘S
  writes those three; with none ticked it says **Apply to All 10 Tracks**. On Artwork, Lyrics and Delete: **Apply**,
  dimmed - ⌘S gets nothing and deletes nothing. While Apply works out what it would do, while it writes, under
  **Discard changes?** and with a file's every tag open: dimmed. With the cursor in a field: ⌘S still applies. On a
  Server settings page: **Save Changes**, as before.
- **876 ⌘1 to ⌘5.** **Not done yet.** In Edit album, View lists **Release** ⌘1, **Tags** ⌘2, **Artwork** ⌘3,
  **Lyrics** ⌘4 and **Delete** ⌘5, the tab showing ticked; each key shows its tab. Type in Release, press ⌘2 then
  ⌘1: what you typed is still there. With the album page in front, or Search, or Server settings, all five are
  dimmed, and so they are with a sheet up (Compare covers). Signed in as someone with Edit albums alone: ⌘5 is dimmed;
  with Look after the library alone, only ⌘5 is on.
- **877 ⌘[ and ⌘].** **Not done yet.** In Needs a look, click the first album: View's **Previous Album** ⌘[ is dimmed,
  **Next Album** ⌘] on. ⌘] steps as Skip › does, ⌘[ back as ‹ does; with something typed, **Discard changes?** first.
  While the steps are dimmed (just after an Apply, while the folder is read again), both items are. In Edit an
  Album's own list, outside Needs a look: both dimmed, and ↑ ↓ in the list still step folders. On an album page,
  press ⌘[: say what happens (nothing should - and say if it went back before this build).
- **878 Right-click a folder.** **Not done yet.** In Edit an Album's list, right-click the album: **Open Album**,
  **Copy Path**, **It's Fine as It Is**. Open Album: the album's page opens; Back goes back to Edit an Album, the
  folder still picked. Copy Path, then paste into TextEdit: the folder's path as the editor's header shows it. The
  folder with no tags: no Open Album. A folder deadwax filed a moment ago, before Navidrome scanned it: "Navidrome
  doesn't have this album yet." over the player bar - say whether that's where you'd look for it. In Tags, a
  right-click or a ⌃-click on a track offers nothing and ticks nothing.
- **879 It's Fine as It Is from the list.** **Not done yet.** In Needs a look, right-click an album that isn't open,
  **It's Fine as It Is**: its row says **Marked fine** without opening it, and the sidebar's count drops by one. In
  Edit an Album's list, the same on a folder with issues that isn't open: its issue count leaves the row. On the
  album open beside the list it does what the foot's It's Fine as It Is does. An album marked fine already: dimmed. Type in the open album, then right-click another album > **Open Album**, then Back: Needs a look as you left
  it, the album still open with what you typed.
- **880 VoiceOver.** **Not done yet.** Turn VoiceOver on (⌘F5). A row of Tags: VO-Space ticks it, and it says
  "checked"; **Select All** is read as "Select every track". On a folder's row in Edit an Album's list: VO-Shift-M
  opens the right-click's three items.
- **881 Both phones and the Mac.** **Not done yet.** On the Mac: 869 to 880 - and everything else you click is as it
  was, since what reads the keys held with a click watches the whole window: the player's controls, dragging a song in
  the queue, selecting text, scrolling. On Green Anole, then on Ethan's phone (or "not done yet"): Edit album's Tags is
  as it was - a tap on a row ticks it, "Select tracks to edit only those." under them, Select All at the foot.

#### Scrolling over an album, on the phone (882-889)

Since touch and hold came to the phone's albums (810), a scroll that started on an album's cover or row didn't scroll -
only one started somewhere else did. Now nothing on a cover or a row holds the finger: the app only notes that it's
there, so the album's songs can be asked for while you hold it, and the scroll, a tap and the album's menu each get the
touch as they did before the menu came. Any deadwax, with enough albums to scroll; the phone on iOS 17 or later.

- **882 A scroll from a cover, in Grid.** **Partly done** (4 Dec, with the fix - ios 87c1ea07 or later: "Yes it
  scrolls" - the Library scrolls from a cover; which phone, the flick, and scrolling back up, not yet). In the Library,
  on Albums in Grid, put your finger on a cover and scroll down at once, then slowly, then with a flick: the page
  scrolls every time, as it does from the gap between covers, and no menu comes up. A fast flick that starts on a
  cover moves the page at once, with no beat before it - say if a scroll works but hesitates. Then scroll back up the
  same way, starting on a cover.
- **883 A scroll from a row, in List.** **Not done yet.** Albums in List: the same, starting on a row - on its cover, on
  its title. It scrolls every time, with no menu.
- **884 A scroll from an artist's albums.** **Not done yet.** On an artist's page with more albums than fit, start a
  scroll on one of its album rows: the page scrolls, up and down, as it does from its heading.
- **885 A scroll from Search's albums.** **Not done yet.** Search for something with many albums (an artist's name),
  then start a scroll on an album row in the results: the list scrolls, with no menu.
- **886 Touch and hold still opens the menu.** **Not done yet.** Touch and hold a cover in Grid, a row in List, an
  album on an artist's page and one in Search, and keep holding: iOS's own menu comes up as quickly as it did before
  (about half a second, not after a full second), the album lifted, with
  **Play** and **Shuffle** at the top as 810 has it. Say how long Play and Shuffle stay dimmed over **Loading** for an
  album that isn't downloaded - a moment at most, since the songs are asked for as you press. Choose **Play**: it plays.
  Touch and hold, then drag away before the menu opens: nothing opens and nothing plays.
- **887 A tap still opens the album.** **Not done yet.** Tap covers and rows quickly - in Grid, in List, on an artist's
  page and in Search: each opens its album at once, with no menu and no delay.
- **888 The Library's pull.** **Not done yet.** At the top of the Library, pull down starting on a cover: the random
  album band, as before (780). Then starting between covers: the same.
- **889 Both phones.** **Not done yet.** 882 to 888 on Green Anole, then on Ethan's phone (or "not done yet"). Say
  which iOS each phone runs.

#### A held finger stays on its page (931)

**Done** (5 Dec, d097f8f0, iOS 27.2.1: "All good" on Green Anole at 00:31Z and on Ethan's phone at 00:37Z). Touch and hold an album and the app asks for its songs while you hold, so **Play** and **Shuffle**
are ready as the menu comes up. Until now it asked too when your finger was held on something drawn over a cover - a
sheet, the player bar - for the album underneath, though nothing showed. Now only a finger on the cover's own page
asks. Nothing you see should change: a scroll, a tap and the menu are as 882 to 889 have them. The phone alone; the
Mac doesn't change.

- **931 Held twice, in four places.** **Done** (5 Dec, d097f8f0, iOS 27.2.1: "All good" on Green Anole at 00:31Z and on Ethan's phone at 00:37Z). On Green Anole, then on Ethan's phone (or "not done yet"); say
  which build each phone has. First, in the Library on Albums in Grid, put your finger on a cover and scroll down at
  once, then with a fast flick, as in 882: the page scrolls every time and moves at once, with no beat before it. Then
  choose an album that isn't downloaded: in the Library, one with no download mark at the end of its artist's line -
  no arrow in a circle, no ring, no **!** in a circle (with VoiceOver on, nothing like "Downloaded", "Partly
  downloaded", "Downloading" or "Waiting to download" after its artist). Find that album in four places: its cover in
  Grid, its row in List, its row on its artist's page, and its row in Search (search for its name). In each, touch and
  hold it until the menu comes up, let go and close the menu (tap outside it), then touch and hold it again. Both
  times the menu comes up as quickly as before (about half a second, not after a full second). The second time,
  **Play** and **Shuffle** are lit at once, not dimmed over **Loading**: choose **Play**, and it plays. If Play and
  Shuffle are still dimmed over Loading on the second hold, in any of the four places, say which: the build before
  this one is one revert away, and going back to it is the fix.

#### Faster on the Mac (890-899)

The Mac app does less work as you move around it. Its long lists - Albums and Artists as a list, Playlists, an album's
and a playlist's songs, Downloaded, Edit an Album's folders, Needs a look, People, Tags - no longer rebuild every row at
each ↑ or ↓. The side panel keeps Lyrics, Info and Sources as you left them when you switch to another tab and back,
rather than making them again and loading them again - unless the song, the selection or the search has moved on
meanwhile, when the tab shows the new one, loaded afresh. And on the Mac and the phone alike, the list of every album
you have - what marks an album **In your library** in Search and on an artist's page - is put together away from
what draws the screen, so a large library no longer holds the screen still while it's read. Nothing looks or plays
any differently. The Mac on macOS 15 or later (and both phones for 899), any deadwax, a library of a few hundred
albums or more.

- **890 Holding ↓ in a long list.** **Not done yet.** In the Library, Albums as a list: click the first album and hold
  ↓. The selection runs down the list smoothly and keeps itself in view; let go, and a moment later **Play** plays
  the album you stopped on. Home, End, ⌘↑ and ⌘↓ go to the ends; Return opens the album; a double-click opens one; a
  click on a row's cover still opens the cover full size and selects nothing. Do the same in Artists, and on an
  artist's page (Top Songs and the albums). Say whether it feels any different from before.
- **891 A list keeps up with its rows.** **Not done yet.** Each of these shows at once in its row, with nothing old
  left on screen: rename an album in Edit album, then look at its row in Albums once Navidrome has scanned; play an
  album, then another - the ▶ moves to the album playing; download an album and watch its mark in Albums' Artist
  column fill, then turn to done; in Needs a look, **It's Fine as It Is** from a row's right-click (it says **Marked
  fine**); change the sort in Albums (the stripes still every other row); View > Row Size, Small to Large and back
  (the row selected stays in view); in Tags, tick and untick rows, then ⇧-click a run - each tick drawn as you click.
- **892 Info, hidden while the song changed, then shown.** **Not done yet.** Play an album, select nothing, and open
  the side panel's **Info** - it's about the song playing, headed **Playing**. Switch to **Lyrics**, then skip to the
  next song (the bar's ›) and switch back to **Info**: it's about the new song - its title, its credits, its Sound -
  never the last one's, not even for a moment. Then select an album's row in Albums, switch to Lyrics, skip a song,
  and back: Info is still that album's Album info, as it was. With an album downloading to the Mac, select its row
  in Albums so Info shows its Album info, switch to Lyrics for a few seconds and back: its **Downloaded** line shows
  where the download is now as Info shows, then keeps moving. (An admin, with nothing selected: Info's **Debug** the
  same way - its rows current as it shows, then moving each second.)
- **893 Lyrics, hidden while the song changed, then shown.** **Not done yet.** Open **Lyrics** on a song with synced
  lyrics, switch to **Queue** for a few lines and back before the song ends: the line being sung is lit and in view
  as Lyrics shows (the lines may glide to it, as they do when a new line comes), with no spinner and nothing loaded
  again. Switch to Queue again, skip to the next song, and back: Lyrics shows the new song's lines from their top
  (or its **No lyrics for this song.**), never the last song's.
- **894 Sources, hidden while its search answered, then shown.** **Not done yet.** On an album you don't have, **Get**
  it - Sources opens in the side panel, searching. Switch to **Info** at once, wait for the search to finish, and
  switch back: Sources shows what it found, without searching again. Scroll the sources, change a chip or the sort,
  switch to Lyrics and back: they're as you left them, scrolled where they were.
- **895 Only the tab showing answers.** **Not done yet.** With **Sources** open, click **Search Again**, type some
  words and switch to **Info** without searching: Escape now closes the panel (it didn't on Sources, with words
  changed), and typing goes nowhere in the panel; switch back, and Sources is still there, the same Get. Close the
  panel from **Info** (Escape): Sources' Get is still open when the
  panel opens again; closed from **Sources** itself, the Get is over, as before. With VoiceOver on, move through the
  panel on each tab: only the tab showing is read. Then Get an album deadwax already has, tap **Add to My Library**
  in Sources' box and switch to **Info** at once: when it's added, VoiceOver says **Added to your library.** once,
  and nothing more from Sources - not then, and not when you switch back.
- **896 The Queue and the EQ as before.** **Not done yet.** Switch from **EQ**, with one of its pages open (Advanced,
  say), to Info and back: the EQ is at its first page again, as it always came back. Switch from **Queue** to Lyrics
  and back: the Queue comes back as it always did.
- **897 Your albums marked, with a large library.** **Not done yet.** Quit deadwax and open it again, go straight to
  **Search** and type the name of an artist you have: the screen keeps up with your typing, and the results come
  with their **In your library** marks on the albums you have. Open the artist: their albums are marked in the
  **In Your Library** column, as before.
- **898 Another person's albums.** **Not done yet.** With logins on, **Sign Out** (Settings > Account), sign in as
  someone else, and search again: the marks are the new person's albums, never the last person's - none turns up
  late after the change.
- **899 On both phones.** **Not done yet.** On Green Anole, then on Ethan's phone: open deadwax, go straight to
  Search and type an artist you have - typing keeps up, and the albums you have are marked **In your library** in
  Search and on the artist's page, as before.

#### Columns that drag (900-911)

The Mac's lists size their columns by hand now: the line between two column headings drags, and the widths are kept
on this Mac, each kind of list its own. Albums, Artists, Playlists, Downloaded, an album's songs, a playlist's songs
and an artist's Albums hide their columns too - from a right-click on the headings, or **View > Columns** - and
**Reset Columns** puts a list back as it first was. The Mac on macOS 15 or later, any deadwax, any account; a window
1280 wide or more unless a check says otherwise.

- **900 A rule drags.** **Not done yet.** In the Library, Albums as a list: hold the pointer over the line between
  **Album** and **Artist** in the headings - it lights purple, and goes back to grey as the pointer leaves. Drag it to
  the left: Album narrows and Artist widens by the same, the line staying under the pointer and purple while you
  drag; Year and Songs keep their widths, and the rows below follow as you go, smoothly. Let go: it stays, and goes
  grey as you let go even with the pointer still on it - it lights again only once the pointer leaves the line and
  comes back. Drag one as far as it goes and past, so the pointer ends off the line, and let go: it goes grey. Then drag
  the line between Artist and **Year** to the right: Artist widens, Year narrows. Click a line, and double-click one:
  nothing happens. Say whether the pointer changes over the line (it isn't meant to - see Columns above).
- **901 Limits.** **Not done yet.** Drag the Album | Artist line as far left as it goes: it stops, Album still showing
  its cover and the start of its title (160 points at Small). Drag the Artist | Year line as far left as it goes, then
  as far right: it stops each way. At each stop, the column narrowed to its narrowest cuts its words with an ellipsis,
  nothing overlaps the column beside it, and no column disappears. Drag far past each stop and back: the line picks up
  again as the pointer comes back over it.
- **902 Kept per list.** **Not done yet.** Quit deadwax and open it again: Albums' widths are as you left them, on
  Yours and on All alike. Artists' widths are their own - change Artists', and Albums' don't move.
- **903 A narrow window.** **Not done yet.** With Artist widened on Albums, narrow the window to its smallest: the
  columns squeeze to fit and nothing runs past the edge. Widen it again: Artist is back at the width you left. Narrow
  it again, drag the Year | Songs line a little, and widen the window: Artist is still at the width you left, not
  the squeezed one. Then, with Artist widened, narrow the window or open the side panel until Artist squeezes; drag
  the Artist | Year line a little, then the Album | Artist line a little: each follows the pointer while held, and
  stays within a few points of where you let it go. Say if either goes back. Widen the window again: Artist stays
  at the width you let it go at, narrower than you'd widened it - a column you drag keeps the width you leave it at,
  squeezed or not.
- **904 Every list.** **Not done yet.** On Artists, Downloaded (both tabs - each keeps its own widths) and Playlists,
  every line between two titled columns drags, and each list is as you left it after you go away and come back. Then
  where a list has what those don't: in Edit album's **Tags**, the line after the checkbox doesn't drag (Title |
  Length does); on an album's page, neither the line after **#** nor the one before the **•••** drags, and on an album
  with two or more discs the disc headings stay across the whole list as you drag; on an artist's page, the line
  before the **Play** and **Open** buttons doesn't drag, and dragging another while the page is scrolled half-way
  keeps the page where it is; with the pointer over a line in its headings, the scroll wheel (or two fingers) still
  scrolls the page. In Edit album's **Release**, with the window at its narrowest, choose Reset Columns from the
  tracks' headings' right-click, then drag their Title | Length line a little to the right and let go: it stays where
  you let go, the other columns where they were.
  Drag it again, then Length | Your File and Your File | Its Length: each still moves. Then widen the window a little
  at a time, giving Title | Length a short drag at each width. Just before the editor shows its two columns, Title is
  at its narrowest and that line no longer moves: a drag goes back as you let go, Title staying put and Length and
  Its Length changing instead - that's meant - while Your File | Its Length still moves. Say at which widths Title |
  Length went back, and whether that matters to you.
- **905 Hide a column.** **Not done yet.** Right-click Albums' headings: **Artist**, **Year** and **Songs**, each
  ticked, then a line and **Reset Columns**. Untick Year: it goes, and Album takes the room. Open **View > Columns**:
  the same ticks, Year unticked. Tick Year back from there: it returns at its width. On a page with no such list -
  Search (Requests had none either until its table moved onto the shared list: 967) - View > Columns is dimmed. On
  Playlists, hide Songs: it goes, and comes back from View > Columns.
  On an artist's page View > Columns has its Albums' columns. Click **Get** on an album nobody holds: on Get's page
  View > Columns is dimmed - the artist's Albums under it aren't reached - and Back brings their columns back. On an
  album's page, rest the pointer on the Plays | Length line, right-click and untick Length: no line in the headings is
  left lit.
- **906 What can't hide, and Reset Columns.** **Not done yet.** Album, the name, is never offered; on an album's page
  neither are **#**, **Title** or the •••. With Albums' widths changed and Year hidden, choose **Reset Columns** (the
  headings' right-click, or View > Columns' last item): every width on Albums goes back and Year returns - and
  Artists' widths stay as you left them, and Albums' order (Sort) doesn't change. Reset Columns is dimmed once there's
  nothing to put back. On Tags, Release's tracks, the folder lists, Needs a look, Get and People, the headings'
  right-click has Reset Columns alone, and it works the same.
- **907 Playlists beside the panel.** **Not done yet.** In a window 1280 wide, on Playlists, widen **Whose** a long
  way, then open the side panel: Whose and Changed are left out when Playlist runs short - sooner than with Whose at
  its own width - and Playlist keeps room for its name. With the panel open, open **View > Columns**: Whose and
  Changed aren't in it. Close the panel: they're back, Whose at your width, and back in View > Columns. Hide
  **Songs** and open the panel again: Whose and Changed stay longer.
- **908 Clicks as before.** **Not done yet.** After sizing and hiding columns, in each list: a click selects a row
  and a double-click opens it, anywhere along it. On an album's page the ••• opens its menu, and a double-click on it
  is the •••'s, not the row's; on an artist's page **Play** and **Open** take their own clicks, and with **Songs**
  hidden too. In Tags, a click on a row ticks it and ⇧-click ticks a run, as before. A click on a row's cover still
  opens it full size, and selects nothing.
- **909 Keys as before.** **Not done yet.** After sizing columns: ↑, ↓, Home, End, ⌘↑, ⌘↓ and Return work in every
  list as before, and the row selected stays in view; stop on a row, and a moment later **Play** plays it. On Albums,
  with the pointer resting on a line in the headings, press Return to open the album, then go Back: no line is lit.
- **910 VoiceOver.** **Not done yet.** Turn VoiceOver on (⌘F5) and move along Albums' headings: each is read on its
  own as a heading - Album, Artist, Year, Songs - and Artist can be made wider and narrower 10 points at a time with
  VoiceOver's adjust (say which keys did it). The rows are read as before, and a cover's **Show Cover Full Screen**
  action is still there.
- **911 Sign-out and the phones.** **Not done yet.** Sign out and in again (as yourself, or as someone else): widths
  and hidden columns stay - they're this Mac's. On Green Anole, then on Ethan's phone (or "not done yet"): nothing has
  changed - the Library, an album and a playlist look and work as before.

#### The sidebar and the panel (912-921)

On the Mac the sidebar's right edge and the side panel's left one drag: the sidebar 200 to 280 points wide, the panel
400 to 520, each lighting its line under the pointer and while it drags. The Mac keeps both widths, whether the
sidebar is shown, and the panel's tab - or the panel closed - for the next time deadwax opens (never Sources). Nothing
on the phones changes. The Mac on macOS 15 or later (and both phones for 921), any deadwax.

- **912 Drag the sidebar.** **Not done yet.** Hold the pointer over the sidebar's right edge: its line lights, and
  goes out as the pointer leaves. Drag it right: the sidebar widens and the page follows, stopping at 280 however far
  you go; drag it left: it narrows to 200 and stops. The line stays lit while you drag; let go and it goes out.
  Quit deadwax and open it again: the sidebar is the width you left it. Say whether the pointer turned into a resize
  pointer (it isn't expected to). Open the Queue too, and look at the two lit lines - the sidebar's and the panel's -
  they should look the same. With the pointer over the sidebar's right edge, and then over the panel's left edge,
  turn the scroll wheel: say whether the list beside it still scrolls, and whether it matters to you if it doesn't.
  Start a drag and, before letting go, press **⌃⌘S**: the sidebar goes; press it again and it's back unlit, at the
  width it had before the drag. Drag again and let go with the pointer outside the window: the edge goes out and the
  sidebar keeps the width you dragged it to.
- **913 The sidebar at its narrowest.** **Not done yet.** Drag the sidebar to its narrowest (200) and look at every
  row: Requests and Needs a Look with their counts, Albums, Artists, Songs, Downloaded, All Playlists, Edit an Album,
  Library Care, People, Server Settings, Event Log, Settings, the Library heading with **Yours | All**, Manage folded
  with its count. Every one reads whole - measured, the widest needs 165 of the 200 - and a long playlist's or pin's
  name ends in an ellipsis. None is clipped mid-letter.
- **914 Hidden is remembered.** **Not done yet.** **View > Hide Sidebar** (⌃⌘S), quit, and open deadwax again: the
  sidebar is still hidden. ⌃⌘S brings it back at the width you left it. Show it, quit, and reopen: it's shown.
- **915 Drag the panel.** **Not done yet.** With the window 1400 points wide or wider, open the **Queue**. Hold the
  pointer over the panel's left edge (its line lights), then drag it left: the panel widens to 520 and stops, and the
  page gives it the room; drag it right: back to 400 and it stops. Quit and reopen with the Queue open: it's the
  width you left it. Start a drag and, before letting go, press **Escape**: the panel closes; open it again and its
  edge is unlit, at the width it had before the drag. The same with the Queue's key (**View > Queue**, ⌥⌘U) mid-drag.
  Drag again and let go with the pointer outside the window: the edge goes out and the panel keeps the width you
  dragged it to.
- **916 The crossing.** **Not done yet.** With the sidebar at 220 and the panel at 400, the panel sits beside the page
  from a window 1280 wide, and lies over it below, as before. Widen the panel to 520: now it lies over the page below
  1400 and sits beside it above. Widen the sidebar to 280 too: the point moves on to 1460. Narrow the sidebar to 200
  with the panel at 400: it sits beside the page from 1260. Hiding the sidebar moves nothing.
- **917 The drawer.** **Not done yet.** With the panel at 520, narrow the window below the point where it sits beside
  the page: it lies over the page's right edge at 520, the page showing beside it. Keep narrowing to the smallest
  window (880), the sidebar at 280: the panel narrows to leave about 200 of the page showing, never less than 400
  wide itself. Widen the window again: it's back to 520 - the width you left it never changed. At 880 again, drag the
  narrowed panel's edge left as far as it goes and let go (or, with VoiceOver, make it wider), then widen the window:
  still 520. At 880 drag it a little narrower and let go, then widen the window: it stays at the narrower width.
- **918 The tab is remembered.** **Not done yet.** Open **Lyrics**, quit, and reopen: Lyrics is open. The same with
  the **EQ**, and with the **Queue** while a song plays: it's open as deadwax opens - for a moment it may say
  **Nothing playing**, until the queue you left is put back (paused), then it shows the queue. Say how long that
  moment is, if you see it. Close the panel, quit, and reopen: it's closed. Get an album you don't have, so
  **Sources** shows, quit, and reopen: the panel is closed.
- **919 Sign-out.** **Not done yet.** With logins on and the panel open, **Sign Out** (Settings > Account): the panel
  closes, as before. Sign in again: it's still closed, and the sidebar's width, the panel's width and the sidebar
  shown or hidden are all as you left them.
- **920 The tabs fit.** **Not done yet.** With the panel at 400, then at 520, look at each tab - Queue, Lyrics, Info,
  EQ and Sources: the strip of tabs, each tab's header and its page are as before, only wider at 520. Drag the panel
  with Lyrics showing, then switch to Info and back: Lyrics is where it was, the sung line lit, not loaded again.
- **921 Edges, and the phones.** **Not done yet.** Next to each edge, everything still takes its click: the sidebar's
  rows and their counts, the panel's tabs (Queue first), a Queue row's cover, the words of a synced line in Lyrics
  (the first few points of a line, at the panel's very edge, belong to the edge), Info's first line, and the page's
  controls and its scroll bar beside the panel. With VoiceOver, find **Sidebar width** and **Side panel
  width**: each reads its width and adjusts 10 points a step. Then on Green Anole, and on Ethan's phone: open
  deadwax, play something, open Now Playing, its queue and lyrics, and the Library - nothing has changed.

#### Sorting from the header (922-930)

The Mac's Albums, Artists, an artist's Albums, Downloaded (both tabs) and Playlists sort from a click on a column's
heading, with an arrow on the sorted one; on the first three the headings and the Sort pop-up are one order, and an
order the pop-up doesn't have is this Mac's own (see **Sorting from the headings** in [The Mac app](#the-mac-app)).
Any deadwax; the Mac on macOS 15 or later; any account; a window 1280 wide or more.

- **922 Albums.** **Not done yet.** Albums in List. Click **Year**: newest first, the arrow on Year pointing down, the
  Sort pop-up saying Year, Newest First. Click it again: oldest first, the arrow up, the pop-up Year, Oldest First.
  Click **Album**: A to Z, the arrow up, the pop-up Title. Click it again: Z to A, the arrow down, and the pop-up says
  Album, Z to A - open it: that's a last item under a line, ticked, and nothing above it is. Choose Artist: the last
  item goes, the arrow moves to Artist pointing up.
- **923 Songs, and Recently Added.** **Not done yet.** Click **Songs**: most first, the arrow down, the pop-up Songs,
  Most First; again, fewest first. Choose Recently Added in the pop-up: no arrow anywhere.
- **924 Artists.** **Not done yet.** Every column sorts: Artist (A to Z, then Z to A), Albums, Songs and Plays (most
  first, then fewest), Last Played (newest first, then oldest). Artist's first click and Albums' first click move the
  pop-up to Name and Most Albums; the others show at the pop-up's foot. Say where artists you've never played go.
- **925 An artist's Albums.** **Not done yet.** On an artist with a long discography, scroll half-way down the page
  and click **Year**: oldest first, the arrow up - and the page stays where it was. Album and Songs sort the same way,
  and In Your Library (yours first, then the rest). With Most Played chosen (where Last.fm offers it), no arrow.
- **926 Downloaded and Playlists.** **Not done yet.** On each, every titled column sorts, and a second click reverses.
  At first the arrow is on On This Mac (Downloaded) and Whose (Playlists), pointing down, in today's order; click it to
  reverse it, and again to have today's order back. Downloaded's two tabs keep their own order. Quit and reopen: every
  order is as you left it, the pop-ups too. Reverse On This Mac and hide it (right-click a heading): the status bar
  ends with "Sorted by On This Mac, here first"; show it again from the same menu and that goes.
- **927 The selection across a sort.** **Not done yet.** Select an album far down Albums, then click Year: it's still
  selected and scrolled into view. ↓ goes to the next one in the new order, and Info stays on it.
- **928 Never sorted.** **Not done yet.** A click on the headings of a playlist, an album, an artist's Top Songs and
  Your most played, Tags, Release, Get, Needs a look, the folder list and People does nothing, and no arrow shows.
- **929 The Grid follows.** **Not done yet.** Sort Albums by Songs (a Mac-only order) in List, then switch to Grid: the
  tiles are in the same order. The same on Artists with Plays.
- **930 VoiceOver, and the phones.** **Not done yet.** With VoiceOver on, each sortable heading is read as a heading
  and a button, and the sorted one says its order ("sorted, newest first"). On Green Anole, then on Ethan's phone (or
  "not done yet"): the Library's and an artist's Sort pickers have the same items as before and the phone's own order -
  nothing chosen on the Mac changes it.

#### The Mac's keys and selection (932-949)

The Mac's lists let their lit row go with Escape and a click on empty space, light a row as you type its name, and
take the keyboard from their page's Find; ⌘F goes to the page's own Find, ⌘1-⌘4 to the sections, and ⌘[ ⌘] go Back and
Forward (see **The menu bar**, **The page** and **Escape** in [The Mac app](#the-mac-app)). Any deadwax; the Mac on
macOS 15 or later (and on 14 where a check says); any account; a window 1280 wide or more.

- **932 Escape deselects.** **Not done yet.** Play an album. On Albums in List, click another: Info shows it. Press
  Escape: nothing is lit, and Info shows the song playing. The same on Artists, an album's songs and an artist's
  Albums.
- **933 Escape's order.** **Not done yet.** Open Info, select an album, and type in Albums' Find. Escape: the cursor
  leaves the field (and the sidebar's search empties, as before). Escape: the album is let go, Info still open on the
  song playing. Escape: the panel closes. On a playlist, select a song, then open Edit: Escape Cancels Edit, as
  before - Edit's list has no lit row for it to let go first.
- **934 A click on empty space.** **Not done yet.** On a short list (a playlist of three songs), select a row, then
  click under the last one: nothing is lit. The same beside an artist's lists. A click on a header, the toolbar or the
  status bar lets nothing go.
- **935 Type to select.** **Not done yet.** Click a row of Albums, type "wal" quickly: The Wall (or the first album
  starting so) is lit and scrolled to. Pause, type "a": the first album under A. Type "the w": The Wall again.
- **936 Its limits.** **Not done yet.** Space still plays or pauses, even after a letter. A word that matches nothing
  leaves the selection where it was. ⌘A, ⌘C and the other ⌘ keys do what they did. It works on Artists, Playlists,
  Downloaded, an album, a playlist, Search and Requests.
- **937 From the sidebar's search.** **Not done yet.** Type a search and press Return: the results show, the cursor
  still in the field. Return again: the first result is lit, and ↓ ↑ move through them; Return does its row's button,
  as before. (↓ from the field is 945.)
- **938 From a page's Find.** **Not done yet.** On Albums, type in Find and press Return: the first album found is
  lit, ↓ moves on, and Return opens it. The same on Artists, Playlists, Downloaded and Edit album's folders; Library
  care's Narrow to keeps the cursor (it has no list). (↓ instead of Return is 945; the event log is 948.)
- **939 ⌘F.** **Not done yet.** On Albums, ⌘F: the cursor is in Albums' Find (its words selected is 946). On an
  album's page (no Find of its own), ⌘F: the sidebar's search, as before. On Requests too: the sidebar's search - Requests' Artist
  and Album are a search by hand, reached by clicking them. ⌘2 from Albums: Search, the cursor in the sidebar's search.
- **940 The sections.** **Not done yet.** ⌘1 Library, ⌘2 Search, ⌘3 Requests, ⌘4 Settings, each as you left it - a
  pushed album still there. View shows them with their keys, the one showing ticked. Open Edit album: View's same items
  say Release, Tags, Artwork, Lyrics and Delete, and ⌘1-⌘5 go between its tabs as before.
- **941 Back and Forward.** **Not done yet.** From Albums open an album, then its artist. ⌘[: the album. ⌘[: Albums;
  Back is dimmed now. ⌘]: the album; ⌘]: the artist; Forward dimmed. Back twice, open another album: Forward is
  dimmed. Each section keeps its own. The bar's back, clicked, gives Forward too. Open an album, ⌘[, then click
  Artists in the sidebar: Forward is dimmed - a new Library page from the sidebar clears it, while ⌘[, the bar's back
  and Library clicked again in the sidebar (back to its top) keep it. Sign out and sign in as someone else (or have
  someone else sign in when the sign-in comes over the app): Forward is dimmed in every section.
- **942 Back held.** **Not done yet.** In a playlist's Edit, Edit album with changes, and People while it writes: Back
  is dimmed and ⌘[ does nothing.
- **943 Edit album's steps.** **Not done yet.** Work through Needs a look in Edit album: View says Previous Album ⌘[
  and Next Album ⌘], and they step as before; outside queue mode they're dimmed. Press ⌘[ twice quickly, the second as
  the album before loads: Edit album and Needs a look stay - the queue never ends - and ⌘2 pressed as an album loads
  does nothing. Open Edit album with no album chosen: View's items say Release to Delete and Previous Album and Next Album,
  all dimmed.
- **944 VoiceOver, and the phones.** **Not done yet.** With VoiceOver on (⌘F5), typing a letter on a list reads the
  row lit; the menu items read their words. On Green Anole, then on Ethan's phone (or "not done yet"): Library care's
  Narrow to field and every page are as before.
- **945 ↓ in a Find.** **Not done yet.** In the sidebar's search, with results showing, press ↓: the first result is
  lit and ↓ ↑ move through them. On Albums, type in Find and press ↓: the first album found is lit. The same in the
  event log's Find. On macOS 14 too, if a Mac with it is to hand. Say if ↓ does nothing in any of them - Return does
  the same.
- **946 The words selected after ⌘F.** **Not done yet.** Type in Albums' Find, click a row, then ⌘F: the cursor is back
  in Find with all its words selected - typing replaces them. Click in the sidebar's search, then ⌘F on Albums: Albums'
  words are selected, the sidebar's not. ⌘F with the cursor already in Albums' Find: its words selected. ⌘2: the
  sidebar's words selected. Say if any of them isn't.
- **947 Escape over a focused list.** **Not done yet.** Click a row of Albums so the list has the keyboard (↓ moves
  it), then Escape: the row is let go. The same on Search's table and an artist's lists. Say if Escape does nothing
  there, or closes the side panel first.
- **948 The event log's Find, at both widths.** **Not done yet.** On the event log in a wide window, type in Find and
  press Return: the newest line found is lit; ⌘F: the cursor back in Find. Narrow the window until the levels become a
  pop-up, then until the Live chip goes: Find does the same at each width, and ⌘F lands in it each time. Say if it
  doesn't at either.
- **949 Forward over a page that's gone.** **Not done yet.** Open a playlist, ⌘[, then delete that playlist from
  Playlists. ⌘]: the playlist's page opens, its playlist gone - say what it shows - and ⌘[ goes back. The same with an
  album: open it from Albums, ⌘[, delete it in Edit album, ⌘1, then ⌘].

#### Signing in while the address changes (950-959)

On the sign-in, the address and **Check** are dim while a sign-in is on its way, on the phones and the Mac; and a
sign-in that answers after another address's Check has changed the address in use keeps nothing (see [The first time
you open it](#the-first-time-you-open-it)). That second part can't be made to happen on purpose - the sign-in would
have to take longer than typing another address and pressing Check - so no check here tries it; the tests hold it.
Any deadwax with logins on. Each check on Green Anole, on Ethan's phone and on the Mac, each saying which build it
has, or "not done yet".

- **950 Signing in still works.** **Not done yet.** **Sign Out** (Settings > Account), then sign in again at the same
  address with your own name and password: the app opens as it always has after a sign-in, and what you'd downloaded
  is still there. Sign out again and try a wrong password first: "That user name and password didn't work.", and then
  the right one lets you in.
- **951 Changing the address, then signing in.** **Not done yet.** Signed out, type an address deadwax isn't at in
  the address box - yours with the port one higher, say - and press **Check**: it says it couldn't reach deadwax there
  (say what it said), and Sign In stays dim. Put your own address back and press **Check**: "deadwax answered" shows.
  Sign in: the app opens as in 950.
- **952 The address and Check wait while you sign in.** **Not done yet.** Signed out, type your name and password and
  press **Sign In**. While it says **Signing In…**, the address box and **Check** are dim, and tapping (on the Mac,
  clicking) them does nothing - if you can see it: say if it's too quick to tell. Then sign out and sign in with a
  wrong password: as "That user name and password didn't work." shows, the address box and Check are back - type in
  the box and press Check, and both work.

#### Pointing on the Mac (960-966)

In the Library's Grid a click on a tile's name lights it as a row is lit, and a double-click opens it; a list's rows,
the sidebar's rows and a tile's name light faintly under the pointer, and buttons lift; a name in a list or on a tile
shows whole when the pointer rests on it (see the Library's lists in [The Mac app](#the-mac-app)). Any deadwax; the
Mac on macOS 15 or later; any account; a window 1280 wide or more. **Not verified anywhere yet**: none of this has run
on a Mac - the builds compile and the tests read the source, but whether Catalyst hands a scroll to the window (960's
clearing), how a tooltip and VoiceOver meet, and how a double-click lands on a tile are only seen on James's Mac.

- **960 Scrolling, as before, and no row left lit.** **Not done yet.** Scroll every kind of list with the mouse's
  wheel and with two fingers on the trackpad - Albums and Artists in List and in Grid, a long album, a playlist, an
  artist's page, Search's and Requests' tables, Downloaded, the event log, the sidebar, the side panel's Queue, Lyrics
  and Info, Edit album's folder list and its tabs, and a wide table scrolled sideways: each scrolls exactly as before,
  momentum and all. Then rest the pointer on a row of Albums in List (it lights faintly) and scroll with the wheel
  without moving the pointer: the row that lit doesn't stay lit as it moves away - none is lit, or the one now under
  the pointer is. Move the pointer a little, still inside that row: the row under it lights. The same starting the
  scroll over a lit row, on a trackpad, at the very top and bottom of a list, on a short list, in the sidebar, on a
  Grid tile's name, and over a lifted button on a page that scrolls (it lets its lift go, and lifts again as the
  pointer moves). Say if a row stays lit after it has scrolled away - then the honest fallback is that it clears as
  the pointer next moves. Then with a row lit, change View > Row Size, click a column heading to sort, and press ↓
  until the list scrolls: the row that lit lets go each time. Then rest the pointer on a row of Albums in List and
  type in Find so the rows under the still pointer change: the row that lit lets go too (any change of the rows of a
  list in its own box lets it go now - on Search's table too, since 982, for another kind or new words). Two are **not** handled, and are asked here plainly: resize the window so
  Albums' Grid reflows under a still pointer - say whether a tile's name stays lit until the pointer moves (it may:
  nothing tells the light the tiles moved); and open an artist's page and rest the pointer on a row of its albums,
  Top Songs or Most Played while the page is still loading - when a row arrives above it, the old row can stay lit
  until the pointer moves (those lists run down the page, with no box of their own to hear their rows change). Say
  if it does.
- **961 Grid selects.** **Not done yet.** Albums in Grid. Click an album's name: it's lit as drawn - its name and
  artist in purple on the lit row's purple, its cover's edge purple - Info shows it, the status bar says "1 selected",
  and the toolbar's Play plays it once its songs have come. Double-click the name: the album opens, once (Back
  returns to Albums with it still lit). Click the cover: it opens full size, as before, and the lit tile doesn't
  change. Hover the cover and click the ▶: the album plays. Right-click a tile that isn't lit: its menu, and the lit
  tile stays lit. Double-click a cover: it opens full size and the album doesn't open.
- **962 One selection.** **Not done yet.** Light an album in Grid, switch to List: it's still lit. Light another in
  List, switch to Grid: that one is lit. Press Escape: nothing is lit and Info shows the song playing. Light one again
  and click between two tiles, then under the last row: each lets it go. Type in Find until the lit album isn't shown:
  it's let go, and Play is dimmed with "Select an album to play it." on the pointer.
- **963 Artists' Grid.** **Not done yet.** The same on Artists in Grid: a click on the name lights the artist (their
  name and line in purple, the circle's edge purple) and Play plays their albums; a double-click on the name opens
  their page; a click on the picture opens it full size; a right-click is Pin or Unpin and leaves the lit artist lit.
- **964 Rows and buttons light.** **Not done yet.** Move the pointer down Albums in List: each row lights faintly as
  the pointer passes, the stripes showing again behind it - never the lit row, never a disc's or a group's heading (an
  album's discs). The same on Artists, Playlists, Downloaded, an album's songs, a playlist, an artist's lists, Get's
  tracklist, Edit album's folders, Release and Tags, Needs a look and People, Requests' table (since its table moved
  onto the shared list: 967), Search's table (since it took the shared list's headings and row ground: 982), on the
  sidebar's rows and pins (not its Library, Pinned, Playlists and Manage headings, not the row you're on) and on a
  Grid tile's name (not its cover). **Not yet lit**, and as before: the event log and Library care's tables, and the
  side panel's Queue - say if any of them lights. The toolbar's
  buttons, a dialog's and a sheet's - the purple and the red too - lift a shade under the pointer; a dimmed one
  doesn't, and a toolbar button that's on (Queue, Lyrics, Info with its panel open) keeps its look. The player's keys,
  Grid | List and the column headings don't change. A tile
  still shows its ▶ as before.
- **965 Tooltips.** **Not done yet.** Narrow Albums' Album column until a title is cut short and rest the pointer on
  it: the whole title shows. The same on its Artist column, Artists, Playlists, Downloaded (both tabs, and the Albums
  tab's Artist column), a playlist (a song's title, its artist, its album), an album's songs (a title, and an artist
  where it differs from the album's) and the Grid tiles - an album tile shows its album's name anywhere on its name
  and artist (and the cover's own "Show Cover Full Screen" on the cover; say if the name shows there instead), an
  artist tile on their name.
- **966 VoiceOver, and the phones.** **Not done yet.** With VoiceOver on (⌘F5), in Albums' Grid: a tile is read as
  before and activating it (VO-Space) opens the album; click an album's name with the mouse - say whether it opens the
  album or lights it (with VoiceOver on it should open, as before; if it lights it, VoiceOver's state isn't reaching
  the Mac). The same on Artists' Grid. Move VoiceOver through a list's rows: say if a title is read twice (the
  tooltip read as a hint). On Green Anole, then on Ethan's phone (or "not done yet"): the Library's Grid, its tiles,
  every button and every page are as before - nothing lights, nothing selects.

#### Requests on the shared list (967-981)

Requests' table on the Mac is now the list every other Mac list is: its column lines drag, its columns hide, Album,
Artist and From sort within each heading, its rows light under the pointer, and typing, Escape and a click under the
rows work as they do on Albums (see **Columns** and **Sorting from the headings** in [The Mac app](#the-mac-app), and
**On the Mac** in [Requests](#requests)). Any deadwax; the Mac on macOS 15 or later; an account with Get albums; a
window 1280 wide or more. Before starting, get a few albums so there's something under each heading: two or three
downloading or waiting (from different people, so From differs), one needing attention with **Another Source** on it
(two if you can), and two or three done. **Not verified anywhere yet**: none of this has run on a Mac - the builds
compile and the tests read the source, but how the table scrolls sideways, and how its rows light while downloads
come and go, are only seen on James's Mac.

- **967 Drag and hide.** **Not done yet.** On Requests, drag the line between Artist and From: both change width as
  you drag, and stay where you let go; no line drags beside the buttons. Right-click the headings: **Artist**,
  **From**, **Progress** and **Speed**, each ticked, then a line, **Reset Columns** and **Default Order** (dimmed).
  Untick Speed: it goes and Album takes the room. Open **View > Columns**: the same, Speed unticked, and **Default
  Order** under Reset Columns, dimmed. Tick Speed back from there: it returns. **Reset Columns** puts the widths back
  and shows every column. Quit and reopen: a width you dragged and a column you hid are as you left them.
- **968 Sort within each heading.** **Not done yet.** Click **Album**: an arrow up on it, and under each heading -
  Downloading, Waiting, Needs Attention, Done - the rows are in A to Z order of the album; the headings stay in their
  order and no download moves to another heading. Click it again: Z to A, the arrow down. Again: A to Z. The same on
  **Artist** and on **From** (a row with no source yet is last both ways). Click **Progress** and **Speed**: nothing
  changes, and no arrow. Say if any row lands under a heading it isn't.
- **969 Default Order.** **Not done yet.** Sorted by Album, right-click the headings: **Default Order** is no longer
  dimmed. Choose it: the arrow goes and the rows are back in Requests' own order. It's dimmed again. Sort by Artist,
  then choose **View > Columns > Default Order**: the same. On any other page (Albums, a playlist, Downloaded) the
  headings' right-click and View > Columns have no Default Order.
- **970 The status bar names a hidden order.** **Not done yet.** Sort by From, then hide From: the status bar ends
  with "Sorted by From, A to Z" after the counts. Show From again: it's gone (the arrow says it). Choose Default
  Order with From hidden: nothing is named.
- **971 The order lasts.** **Not done yet.** Sort by Artist, Z to A. Quit deadwax and open it again: Requests is
  still by Artist, Z to A, the arrow on Artist. Sign out and in as someone else: the same (it's this Mac's). On the
  phone, Requests is as it always was.
- **972 The purple Another Source.** **Not done yet.** With two rows needing attention that offer **Another Source**,
  in Requests' own order: the first one's button is purple, the other's plain. Sort by Album so the other comes first
  under Needs Attention: now its button is the purple one - always the topmost drawn. With All | Active | Done on
  Done, none is purple (none is shown).
- **973 Rows light, and let go as downloads come and go.** **Not done yet.** Move the pointer down Requests: each row
  lights faintly as the pointer passes - never the selected row, never a heading - its note under it lit with it.
  Rest the pointer on a downloading row and wait while it downloads: it stays lit while its progress and speed move,
  and nothing jumps under the pointer. When a download arrives, or one finishes and moves to Done, the lit row lets
  go; move the pointer a little and the row now under it lights. Sorted by From, a row whose source changes (one
  needing attention, after **Another Source**) moves within its heading to its new place - that's expected, since its
  source changed, never as its progress moves. Say if anything else moves under a still pointer (in Requests' own
  order and sorted by Album), or if a row stays lit after the rows moved.
- **974 The selection stays on its download.** **Not done yet.** Click a downloading row: it's selected and the line
  above the status bar says who and where from. Wait until it finishes and moves under Done: it's still the selected
  row, in its new place (the line above the status bar goes, as it does for a Done row). The same sorted by Album.
  Choose Active while a Done row is selected: it's let go.
- **975 The note under its row.** **Not done yet.** On a row needing attention with a note ("Next: …", or why it
  stopped in red): the note is under the row's cells, inside the row - on its stripe, in the selection's purple when
  it's selected, lit with it under the pointer, dimmed with it while it's being cancelled. It runs from the album's
  name to the end of the Speed column, wrapped whole; hide Speed and it runs to the end of Progress. A row with no
  note is as tall as the others. Change **View > Row Size**: the rows grow (Small 34 with a 22 cover, as before),
  the note still under its cells.
- **976 Sideways beside the panel.** **Not done yet.** In a window 1280 wide, open the side panel (Info, ⌘I):
  Requests doesn't squeeze its columns - it scrolls sideways, the headings and the rows together, and scrolling down
  keeps the headings put. Scroll sideways over a lit row: it lets go. Hide From and Speed, and widen the window (to
  about 1410) or hide the sidebar (⌃⌘S): it fits, with nothing to scroll. Close the panel: it fits in 1280 with every
  column shown, as before.
- **977 Everything as before.** **Not done yet.** A row's buttons do what they did: Cancel (asking first with Confirm
  before cancelling on), Leave, **Another Source**, **Same Source Again** in its •••, a done row's **Play** (it plays
  at once, in the click) and **Open**. Its right-click has the same actions. Double-click a done row (away from its
  buttons): its album opens; Return opens the selected done row; on any other row neither does anything.
  Double-click a done row's cover: the cover opens, and the album doesn't open behind it (850). ↑ ↓ Home End
  move the selection; type "ok" quickly and the first album starting so is selected; Escape lets it go, and so does a
  click on the empty space under the last row. The toolbar (Search Soulseek, All | Active | Done, Clear Done) and the
  status bar's counts and speed are as before. Rest the pointer on a cut-short artist or source: its whole words show.
- **978 VoiceOver.** **Not done yet.** With VoiceOver on (⌘F5): each heading is read on its own (Album, Artist,
  From sorting, read as buttons), and each row is one element read as before - everything it shows, who asked and
  which try - with its actions (Cancel, Another Source, Play, Open, Show Cover Full Screen) in VoiceOver's actions.
  A done row is read as a button and VO-Space opens it. On a row that isn't done (downloading, waiting, needing
  attention), VO-Space: say what it does now - it should do nothing, as the row isn't a button - and whether, before
  this build, VO-Space on such a row ever selected it (it may have, through the click the row took then). If it did
  and you miss it, say so.
- **979 The phones.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): Requests is as
  before - the cards, their order, their buttons, the purple Another Source on the one the board marks - nothing on
  a phone changes.
- **980 The line beside Album stays where it's let go, and widening Album in a wide window doesn't make a narrower
  one scroll.** **Not done yet.** At Small (**View > Row Size**), in a window 1280 wide with the side panel open (Info,
  ⌘I), so Requests scrolls sideways. Drag the line between Album and Artist about 40 to the right and let go: it stays
  where you let it go - Album wider, Artist narrower - and the table is no narrower for it (it scrolls as far, or a
  little further); it doesn't jump back. Drag it back to the left as far as it goes: Album stops at its narrowest and
  the line stays there. Then with VoiceOver on (⌘F5), find Album's heading and adjust it wider, as **Sidebar width**
  adjusts (921): the line moves 10 points a step and stays. Close the panel: Album fills what's left. Now make the
  window as wide as the screen, the panel still closed, so Requests doesn't scroll, and drag the same line about 40
  to the right, then about 40 back to the left: each time the line stays where you let it go. Make the window 1280
  wide again: Requests fits with no sideways scroll, and with the panel open it scrolls no further than it did at
  the start - not hundreds of points. Last, make the window as wide as the screen again and widen Artist: drag the
  line between Album and Artist about 40 to the left. Then narrow the window slowly until Requests scrolls sideways:
  it starts to scroll about 40 points sooner than before, Artist's 40. That is the app doing what it should - a
  column you widen stays that wide, so a narrower window may then scroll. Say if the line ever jumps back after you
  let go, or if a narrower window scrolls further than the columns you widened account for.
- **981 Dragging a line while scrolled sideways.** **Not done yet.** With the side panel open as in 980, scroll
  Requests sideways part of the way, then drag the line between Artist and From (or From and Progress) slowly
  across. Say what happens: does the line stay under the pointer as you drag? Does the table itself move sideways
  while you drag - or does only the line move? Let go: does the line stay where you let it go?

#### Search's columns (982-991)

Search's table on the Mac now has the headings every other Mac list has, and its rows light as theirs do: its column
lines drag, its columns hide, and a column's width is kept on this Mac - but its headings don't sort, so the results
stay ranked (see **Columns** in [The Mac app](#the-mac-app), and **On the Mac** in [Search](#search)). The rows are
still Search's own, the phone's list drawn as a table, so everything a row does is as before. Any deadwax; the Mac on
macOS 15 or later; a window 1280 wide or more. Search for something with plenty of results (an artist with albums in
your library and more on MusicBrainz, such as "portishead"), on All. **Not verified anywhere yet**: none of this has
run on a Mac - the builds compile and the tests read the source, but how the headings drag, hide and give way, and how
the rows light, are only seen on James's Mac.

- **982 Drag and hide.** **Not done yet.** Drag the line between Name and Kind: both change width as you drag, and
  stay where you let go; the lines between Kind, Artist, Year and In Your Library drag too, and none beside the
  buttons. Right-click the headings: **Kind**, **Artist**, **Year** and **In Your Library**, each ticked, then a line
  and **Reset Columns** - no Default Order. Untick Kind: it goes and Name takes the room. Open **View > Columns**: the
  same, Kind unticked. Tick Kind back from there: it returns. **Reset Columns** puts the widths back and shows every
  column. Hide Year, then quit and reopen: Year is still hidden, and a width you dragged is as you left it.
- **983 A hidden column stays hidden.** **Not done yet.** Hide In Your Library, then make the window as wide as the
  screen: it stays hidden, and Name takes its room. Show it again from the headings' right-click.
- **984 Giving way, and coming back.** **Not done yet.** In a window 1280 wide, every column shows. Make the window
  880 wide: the year, then the kind, then the artist give way, leaving Name, In Your Library and the buttons, and
  nothing scrolls sideways. Widen it again: they come back, the artist first. Back at 1280, open the side panel (Info,
  ⌘I): the same three give way; close it: they're back. At 880, right-click the headings and open View > Columns:
  only In Your Library is offered (and any column you hid, unticked) - not the three away for room. Then, at 1280
  with the panel closed, drag the line between Name and Kind about 80 to the left - Kind widens - and narrow the
  window slowly: the year gives way about 80 points sooner than before, as a column you widen keeps its width.
  **Reset Columns**. Then Name held: in a window 880 wide, drag the line between Name and In Your Library about 80 to
  the left (In Your Library widens). Widen the window to 1280 and open the side panel: the table scrolls sideways a
  little. Drag the same line about 80 to the right and let go: Name stays that wide. Close the panel and narrow the
  window slowly: the year gives way at a window about 1185 wide, where with Name not held it went at about 1105.
  That's the app doing what it should - Name is kept as wide as you let it go while the table scrolled. Drag
  the line between Name and Kind a little (or choose **Reset Columns**): Name is let go, and the year comes back.
  **Reset Columns** afterwards.
- **985 A click on a heading does nothing.** **Not done yet.** Click **Name**, **Kind**, **Year** and **In Your
  Library**: no arrow, and the rows don't move - Top results first, then each section, as ranked. The status bar
  names no order.
- **986 Rows light, and let go.** **Not done yet.** Move the pointer down the table: each row lights faintly as the
  pointer passes, the stripes showing again behind it - never the selected row, never Top Results or a section's
  heading, never a "Searching…" line. Open a song's albums with its triangle: each album under it lights too. Rest the pointer on a row and scroll with the wheel without moving it: the row that lit doesn't stay
  lit. Click in the sidebar's search, rest the pointer on a row so it lights, and type other words without moving
  the pointer: as the new results come in, the lit row lets go, and moving the pointer lights the one now under
  it. With a row lit, press ↓ until the table scrolls, then change **View > Row Size**: it lets go each time. Say if a
  row stays lit after the rows moved under it - except when a note appears above the rows or a song's albums open
  above the pointer: the old row can stay lit then until the pointer moves, as the guide says.
- **987 Top results, a song's albums and the buttons, as before.** **Not done yet.** Top results first, then Artists,
  Albums and Songs, each with its heading; a MusicBrainz song's triangle opens its albums under it, in by a cover's
  width. **Play** plays at once, in the click; **Open** opens your album or artist; **Get** opens the page of an album
  you don't have. Double-click a row away from its buttons: its first button's. Double-click a button: only that
  button's. A right-click is the row's •••; a click on a cover opens it full size. **Search Soulseek by Hand…**, the
  kinds and the status bar's counts are as before.
- **988 The keys, as before.** **Not done yet.** Click a row, then type the first letters of another row's name
  quickly: that row is selected. Escape: it's let go. Select a row and click the empty space under the last row: let
  go. In the sidebar's search, press ↓ (or Return once results are in): the first row is selected and ↑ ↓ Home End
  move from there.
- **989 Sideways, past the least.** **Not done yet.** Open the side panel (Info, ⌘I) and narrow the window until
  Search scrolls sideways - once Name at its least, In Your Library and the buttons no longer fit (about 530 points of
  page at Small with nothing widened; if the window won't go that narrow, first widen In Your Library by dragging the
  line between Name and it to the left): the headings and the rows scroll together, and scrolling down keeps the
  headings put, as before. Rest the pointer on a row so it lights, and scroll sideways without moving it: the row lets
  go, as it does for a scroll down. Scroll part of the way sideways, then drag the line between Name and In Your
  Library slowly about 40 to the right. Say what happens: does the line stay under the pointer as you drag? Does the
  table itself move sideways while you drag - or does only the line move? Let go: it stays where you let it go and
  doesn't jump back. Close the panel: the table fits again. Say if the line ever jumps back after you let go. Then,
  with the panel closed, search for something with a long list of results (an artist with many albums and songs, on
  All), scroll down a way, and drag a column line slowly back and forth: say whether the line keeps up with the
  pointer, or lags behind it. **Reset Columns** afterwards.
- **990 VoiceOver.** **Not done yet.** With VoiceOver on (⌘F5): each heading is read on its own - Name, Kind, Artist,
  Year, In Your Library - as a heading, not a button; on Kind, VoiceOver's adjust widens or narrows it 10 points at a
  time. Each row is read as before, its buttons its actions.
- **991 The phones.** **Not done yet.** On Green Anole, then on Ethan's phone (or "not done yet"): Search is as
  before - the chips, the list, its rows and what a tap on each does - nothing on a phone changes.

#### Choosing a pressing after typing in the sidebar (999-1002)

On the Mac, an album opened from Search's results stays in front when something opens over it or the cursor moves:
before this build, typing in the sidebar's search box and then choosing a pressing on the album sent you back to the
results. Typing - or Return - still shows Search's results, as before (see **The sidebar** in
[The Mac app](#the-mac-app)). Mac only: nothing on a phone changes. Any deadwax; the Mac on macOS 15 or later; an
account with Get albums. **Not verified anywhere yet**: none of this has run on a Mac - the builds compile and the
tests read the source, but when the box gives up the cursor is only seen on James's Mac.

- **999 Choosing a pressing after typing.** **Not done yet.** Type in the sidebar's search box - don't press Return.
  As the results show, click **Get** on an album you don't have: its page opens. Click **Pressing** and pick one: the
  album stays in front with that pressing chosen. If the album still vanishes, say at which moment - as Pressing
  opens, as you pick, or as it closes.
- **1000 After Return.** **Not done yet.** The same after typing and pressing Return at once, before the results show
  (the cursor stays in the box): **Get**, **Pressing**, pick one - the album stays. And again after pressing Return
  once the results show (the first result is lit): the album stays.
- **1001 Other windows over the album.** **Not done yet.** Typing as in 999, open an album from the results - one you
  don't have with **Get**, and one of yours with **Open**. On each, open the cover full size and close it: the album
  stays. On yours, **Add to a Playlist…** in its toolbar, then close what it opens: it stays. Click into another
  text box - the search words of the side panel's **Sources** (from **Get the Album**), or a box of **Edit an Album**
  under Manage, coming back to Search with ⌘2: the album is still there.
- **1002 The search box itself.** **Not done yet.** With an album open from Search, click into the sidebar's search
  box, or press ⌘F: the album stays until you type. Type a letter: Search's results for the new words show, as before.
  On Albums, with words in the box, click into it: Albums stays in front until you type (before this build Search's
  results showed).

#### The search box lets go when a page opens (1003-1006)

On the Mac, a page opened from Search's results takes the cursor out of the sidebar's search box, so its keys are the
page's own: before this build, after typing in the box and clicking **Get**, the box kept the cursor - Escape emptied
your search words, and the arrows and typing went into the box. Nothing takes the keyboard in the box's place: the
album is as an album opened from Albums is, its list waiting for a click. Going back doesn't put the cursor in the box
again (see **The sidebar** in [The Mac app](#the-mac-app)). Mac only: nothing on a phone changes. Any deadwax; the
Mac on macOS 15 or later; an account with Get albums. **Not verified anywhere yet**: none of this has run on a Mac -
the builds compile and the tests read the source, but where the keyboard goes is only seen on James's Mac.

- **1003 Escape on an album from Search.** **Not done yet.** Type in the sidebar's search box - don't press Return.
  Click **Get** on an album you don't have: its page opens, and the box no longer shows the cursor. With the side
  panel closed, press Escape: nothing happens - your search words are still in the box and the album stays in
  front, as on an album opened from Albums (going back is ⌘[ or the bar's Back). Say if Escape takes you back to the
  results instead. With the side panel open, Escape closes the panel, as on any page.
- **1004 The album's keys.** **Not done yet.** On that album, before any click, ↑ ↓ move nothing and typing goes
  nowhere - the box's words don't change. Click a song: ↑ ↓ move the selection, and typing a song's first letters
  quickly selects it - as on an album opened from Albums.
- **1005 Back, and Forward.** **Not done yet.** Go back to the results (⌘[ or the bar's Back): the cursor isn't in
  the search box, and typing goes nowhere until you click the box or press ⌘F. Click the box, then press ⌘]
  (Forward): the album opens again, and the cursor leaves the box, as it did for **Get**. Go back, click the box and,
  with a song playing, choose **Go to Album** in the player bar's •••: its album opens, and the cursor leaves the box
  the same way. Go back, click the box and type: the search changes, as before.
- **1006 The box on purpose.** **Not done yet.** With an album open from Search, click into the search box: it takes
  the cursor. Escape there empties the words (the box's own Escape, as before), and the album stays until you type.

## What it can't do yet

These are the web app's for now - open deadwax's address in a browser for them, since nothing in the app takes you
there. Looking after deadwax isn't among them any more: every managing tool is the app's own (see [Manage](#manage)).

- **The visualizer**: it stays the web app's, on a desktop.
- **The page following an artist** whose albums [Move albums](#managing-an-artist) moved to their name now.
- In **Search**, an artist you don't have's page lists their albums, without their description or links. A search
  of what's downloaded while deadwax can't be reached isn't built: offline, Search keeps a list already drawn, and
  new words wait for deadwax.
- **Home** and **pins** - and so Home's Arriving: outside Requests, the tab's badge is the phone's only sign of a
  download on its way.

## When something goes wrong

| what you see | what to do |
| --- | --- |
| **"Couldn't reach deadwax at ..."** on the address screen | Check the address, and that the phone is on your home Wi-Fi or WireGuard. If you said no to the local network question, turn deadwax on in the iPhone's Settings > Privacy & Security > Local Network. |
| **"Can't reach deadwax. Check you're on the right network (or your VPN is on) and try again."** as the app opens | The same: the phone's network, or deadwax itself. **Try Again**, or **Change Address** if deadwax has moved. What failed, for whoever runs deadwax, is folded away under it. |
| **"Something went wrong on the server - try again in a moment."** as the app opens | deadwax answered, with an error. **Try Again**; if it lasts, deadwax's log says why. |
| Sign in: **"That user name and password didn't work."** | Your Navidrome user name and password, as on the web app. |
| Sign in: **"Too many tries for ... - wait ... seconds and try again."** | deadwax holds off so Navidrome doesn't lock the account. Wait, then try again. |
| Sign in: **"Navidrome isn't answering, so deadwax can't check your password right now - try again in a moment."** | deadwax signs people in through Navidrome, and Navidrome is down, or deadwax can't reach it. Check that Navidrome is running, then sign in again. |
| Sign in: **"deadwax can't reach the music server, so nobody can sign in just now. Tell whoever runs deadwax."** | deadwax hasn't been told where Navidrome is, or the address it has can't be used. Whoever runs deadwax sets it in [Navidrome settings](configuration.md#navidrome-settings--connections); what's wrong is folded under "For Whoever Runs deadwax". (A deadwax older than 2.0.4 says "Something went wrong on the server - try again in a moment." here instead.) |
| The sign-in comes up over the app, with a reason ("Your sign-in ran out after 30 days without use - sign in again.") | Sign in again. The music plays on underneath. |
| Library: **"Your music isn't available right now"** (an admin sees **"Can't reach Navidrome"**) | deadwax can't reach Navidrome. Check Navidrome is running, then **Try Again**. |
| Library: **"Your music isn't available yet"** (an admin sees **"Connect Navidrome"**) | deadwax hasn't been told where Navidrome is. An admin's **Set Up Navidrome** opens Server settings' Connections page over the Library: fill in Navidrome's address, user and password, **Save Changes**, and the Library fills once Navidrome answers ([Set up Navidrome](#set-up-navidrome)). |
| Server settings: **"Not saved: …"** | deadwax refused the whole save, naming each setting and what's wrong with it - nothing was saved. Every change is still there to put right; then **Save Changes** again. "Type the password again to go with the new address" (or the API key) means an address changed without its secret: type it on the same page. |
| Server settings: **"deadwax may have finished this - looking again"** | The save's answer never reached the phone (it locked, or the network dropped). The settings are read again: what was saved is no longer marked Unsaved, and only what still differs stays to save. If they can't be read, the bar says so with **Try Again**; **Discard** gives up on the save's outcome and shows the settings as they are. |
| A row of Settings > Manage opens a page saying **"This page needs a permission an admin hasn't given you"** (People: **"Only an admin can open People - it comes with being a Navidrome admin."**) | An admin took that permission away since deadwax last told the app (or, for People, Navidrome no longer has you as one of its admins). Pull down on Settings: the row goes. Ask an admin if you need it. |
| People: **Unlock People** again, after it was unlocked | deadwax forgets an unlock 15 minutes after it was last used, and when you tap Lock - this is that. Type your Navidrome password and **Unlock** again. See [People](#people). |
| People: **"That isn't the password you signed in to deadwax with - if you've changed it since, sign out and in again."** | Unlock wants the Navidrome password this phone signed in with. If you changed it elsewhere since, sign out of the app and in again with the new one, then unlock. |
| People: **"That's a lot of changes in a minute - wait … seconds and try again."** | deadwax takes ten changes a minute from each admin, so a slip can't run away with Navidrome's accounts. Wait as long as it says. |
| People: **"deadwax may have finished this - looking again"** | The change's answer never reached the phone. People is read again: the list says whether it went through - check before trying again. Nothing is sent again by itself. |
| People: **Make Account**, **Reset Password** or **Remove** stays dimmed | What's typed breaks a rule (said under the fields), Remove's name isn't typed exactly, another change is out, People is being read again after one, or deadwax can't be reached. |
| Edit album: **"deadwax can't find this album's folder: …"** | No folder in deadwax's library is matched to the album, or none has its name. **Choose the Folder** and pick it yourself - or, if it was only just filed, **Look Again** in a moment. See [Edit album](#edit-album). |
| Edit album: **"deadwax may have finished this - looking again"** | The Apply's answer didn't reach the phone (locked too long, or the connection dropped); deadwax carried on regardless. The sheet reads the folder again: check What Apply does - often "Nothing to change." - before applying again. |
| Edit album's **Apply** stays dimmed | What Apply does is still being worked out (or a release's tracklist is loading), there's nothing to change, or deadwax can't be reached. |
| Edit tags' **Apply** stays dimmed | A field says in amber what's wrong with it, What would change says "Nothing to change", it's still being worked out - or Release is applying or saving a cover, and Edit tags waits for it. |
| Edit album's **Delete Permanently** stays dimmed | deadwax is still reading what's in the folder ("Checking what's in there…"), or couldn't ("Couldn't read that folder." - **Look Again**); another write is running, or the folder is still being read again after one; or deadwax can't be reached. |
| Delete album: **"Couldn't delete it."** after "deadwax may have finished this - looking again" | The delete's answer never reached the phone, and the library read again still has the folder: it wasn't deleted. What's in it has been read again - **Delete Permanently** to try again. |
| Edit album's **Get Cover**, **Get CD Art** or **Get Lyrics** stays dimmed | Another write is running (an Apply, a cover, another Get), the folder is still being read again after one, or deadwax can't be reached. Wait for it; after "Couldn't read the library.", **Look Again**. |
| Get CD art: **"No CD art on the Cover Art Archive for this release - a fanart.tv key in Server settings adds another source."** | Nobody has uploaded a picture of this pressing's disc. A fanart.tv key ([Server settings](#server-settings) > Connections) lets deadwax look there too; then **Look Again**. |
| Get lyrics: **"… 2 failed - try again."** | LRCLIB didn't answer for those tracks just then (it's busy at times). Tap **Lyrics · …** to ask again: only the tracks still without lyrics are asked. "Not on LRCLIB" is LRCLIB having none - asking again won't change it. |
| Edit album's Tags: **"Couldn't read the files."**, with **Look Again** | deadwax couldn't read the folder's files just then - the disk asleep, or the folder moved. **Look Again**; if the album was just applied with a new release, its files were renamed, so go back to Tags and choose them again. |
| Library: **"Couldn't update this list - showing it as it was."** | deadwax didn't answer just then. ••• > Refresh to try again (pull down, on a list opened from the •••). |
| An album's page: **"This album isn't here any more - it may have been moved or deleted."** | Go back, and ••• > Refresh in the Library to bring it up to date. |
| An artist's page: **"This artist isn't here any more - their albums may have been moved or deleted."** | The same: go back, and ••• > Refresh. |
| An artist's page: **"Plays 2 of the 5 albums you have - the rest didn't load"**, or **"Couldn't load their songs."** | deadwax didn't send those albums' songs just then. **Try Again** under it; Play and Shuffle meanwhile play the albums that came. |
| A song's line says **"The connection dropped while this song was loading"**, or the next song's says **"Skipped "..." - it wouldn't play"** | The app asks for a song once more after a moment, then goes on past it. Check the phone's network. |
| **"This device couldn't play this song's audio"**, or **"Skipped "..." - this device couldn't play its audio"** | The file is damaged, or in a form iPhones can't play. Try it on the web app; an admin finds the details in Settings > This Phone > Debug > Playing. |
| Info's Normalization: **"Not this time - the album's volume couldn't be checked"** ("the song's" for a song levelled on its own) | deadwax is older than 2.1.1, or didn't answer in time. The song plays as it is; with 2.1.1 or later, the album's next play is levelled. |
| Lyrics: **"Couldn't load the lyrics."** | deadwax, or Navidrome behind it, couldn't give them just then: **Try Again**. If it's every song, deadwax may be older than 2.1.5, which has no lyrics for the app (an admin sees why, folded under it). |
| Lyrics: **"This song isn't here any more - it may have been moved or deleted."** | Navidrome no longer has the song the queue names (a rescan moved it). Play it again from its album. |
| A playlist has no **Edit**: "Only Sam can change this playlist." | It's Sam's: only they can change it. A playlist from a file, or one of more than 2,000 songs, says why there's no Edit too - change those in Amperfy or Navidrome. |
| Edit: **"This playlist changed in another app while you were editing it - here it is now. Your changes weren't saved."** | It was changed elsewhere after you tapped Edit, so nothing was saved. Tap Edit and make your changes again on the playlist as it is now. |
| Edit: **"The songs were saved, but Navidrome didn't take the name, description or sharing."** | Edit stays open: **Done** again saves the rest. |
| Edit: **"Saved - but Navidrome didn't answer when deadwax asked for the playlist again."** | It's saved. **Done** again, or **Cancel**, and the page asks for it again. |
| The app's notice: **"Couldn't add to Late night."** and why | An add you'd closed Add to a playlist on was refused, or its answer didn't come back. Try again: if the songs did get in, it asks before adding them twice. |
| **Lyrics** is dimmed | The song has none - none on LRCLIB, or none fetched yet (**Get Lyrics** in the album's [Edit album](#edit-album) > Lyrics, or Library care's lyrics, for someone who can edit albums). Offline, "Lyrics - not on this phone": none were kept for it, which happens to a song downloaded with app 0.3 until the app has been opened with deadwax in reach. |
| The EQ's correction picker: **"Something went wrong."**, with **Try Again** | deadwax answered with an error. If it's every search, deadwax may be older than 2.1.7, which has no AutoEq for the app (an admin sees why, folded under it). |
| Search: **"Searching for more isn't working right now - try again in a few minutes."** (or **"Too many searches just now - try again in a moment."**), or an album you don't have says **"This album's details can't be loaded right now - try again in a few minutes."** | MusicBrainz is away, or turning searches away, for a while - it does, for minutes at a time. Your library's rows are still there; **Try Again** in a minute. **"That took too long."** is the same, MusicBrainz slow enough that the phone stopped waiting. [The troubleshooting page](troubleshooting.md#the-apps-search-says-it-cant-search-for-more-or-keeps-searching) has the rest. |
| Search: an album you don't have shows an **empty square** for its cover | Its cover comes from the Cover Art Archive through deadwax, which needs deadwax 2.1.24 or later - see [the troubleshooting page](troubleshooting.md#the-iphone-app-shows-no-cover-for-an-album-you-dont-have). |
| Choose a source: **"slskd is not connected to the Soulseek network, so it cannot search"** (or **"Downloads aren't working right now."**), with **Try Again** | slskd isn't logged in to Soulseek, or deadwax can't reach slskd. Whoever runs deadwax checks Connections, at the top of Settings > Manage > [Server settings](#server-settings) - [troubleshooting](troubleshooting.md#a-search-fails-with-not-logged-in-or-slskd-refused-it) has the rest - then **Try Again**. |
| Choose a source: **'Nothing lossless found for “…”.'** | Your Format is Lossless only, which leaves out every copy that isn't. Change it in Settings > Getting Albums, or **Search Again** with other words. |
| Choose a source, with **Pick the Best Source for Me** on: **"No close match that passes your filters - choose a source yourself."** (or **"You already have part of it - …"**, **"Part of it is already downloading - …"**) | Nothing through the chips scored 75% or more, or the pressing is partly here or on its way, so nothing was picked: choose one yourself. Clearing a chip, or a lower quality floor in Settings > Getting Albums, lets more through. [The troubleshooting page](troubleshooting.md#get-shows-downloads-arent-working-right-now-or-nothing-to-choose-from) has the rest. |
| **Join This Download** says **"That download has been cleared from the list since - get it again."** (or that it has finished, failed or been cancelled) | The download moved on after the line was drawn. Get the album again: the line then says what's true now. [The troubleshooting page](troubleshooting.md#join-this-download-says-the-download-has-finished-failed-or-been-cancelled) has the rest. |
| **Join This Download** says **"deadwax didn't answer in time, so you may have joined it anyway. …"** (or **Add to My Library**, **"… it may have been added anyway. …"**) | The phone waited a minute with no answer - a join waits for any other Get of the album to reach its source, and an add stars the album in Navidrome before it answers, so a slow slskd or Navidrome (or the connection dropping) does this. It may well have gone through: look in Requests (or Your albums) in a moment, and if it isn't there, tap it again - a second Join or Add does no harm. |
| Choose a source, with **Pick the Best Source for Me** on: **"deadwax went out of reach as the sources came in - choose a source yourself once it's back."** | The phone lost deadwax just as the answer came, so nothing was got for you - a Get then would close onto a Requests that can't show it - and nothing is got later by itself. Once deadwax is back, tap a source's **Get**. |
| Settings > Getting Albums: **"deadwax can't keep these: its database isn't writable."**, or a choice going back with **"Not saved. …"** | deadwax keeps the three in its database. Whoever runs deadwax checks `DB_PATH`, and that its folder can be written as `PUID`/`PGID`, then restarts the deadwax container - the choices in hand still apply to a Get meanwhile. |
| A Get's row under Needs attention says **"didn't start"** and **"It's already downloading."** (or **"…already in your library."**) | It was got - by you elsewhere, or by someone else - after the sheet searched. It's already in Requests, or already yours; **Clear Done** takes the refused row away. |
| A Get's row under Needs attention says **"no answer"** and **"deadwax didn't answer in time, so this may have started anyway."** | The person sharing it took more than ten minutes to be reached, or deadwax was stuck. Look under Waiting and Downloading - it may be there - and if it isn't, get it again. **Clear Done** takes the row away. |
| An album you don't have says **"Getting albums is off for you - ask an admin."** where Get the album goes | With logins on, an admin gives **Get albums** in [People](#people) (on their phone, or the web app's). Open Settings afterwards, so the phone asks deadwax again. |
| An album stays on **"Waiting for Wi-Fi"** (on the Mac, **"Waiting for Wi-Fi or Ethernet"**) | Download over is Wi-Fi only (Settings > Downloads): join a Wi-Fi network that isn't a phone's hotspot, with Low Data Mode off - or choose Wi-Fi and cellular. On the Mac it's **Wi-Fi or Ethernet Only**: join a Wi-Fi network or plug in a cable, not a phone's hotspot - or choose **Any Connection**. |
| **"Waiting for room - the storage limit is reached"** | Raise the Storage limit in Settings > Downloads, or remove something there (largest first). |
| Your library's albums stay on **"Waiting for the phone to charge"** (on the Mac, **"…the Mac to charge"**) | Only while charging is on (Settings > Downloads, under Download your library): plug the phone in, or turn it off. Albums you download yourself don't wait for it. On a Mac it waits only while the Mac is on battery: plug it in. A Mac with no battery (a Mac mini, an iMac, a Studio) counts as always plugged in, so it never waits there. |
| Your library didn't download with the app closed | iOS decides when the app runs in the background, and may not for hours; Background App Refresh off (the iPhone's Settings > General) or Low Power Mode stops it, and so does swiping deadwax away in the app switcher. Opening the app checks and downloads at once. Settings > This Phone > Debug > Your Library > In the background (an admin's) says whether iOS ran it. |
| **"Waiting for space on this phone"** (on the Mac, **"…on this Mac"**) | The phone itself is full: make room in the iPhone's Settings > General > iPhone Storage. On the Mac, its disk is: make room (System Settings > General > Storage). |
| **"2 songs didn't download"**, with why ("The copy kept arriving the wrong size.", "This song isn't on deadwax any more.") | **Try Again** in Settings > Downloads. If it keeps failing, the file on the server may be damaged: play it on the web app. |
| **"Can't keep this song: the copy on the server is damaged."** | Three copies of its file on deadwax failed the sound check (bytes after the end of the music, or damage inside), so the app has stopped downloading it. Whoever runs deadwax replaces the file (get the album again from another source); the next time the app opens with deadwax in reach, it sees the new file and downloads it by itself, if its size changed; otherwise **Try Again**. **Try Again** in Settings > Downloads downloads the same file afresh, up to three more times. Tags in a good file (a big cover, ID3v1 or APEv2 after the music) are not damage. |
| **"The copy didn't pass its sound check."** | Its last copy failed the sound check, but not three times, so the app tries again the next time it opens - or **Try Again** in Settings > Downloads now. A file that fails three times says "Can't keep this song: the copy on the server is damaged." instead. |
| Settings > Downloads: **"This phone couldn't read its downloads - close deadwax from the app switcher and open it again."** (on the Mac, **"This Mac couldn't read its downloads - quit deadwax and open it again."**) | Downloads are off until the app opens again; nothing is deleted, and downloaded songs stream meanwhile. If it lasts, the phone (or the Mac) may be nearly full. |
| **"Not on this phone - it plays once deadwax is back."** | The song isn't downloaded and deadwax can't be reached. Download what you want offline before you go. |
| The beep album isn't found | Make it with `make-test-album.py` into your music library (see "What you need"), let Navidrome scan it, then Check again in Settings > This Phone > Debug (an admin's). |
| **"Untrusted Developer"** when opening the app | The iPhone's Settings > General > VPN & Device Management > your Apple ID > Trust. |
| The app won't open at all after a week | The free install ran out. Run `install.sh` again: nothing on the phone is lost. |
| install.sh: **"No paired iPhone the Mac can reach now"** | Connect the cable and unlock the phone (or turn on Connect via network in Xcode, with the Mac and the phone on the same Wi-Fi), then run it again. |
| install.sh: **"Xcode has changed ios/Deadwax.xcodeproj here"** | A team was picked in Xcode's Signing & Capabilities. Run `git checkout ios/Deadwax.xcodeproj`, keep the team in `ios/Config/Local.xcconfig`, and run install.sh again. |
| install.sh: **the build failed** with a signing or profile error | The first install has to come from Xcode with the cable (step 5 of "Once"). After that, the script renews the signing by itself. |
| install.sh: **Xcode knows no Apple ID** | Add it in Xcode > Settings > Accounts, then run the script again. |
| A free account says it can't install more apps | A free account can have only 3 of its own apps on the phone at once. Delete one you don't need. |
| The Mac app: **"Couldn't reach deadwax at ..."** on the address screen | On macOS 15 or later, if you said no to "find devices on your local network", turn deadwax on in the Mac's System Settings > Privacy & Security > Local Network, then quit deadwax and open it again (macOS 14 has no such switch). Otherwise the same as on the phone: the address, and that the Mac is on your home network or WireGuard. |
| The Mac app: macOS says deadwax **can't be opened**, or that it **can't check it for malicious software** | Open System Settings > Privacy & Security, and under the message about deadwax choose **Open Anyway**. An app built and signed on your own Mac isn't expected to be stopped - say so if it is. |
| The Mac app asks you to sign in **every time it opens** | Its sign-in can't be kept in its folder (see [Where the Mac keeps your sign-in](#where-the-mac-keeps-your-sign-in)). Check the Mac's disk isn't full; then, with deadwax quit, delete `~/Library/Containers/net.lizardlounge.deadwax/Data/Library/Application Support/deadwax/sessions` and sign in again - it's made afresh. If macOS asks whether "Terminal" would like to access data from other apps, **Allow** is right: it's deadwax's own folder. |
| The Mac app: **Import EQ File…**, the EQ's **Import…**, Open With or a file dropped says **"deadwax couldn't read this file."** for a `.txt` you can open in TextEdit | The Mac app is meant to be allowed to read the file you choose in the Open panel, open with it or drop - say so, with any words under it. Meanwhile **Paste** brings it in: open the file in TextEdit, Select All, Copy, and Paste on the EQ page. |
| The Mac app: Export…'s **Save the Whole Curve…** (or the Correction Alone) puts no file where you saved it | The Mac app is meant to be allowed to write the file you save in the Save panel - say so. Meanwhile **Share the Whole Curve** hands the same file to AirDrop or Mail. |
| The Mac app **quits the moment it opens**, after a new build | macOS throws out an app whose menus have one key twice. Say so, with the build - deadwax's menus were checked against macOS's own, but only a Mac can show it. Meanwhile install the build before it. |
| The Mac app: **Edit > Copy** stays dimmed in the event log with lines selected | Copy answers for the lines once the list has the keyboard: click another line (clicking the same one again changes nothing). If a text field has the cursor (the sidebar's search, say), Copy is that field's - press Tab or click away from the field, and Copy is the lines' again. Meanwhile right-click a line for its own Copy. |
| The Mac app: **File > Save changes** (⌘S) stays dimmed on Server settings | It's on only with something changed and not yet saved, deadwax in reach, no save on its way, and Server settings' page in front - not with another sheet over it. The bar's **Save Changes** says the same: if that's on and ⌘S isn't, say so. |
| The Mac app: closing its window **stopped the music** | Closing the window is meant to leave the music playing (check 421) - say so, and whether it happens every time. Meanwhile keep the window open, or minimised (⌘M), while you listen. |
| install-mac.sh: **"There's no ios/Config/Local.xcconfig"** or **"has no team id in it"** | Run `ios/scripts/install.sh` once - it offers to write the file from the teams Xcode knows - or copy `Local.xcconfig.example` beside it and put your team id in it (step 4 of [Once](#once)). |
| install-mac.sh: **"Only … free. A build of the Mac app needs about 4 GB free"** | Free some space - emptying the Trash, or deleting `~/Library/Caches/deadwax-build-mac`, which only makes the next build start afresh - and run it again. |
| install-mac.sh: **the build failed** with a signing or certificate error | Xcode has no Apple Development certificate for your team yet: Xcode > Settings > Accounts, select your Apple ID, **Manage Certificates…**, **+** > **Apple Development**. Then run it again. The whole log is `~/Library/Caches/deadwax-build-mac/last-build.log`. |
| install-mac.sh: **"The new app wasn't signed as the Mac app must be"** or **"The new app's bundle id is …"** | Something changed the Mac's build settings in `ios/Config/Base.xcconfig`; `xcrun python3 ios/scripts/check_project.py` says what. Nothing was installed: the deadwax.app in ~/Applications is as it was. |
| install-mac.sh: **"deadwax couldn't be asked to quit"** | macOS didn't let Terminal control deadwax. Quit deadwax yourself (deadwax > Quit deadwax) and run `install-mac.sh --no-pull`, or allow Terminal to control deadwax in System Settings > Privacy & Security > Automation. |
| install-mac.sh: **"deadwax didn't quit within 20 seconds"** | deadwax may be asking something in its window. Look, quit it yourself, and run `install-mac.sh --no-pull`. It's never quit by force. |
| install-mac.sh: **"Not installed: Xcode signed this build with a provisioning profile…"** | The Mac app is signed with no profile so that it never runs out; one added after all would stop it opening on the date it names. Nothing was installed: the deadwax.app in ~/Applications is as it was, and deadwax wasn't quit. Run `xcrun python3 ios/scripts/check_project.py` - it names any setting in `ios/Config` that would need one. Then delete the profile it names from `~/Library/Developer/Xcode/UserData/Provisioning Profiles`, and `~/Library/Caches/deadwax-build-mac`, and run install-mac.sh again - and say you saw this. `--allow-profile` installs such a build anyway (`--yes` doesn't). |
| install-mac.sh: **"Note: Xcode signed this one with a provisioning profile, which runs out on …"** | Only with `--allow-profile`. It will stop opening on that date until install-mac.sh runs again without one. |

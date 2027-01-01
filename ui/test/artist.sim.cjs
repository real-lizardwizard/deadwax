/**
 * The artist page and the id bridge (2.0.0-player.17) - the pure rules in lib/artistPage.ts and
 * lib/idBridge.ts, compiled with the repo's TypeScript.
 *
 * What it pins:
 *
 *  - The page's id: Navidrome's artist id, or `mb:<mbid>` for one known only by MusicBrainz - and
 *    nothing else taken for a MusicBrainz id.
 *  - THE ORDER of the albums (`artistRows`): MusicBrainz's albums with what the library holds of each
 *    - by the store's word (/library/owned's folders, by group id), opened as the Navidrome album
 *    holding one of those releases, "2 editions" past one - and every album Navidrome has that no
 *    row claimed as a row of its own; newest first (2.0.12), the undated last whichever kind, then by title,
 *    then steady. An untagged rip claimed only by the ONE album of its exact title. Studio only never
 *    hides an album you have. MusicBrainz down: the albums you have are the whole list. A renamed
 *    artist's albums under either name, together.
 *  - (2.1.79) Singles & EPs: MusicBrainz's singles and EPs of theirs joined into the same list in the same
 *    order, each saying what it is; one you hold keeps its key and its album; a name claims for a single
 *    only when no album has the title and one single alone does - and on the page, the switch off to begin
 *    with, its own browse, its own wait, trouble and cut at 500, the albums' answer never touched by it.
 *  - What Play and Shuffle play: one copy of each album you have, in the page's order - MusicBrainz
 *    answered or not: what Navidrome has that no MusicBrainz row claims is one row per album the
 *    library's folders say it is, keyed as MusicBrainz's row will be, so its answer changes no key.
 *    "2 editions" counts releases, not folders. The copy opened and played: the plain edition (none,
 *    or the scan's "Standard") first, then the oldest - the same for Search's held row.
 *  - Until /library/owned answers, no row Navidrome doesn't claim says held or not.
 *  - Who the artist is on the other side: Navidrome's artist -> MusicBrainz id (its own, else every
 *    folder's agreeing word, a collaboration's ids never), MusicBrainz id -> Navidrome's artist (the
 *    one carrying it, else the folders' name, else MusicBrainz's name for an artist with no id - each
 *    only when ONE answers); and the one artist an album is credited to.
 *  - The lines: a row's, "Plays the 2 albums you have", the facts, "4 albums in your library".
 *  - The bridge's chips and lines: "Also: <edition>" for each other pressing Navidrome has (never the
 *    album showing, never one it hasn't found, at most three), "This pressing: …", the folder, and
 *    the releases of a MusicBrainz album you hold.
 *  - Starting things a few at a time (inTurns), in order, stopping when superseded.
 *  - (2.0.0-player.41) The album page's "Other pressings" chip opens the group the album's folders
 *    carry - an id as MusicBrainz writes one, lowercased - and none without one.
 *
 * And the page itself (app/ArtistPage.tsx), compiled and rendered by the small stand-in for Preact the
 * other component sims use, with Navidrome, MusicBrainz, the bridge and /library/owned answering when
 * the test says (review, 2.0.0-player.17):
 *
 *  - the albums wait for every answer (or ROWS_WAIT_MS) and are then drawn once; MusicBrainz's answer
 *    landing later keeps every key, and the copy each row opens; a Studio only re-browse keeps the
 *    rows on screen, busy, until its answer lands; nothing says "not in your library", and no Get
 *    chip is drawn, until /library/owned has answered;
 *  - Play and Shuffle drawn from the first frame wherever albums could be had, disabled until every
 *    album is in hand and the library has said which are copies of one; the albums asked for a few
 *    at a time; Play remembering every album it queues; Dummy once, MusicBrainz answering or not;
 *  - an artist opened from MusicBrainz: looked for in a fresh list of artists when an old one hasn't
 *    them; a failed look with Try again; Navidrome having none of theirs said under the buttons;
 *  - a row's lookup that answers after the page stopped showing opens nothing, and the row fades
 *    while it looks; "MusicBrainz doesn't know who this is" only once the library has had its say;
 *  - the session's answers draw a page come back to on its first frame;
 *  - the pin in the hero (2.0.0-player.18): drawn from the first frame, live only once who they are
 *    is settled - their MusicBrainz id known, or Navidrome and the library both having answered
 *    without one - and the pins have answered (or failed to), so it never reads "Pin" of an artist who
 *    is pinned; pinning them by that id (else by name and Navidrome's id), pressed when pinned by
 *    their id whatever Navidrome's id was, and not live while deadwax can't keep pins - a tap then
 *    saying why in the app's notice.
 *
 * And the artist page as the main page had it (2.0.0-player.45): lib/artistManage.ts's rules - which
 * names the library files an artist under (a collaboration's folder never theirs), In your library
 * over them, where their pictures go, About's rows (Born/Founded, dates in words), the folds, the
 * picker's and the move's rules, Needs a look's hint naming the page's button - and the page's new
 * sections, hero and managing rendered, and app/ArtistPanel.tsx's three bodies and its frame.
 *
 * Run it with:  node ui/test/artist.sim.cjs   (TMPDIR somewhere writable inside a sandbox)
 */

const { execFileSync } = require('child_process')
const fs = require('fs'), os = require('os'), path = require('path')

const UI = path.resolve(__dirname, '..')
const OUT = fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-artist-'))

execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
  'src/lib/artistPage.ts', 'src/lib/idBridge.ts', 'src/lib/artistManage.ts', '--outDir', OUT, '--module', 'commonjs', '--target', 'es2022',
  '--skipLibCheck', '--moduleResolution', 'node',
], { cwd: UI, stdio: 'inherit' })

const A = require(path.join(OUT, 'lib/artistPage.js'))
const B = require(path.join(OUT, 'lib/idBridge.js'))
const O = require(path.join(OUT, 'lib/owned.js'))
const M = require(path.join(OUT, 'lib/artistManage.js'))

//? checks that wait for promises to settle: run in turn, after what came before has settled
const later = []
const await_ = (fn) => later.push(fn)
const settle = () => new Promise((resolve) => setImmediate(() => setImmediate(resolve)))

let failures = 0
function check(label, actual, expected) {
  const ok = JSON.stringify(actual) === JSON.stringify(expected)
  if (!ok) failures++
  console.log(`  ${ok ? 'PASS' : 'FAIL'}  ${label}: ${JSON.stringify(actual)}` +
              (ok ? '' : `  (expected ${JSON.stringify(expected)})`))
}

const PORTISHEAD = '8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11'
const YE = '164f0d73-1234-4e2c-8743-d77bf2191051'
const CD = '11111111-1111-4111-8111-111111111111'
const VINYL = 'f5804905-0000-4000-8000-000000000000'
const SELFTITLED = '22222222-2222-4222-8222-222222222222'
const ROSELAND = '33333333-3333-4333-8333-333333333333'
const DONDA = '44444444-4444-4444-8444-444444444444'
const BULLY = '55555555-5555-4555-8555-555555555555'

const group = (id, title, date, more = {}) => ({ id, title, 'first-release-date': date, 'primary-type': 'Album', ...more })
const DUMMY_G = group('rg-dummy', 'Dummy', '1994-08-22')
const PORTISHEAD_G = group('rg-portishead', 'Portishead', '1997-09-29')
const THIRD_G = group('rg-third', 'Third', '2008-04-28')
const ROSELAND_G = group('rg-roseland', 'Roseland NYC Live', '1998-11-02', { 'secondary-types': ['Live'] })

const owned = (path, release, group, more = {}) => ({ path, artist: 'Portishead', album: path.split('/')[1], release_mbid: release, release_group_mbid: group, albumartist_mbids: [PORTISHEAD], ...more })
const LIBRARY = O.buildOwnedIndex([
  owned('Portishead/Dummy (1994)', CD, 'rg-dummy'),
  owned('Portishead/Dummy (1994) [20th Anniversary Reissue 180gram]', VINYL, 'rg-dummy'),
  owned('Portishead/Portishead (1997)', SELFTITLED, 'rg-portishead'),
])
const nd = (id, name, year, release, more = {}) => ({ id, name, year, coverArt: `al-${id}`, ...(release ? { musicBrainzId: release } : {}), ...more })
const HELD = [nd('nd-vinyl', 'Dummy', 2014, VINYL), nd('nd-cd', 'Dummy', 1994, CD), nd('nd-self', 'Portishead', 1997, SELFTITLED)]

const summary = (rows) => rows.map((row) => [row.title, row.year, row.albumId, row.held, row.editions])

console.log('\nthe page\'s id')
{
  check('Navidrome\'s artist', A.artistRef('ar-1'), { navidrome: 'ar-1', mbid: null })
  check('one known only by MusicBrainz', A.artistRef(`mb:${PORTISHEAD}`), { navidrome: null, mbid: PORTISHEAD })
  check('...in capitals, read as MusicBrainz writes it', A.artistRef(`mb:${PORTISHEAD.toUpperCase()}`).mbid, PORTISHEAD)
  check('...and nothing else taken for one', [A.artistRef('mb:portishead').mbid, A.artistRef(`mb:${PORTISHEAD}x`).mbid, A.artistRef('mb:').mbid], [null, null, null])
  check('the id for an artist: Navidrome\'s first, then mb:, then none',
    [A.artistPageId({ navidrome: 'ar-1', mbid: PORTISHEAD }), A.artistPageId({ mbid: PORTISHEAD }), A.artistPageId({ mbid: 'nope' }), A.artistPageId({})],
    ['ar-1', `mb:${PORTISHEAD}`, null, null])
}

console.log('\nthe albums, in order')
{
  const rows = A.artistRows(HELD, [THIRD_G, DUMMY_G, PORTISHEAD_G], LIBRARY)
  check('newest first (2.0.12); what you have marked, opened as the album you have; what you don\'t, not',
    summary(rows), [['Third', '2008', null, false, 0], ['Portishead', '1997', 'nd-self', true, 1], ['Dummy', '1994', 'nd-cd', true, 2]])
  check('...each Navidrome album claimed once - neither copy of Dummy listed again',
    rows.map((row) => row.key), ['group:rg-third', 'group:rg-portishead', 'group:rg-dummy'])
  check('...the releases you hold of each, for the bridge', rows.map((row) => row.releases), [[], [SELFTITLED], [CD, VINYL]])
  check('the lines, as the board has them', rows.map((row) => A.rowLine(row)), ['2008 · not in your library', '1997 · in your library', '1994 · in your library · 2 pressings'])
  check('Play plays one copy of each album you have, in the page\'s order - the plain edition', A.playOrder(rows), ['nd-self', 'nd-cd'])
  const plainLater = O.buildOwnedIndex([owned('Portishead/Dummy (1994) [Deluxe]', CD, 'rg-dummy', { edition: 'Deluxe', year: '1994' }), owned('Portishead/Dummy plain', VINYL, 'rg-dummy', { edition: '', year: '2016' })])
  check('...the plain edition, whatever its year or its folder\'s name', A.artistRows(HELD, [DUMMY_G], plainLater).find((row) => row.key === 'group:rg-dummy').albumId, 'nd-vinyl')
  const labelled = O.buildOwnedIndex([owned('Portishead/Dummy (1994) [Anniversary]', VINYL, 'rg-dummy', { edition: 'Anniversary', year: '2014' }), owned('Portishead/Dummy (1994) [Original]', CD, 'rg-dummy', { edition: 'Original', year: '1994' })])
  check('...two editions with labels: the older, whatever its folder\'s name', A.artistRows(HELD, [DUMMY_G], labelled).find((row) => row.key === 'group:rg-dummy').albumId, 'nd-cd')

  const undated = A.artistRows([nd('nd-x', 'Demo Tape', 0)], [group('rg-u', 'Unknown Date', ''), THIRD_G, DUMMY_G], LIBRARY)
  check('the undated sink to the end, whichever kind - MusicBrainz\'s or one you have', undated.map((row) => row.title), ['Third', 'Dummy', 'Demo Tape', 'Unknown Date'])
  const ties = A.artistRows([], [group('rg-b', 'B side', '2001'), group('rg-a', 'a side', '2001'), group('rg-a2', 'A Side', '2001')], null)
  check('a year\'s albums by title, folded, then steadily', ties.map((row) => row.key), ['group:rg-a', 'group:rg-a2', 'group:rg-b'])

  const rip = nd('nd-rip', 'Dummy', 1994)
  const NONE = O.buildOwnedIndex([])
  check('an untagged rip claimed by the one album of its exact title',
    summary(A.artistRows([rip], [DUMMY_G, THIRD_G], NONE)), [['Third', '2008', null, false, 0], ['Dummy', '1994', 'nd-rip', true, 1]])
  check('...the library not having answered: Navidrome\'s claim stands, every other row says neither',
    [summary(A.artistRows([rip], [DUMMY_G, THIRD_G], null)), A.artistRows([rip], [DUMMY_G, THIRD_G], null).map((row) => A.rowLine(row))],
    [[['Third', '2008', null, null, 0], ['Dummy', '1994', 'nd-rip', true, 1]], ['2008', '1994 · in your library']])
  check('...never by an album sharing its title with another - its own row then',
    A.artistRows([rip], [DUMMY_G, group('rg-dummy-2', 'Dummy', '2010')], null).map((row) => row.key).sort(),
    ['album:nd-rip', 'group:rg-dummy', 'group:rg-dummy-2'])
  check('...nor one tied to ANOTHER group by its folder\'s ids - a row of its own, as the group its folders say',
    A.artistRows([nd('nd-cd', 'Dummy', 1994, CD)], [group('rg-other', 'Dummy', '1994')], LIBRARY).map((row) => [row.key, row.albumId]).sort(),
    [['group:rg-dummy', 'nd-cd'], ['group:rg-other', null]])
  const m4a = O.buildOwnedIndex([owned('Portishead/Third (2008)', '66666666-6666-4666-8666-666666666666', '')])
  check('...but one whose folder carries no group id (an .m4a deadwax filed) is',
    summary(A.artistRows([nd('nd-third', 'Third', 2008, '66666666-6666-4666-8666-666666666666')], [THIRD_G], m4a)), [['Third', '2008', 'nd-third', true, 1]])

  check('Studio only never hides an album you have: a live album held is its own row',
    summary(A.artistRows([...HELD, nd('nd-rose', 'Roseland NYC Live', 1998, ROSELAND)], [DUMMY_G, PORTISHEAD_G, THIRD_G],
      O.buildOwnedIndex([...LIBRARY.byRelease.values()].flat().concat(owned('Portishead/Roseland NYC Live (1998)', ROSELAND, 'rg-roseland'))))),
    [['Third', '2008', null, false, 0], ['Roseland NYC Live', '1998', 'nd-rose', true, 1], ['Portishead', '1997', 'nd-self', true, 1], ['Dummy', '1994', 'nd-cd', true, 2]])
  check('...and with it off, a live album says so', A.rowLine(A.artistRows([], [ROSELAND_G], NONE)[0]), '1998 · Live album · not in your library')

  const down = A.artistRows(HELD, null, LIBRARY)
  check('MusicBrainz down (or not knowing who this is): the albums you have are the whole list - one row per album the folders say',
    summary(down), [['Portishead', '1997', 'nd-self', true, 1], ['Dummy', '1994', 'nd-cd', true, 2]])
  check('...keyed as MusicBrainz\'s rows will be, opening the same copy: its answer moves no key',
    [down.map((row) => [row.key, row.albumId]), A.artistRows(HELD, [THIRD_G, DUMMY_G, PORTISHEAD_G], LIBRARY).filter((row) => row.held).map((row) => [row.key, row.albumId])],
    [[['group:rg-portishead', 'nd-self'], ['group:rg-dummy', 'nd-cd']], [['group:rg-portishead', 'nd-self'], ['group:rg-dummy', 'nd-cd']]])
  check('...and Play plays Dummy once', A.playOrder(down), ['nd-self', 'nd-cd'])
  check('...an album the folders say nothing of is a row of its own',
    A.artistRows([nd('nd-rip', 'Old Rip', 1990)], null, LIBRARY).map((row) => row.key), ['album:nd-rip'])
  check('...before the library answers, Navidrome\'s copies of one album claimed by title stay apart, newest first',
    summary(A.artistRows(HELD, null, null)).map((row) => row[2]), ['nd-vinyl', 'nd-self', 'nd-cd'])
  check('...and MusicBrainz\'s row claims both by title, the older opened', A.artistRows(HELD, [DUMMY_G], null).find((row) => row.key === 'group:rg-dummy').albumId, 'nd-cd')
  check('held by the store\'s word, not found by Navidrome: in your library, opened by the bridge',
    A.artistRows([], [DUMMY_G], LIBRARY).map((row) => [row.held, row.albumId, row.releases.length, row.editions]), [[true, null, 2, 2]])
  check('...and Play has nothing of it to play', A.playOrder(A.artistRows([], [DUMMY_G], LIBRARY)), [])

  const ye = O.buildOwnedIndex([
    { path: 'Ye/Donda (2021)', artist: 'Ye', album: 'Donda', release_mbid: DONDA, release_group_mbid: 'rg-donda', albumartist_mbids: [YE] },
    { path: 'Ye/BULLY (2025)', artist: 'Ye', album: 'BULLY', release_mbid: BULLY, release_group_mbid: 'rg-bully', albumartist_mbids: [YE] },
  ])
  const credited = (name) => [{ name, artist: { id: YE, name: 'Ye' } }]
  check('a renamed artist: the albums credited to their old name and their new, together, in order',
    summary(A.artistRows([nd('nd-bully', 'BULLY', 2025, BULLY), nd('nd-donda', 'Donda', 2021, DONDA)],
      [group('rg-bully', 'BULLY', '2025-03-28', { 'artist-credit': credited('Ye') }), group('rg-donda', 'Donda', '2021-08-29', { 'artist-credit': credited('Kanye West') })], ye)),
    [['BULLY', '2025', 'nd-bully', true, 1], ['Donda', '2021', 'nd-donda', true, 1]])
  check('a group twice in MusicBrainz\'s answer is one row', A.artistRows([], [THIRD_G, THIRD_G], null).length, 1)

  //? (2.1.79) Singles & EPs: MusicBrainz's singles and EPs of theirs, a second answer, mixed into the same list
  const SOUR_G = group('rg-sour', 'Sour Times', '1994-08-01', { 'primary-type': 'Single' })
  const GLORY_G = group('rg-glory', 'Glory Times', '1995-03-01', { 'primary-type': 'EP' })
  const SOUR = '77777777-7777-4777-8777-777777777777'
  const mixed = A.artistRows(HELD, [THIRD_G, DUMMY_G, PORTISHEAD_G], LIBRARY, [SOUR_G, GLORY_G])
  check('Singles & EPs on: their singles and EPs in the one list, by year then title, each saying what it is',
    mixed.map((row) => [row.title, A.rowLine(row)]),
    [['Third', '2008 · not in your library'], ['Portishead', '1997 · in your library'], ['Glory Times', '1995 · EP · not in your library'],
      ['Dummy', '1994 · in your library · 2 pressings'], ['Sour Times', '1994 · Single · not in your library']])
  check('...and an answer with no single or EP in it leaves the list the albums\' as it ever was',
    JSON.stringify(A.artistRows(HELD, [THIRD_G, DUMMY_G, PORTISHEAD_G], LIBRARY, [])) === JSON.stringify(A.artistRows(HELD, [THIRD_G, DUMMY_G, PORTISHEAD_G], LIBRARY)), true)
  const withSingle = O.buildOwnedIndex([...LIBRARY.byRelease.values()].flat().concat(owned('Portishead/Sour Times (1994)', SOUR, 'rg-sour')))
  const heldSingle = [...HELD, nd('nd-sour', 'Sour Times', 1994, SOUR)]
  const off = A.artistRows(heldSingle, [THIRD_G, DUMMY_G, PORTISHEAD_G], withSingle)
  const on = A.artistRows(heldSingle, [THIRD_G, DUMMY_G, PORTISHEAD_G], withSingle, [SOUR_G, GLORY_G])
  check('a single you hold: a row of its own with the switch off, as ever - claimed by MusicBrainz\'s row with it on, under the same key, opening the same album',
    [off.filter((row) => row.title === 'Sour Times').map((row) => [row.key, row.albumId, row.kind, row.held]), on.filter((row) => row.title === 'Sour Times').map((row) => [row.key, row.albumId, row.kind, row.held])],
    [[['group:rg-sour', 'nd-sour', null, true]], [['group:rg-sour', 'nd-sour', 'Single', true]]])
  check('...and Play plays the same albums either way', [A.playOrder(off).sort(), A.playOrder(on).sort()], [['nd-cd', 'nd-self', 'nd-sour'], ['nd-cd', 'nd-self', 'nd-sour']])
  const DUMMY_SINGLE_G = group('rg-dummy-single', 'Dummy', '1994-10-01', { 'primary-type': 'Single' })
  check('an untagged rip of an album stays the ALBUM\'s when a single of its title joins the list - the switch never moves an album you have',
    [A.artistRows([rip], [DUMMY_G, THIRD_G], NONE).filter((row) => row.albumId).map((row) => row.key), A.artistRows([rip], [DUMMY_G, THIRD_G], NONE, [DUMMY_SINGLE_G]).map((row) => [row.key, row.albumId])],
    [['group:rg-dummy'], [['group:rg-third', null], ['group:rg-dummy', 'nd-rip'], ['group:rg-dummy-single', null]]])
  check('...an untagged single claimed by the one single of its exact title, no album having it',
    A.artistRows([nd('nd-sour-rip', 'Sour Times', 1994)], [DUMMY_G], NONE, [SOUR_G]).map((row) => [row.key, row.albumId, row.held]),
    [['group:rg-dummy', null, false], ['group:rg-sour', 'nd-sour-rip', true]])
  check('...nor by a single when two ALBUMS share its title: a name can\'t say which of the three it is',
    A.artistRows([rip], [DUMMY_G, group('rg-dummy-2', 'Dummy', '2010')], null, [DUMMY_SINGLE_G]).map((row) => row.key).sort(),
    ['album:nd-rip', 'group:rg-dummy', 'group:rg-dummy-2', 'group:rg-dummy-single'])
  check('...never by one of two singles sharing its title - its own row then',
    A.artistRows([nd('nd-sour-rip', 'Sour Times', 1994)], [DUMMY_G], null, [SOUR_G, group('rg-sour-2', 'Sour Times', '1995', { 'primary-type': 'Single' })]).map((row) => row.key).sort(),
    ['album:nd-sour-rip', 'group:rg-dummy', 'group:rg-sour', 'group:rg-sour-2'])
  check('...nor by a single while the albums\' answer is out or failed (review): no album has been heard from to say the title is its own',
    A.artistRows([rip], null, NONE, [DUMMY_SINGLE_G]).map((row) => [row.key, row.albumId, row.held]), [['album:nd-rip', 'nd-rip', true], ['group:rg-dummy-single', null, false]])
  check('the albums\' answer out or failed, the singles\' in: what you have and their singles, nothing claimed twice',
    A.artistRows(HELD, null, LIBRARY, [SOUR_G]).map((row) => row.key), ['group:rg-portishead', 'group:rg-dummy', 'group:rg-sour'])
  check('a live single says so, as a live album does', A.rowLine(A.artistRows([], [], NONE, [group('rg-live', 'Glory Box (live)', '1998', { 'primary-type': 'Single', 'secondary-types': ['Live'] })])[0]), '1998 · Live single · not in your library')
  check('the words: the switch, and nothing found', [A.SINGLES_AND_EPS, A.nothingFound(true, false), A.nothingFound(false, false), A.nothingFound(true, true), A.nothingFound(false, true), A.noSinglesFound(true), A.noSinglesFound(false)],
    ['Singles & EPs', 'No studio albums found - turn off Studio only to see them all.', 'No other albums found.', 'No studio albums, singles or EPs found - turn off Studio only to see them all.',
      'No other albums, singles or EPs found.', 'No singles or EPs found - turn off Studio only to see them all.', 'No singles or EPs found.'])

  const split = O.buildOwnedIndex([owned('Portishead/Dummy (1994) (Disc 1)', CD, 'rg-dummy'), owned('Portishead/Dummy (1994) (Disc 2)', CD, 'rg-dummy')])
  const twice = O.buildOwnedIndex([owned('Portishead/Dummy (1994) [FLAC]', CD, 'rg-dummy'), owned('Portishead/Dummy (1994) [MP3]', CD, 'rg-dummy')])
  check('"2 editions" counts releases: a set kept one folder per disc, or one release twice, is one',
    [A.artistRows([nd('nd-cd', 'Dummy', 1994, CD)], [DUMMY_G], split).find((row) => row.key === 'group:rg-dummy').editions, A.artistRows([], [DUMMY_G], twice).find((row) => row.key === 'group:rg-dummy').editions, A.artistRows(HELD, [DUMMY_G], LIBRARY).find((row) => row.key === 'group:rg-dummy').editions],
    [1, 1, 2])
  const untaggedToo = O.buildOwnedIndex([owned('Portishead/Dummy (1994)', CD, 'rg-dummy'), owned('Portishead/Dummy rip', '', 'rg-dummy')])
  check('...a folder naming no release counts once of its own', A.artistRows([], [DUMMY_G], untaggedToo).find((row) => row.key === 'group:rg-dummy').editions, 2)
  const asScanned = O.buildOwnedIndex([
    owned('Portishead/Dummy (1994) [20th Anniversary Reissue 180gram]', VINYL, 'rg-dummy', { edition: '20th Anniversary Reissue 180gram', year: '2014' }),
    owned('Portishead/Dummy (1994)', CD, 'rg-dummy', { edition: 'Standard', year: '1994' }),
  ])
  check('the scan names the plain copy "Standard" beside another, and lists it after: still the plain edition, for the page and for Search',
    [A.artistRows(HELD, [DUMMY_G], asScanned).find((row) => row.key === 'group:rg-dummy').albumId, B.heldReleases(asScanned, 'rg-dummy')], ['nd-cd', [CD, VINYL]])
  check('the copies in order: plain, then oldest, a year nobody wrote last, then by folder',
    B.heldInOrder([{ path: 'c', edition: 'Deluxe', year: '1990' }, { path: 'b', edition: '', year: '' }, { path: 'a', edition: 'standard', year: '2001' }, { path: 'd', edition: '', year: '2001' }]).map((x) => x.path),
    ['a', 'd', 'b', 'c'])
}

console.log('\nstarting things a few at a time')
{
  const started = []
  const ends = []
  A.inTurns(['a', 'b', 'c', 'd', 'e'], 2, (item) => { started.push(item); return new Promise((resolve) => ends.push(resolve)) })
  check('at most two out, in order', started, ['a', 'b'])
  ends.shift()()
  await_(() => {
    check('...the next as one settles', started, ['a', 'b', 'c'])
    let going = true
    const more = []
    A.inTurns(['x', 'y', 'z'], 1, (item) => { more.push(item); return Promise.resolve().then(() => { going = false }) }, () => going)
    await_(() => check('...and none once superseded', more, ['x']))
  })
}

console.log('\nwho the artist is, on the other side')
{
  check('Navidrome\'s own MusicBrainz id first', A.artistMbid({ id: 'ar-1', name: 'Portishead', musicBrainzId: PORTISHEAD.toUpperCase() }, [], null), PORTISHEAD)
  check('...else what the folders of the albums Navidrome has say', A.artistMbid({ id: 'ar-1', name: 'Portishead' }, HELD, LIBRARY), PORTISHEAD)
  const split = O.buildOwnedIndex([owned('Portishead/Dummy (1994)', CD, 'rg-dummy'), owned('Portishead/Third (2008)', SELFTITLED, 'rg-p', { albumartist_mbids: [YE] })])
  check('...only when they agree', A.artistMbid({ id: 'ar-1', name: 'Portishead' }, HELD, split), null)
  const collab = O.buildOwnedIndex([owned('Portishead/Dummy (1994)', CD, 'rg-dummy', { albumartist_mbids: [PORTISHEAD, YE] })])
  check('...never a collaboration\'s ids', A.artistMbid({ id: 'ar-1', name: 'Portishead' }, [nd('nd-cd', 'Dummy', 1994, CD)], collab), null)
  const untagged = O.buildOwnedIndex([{ path: 'The Portishead/Dummy', artist: 'The Portishead', album: 'Dummy', release_mbid: '', release_group_mbid: '', albumartist_mbids: [PORTISHEAD] }])
  check('...by the artist\'s name, folded, when Navidrome\'s albums carry no release ids', A.artistMbid({ id: 'ar-1', name: 'Portishead' }, [nd('nd-rip', 'Dummy', 1994)], untagged), PORTISHEAD)
  check('...and none from nothing', [A.artistMbid({ id: 'ar-1', name: 'Portishead' }, HELD, null), A.artistMbid(null, HELD, LIBRARY)], [null, null])

  const artists = [{ id: 'ar-p', name: 'Portishead' }, { id: 'ar-n1', name: 'Nirvana' }, { id: 'ar-n2', name: 'Nirvana' }, { id: 'ar-ye', name: 'Ye', musicBrainzId: YE }]
  check('Navidrome\'s artist carrying the id', A.libraryArtistFor(artists, YE, null)?.id, 'ar-ye')
  check('...two carrying it: neither', A.libraryArtistFor([...artists, { id: 'ar-ye2', name: 'Kanye West', musicBrainzId: YE }], YE, null), null)
  check('...else the name the library\'s folders by that id are filed under', A.libraryArtistFor(artists, PORTISHEAD, LIBRARY)?.id, 'ar-p')
  check('...else MusicBrainz\'s name for them - only for an artist Navidrome has no id for', A.libraryArtistFor(artists, PORTISHEAD, null, 'Portishead')?.id, 'ar-p')
  check('...never a name two artists answer to', A.libraryArtistFor(artists, '99999999-9999-4999-8999-999999999999', null, 'Nirvana'), null)
  check('...never one carrying another id', A.libraryArtistFor(artists, PORTISHEAD, null, 'Ye'), null)
  check('...and nothing for no id', A.libraryArtistFor(artists, 'portishead', LIBRARY, 'Portishead'), null)

  check('the one artist an album is credited to', A.soleCredit([{ name: 'Portishead', artist: { id: PORTISHEAD, name: 'Portishead' } }]), { mbid: PORTISHEAD, name: 'Portishead' })
  check('...as credited: Kanye West, for Ye\'s id', A.soleCredit([{ name: 'Kanye West', artist: { id: YE, name: 'Ye' } }]), { mbid: YE, name: 'Kanye West' })
  check('...never a collaboration, or a credit with no id',
    [A.soleCredit([{ name: 'JAY-Z', joinphrase: ' & ', artist: { id: YE } }, { name: 'Ye', artist: { id: YE } }]), A.soleCredit([{ name: 'Someone' }]), A.soleCredit([])], [null, null, null])
}

console.log('\nthe lines')
{
  check('Plays the 2 albums you have', A.playsLine(2, 2, true), 'Plays the 2 albums you have')
  check('...the one album', A.playsLine(1, 1, true), 'Plays the album you have')
  check('...while their songs are asked for', A.playsLine(2, 1, false), 'Getting the songs of the 2 albums you have…')
  check('...some not sent', A.playsLine(3, 2, true), "Plays 2 of the 3 albums you have - the rest didn't load")
  check('...none sent', A.playsLine(2, 0, true), "Couldn't load their songs.")
  check('...nothing to play: what Navidrome said - still looking, none of theirs, or nothing when it failed',
    [A.playsLine(0, 0, true, 'asking'), A.playsLine(0, 0, true), A.playsLine(0, 0, true, 'failed')],
    ['Looking for their albums in your library…', 'None of their albums are here to play.', ''])
  const facts = { type: 'Group', area: 'United Kingdom', begin_area: 'Bristol', country: 'GB', began: '1991', ended_on: '', ended: false, disambiguation: '' }
  check('who they are: type, where from, since when', A.factsLine(facts), 'Group · Bristol · since 1991')
  check('...ended, with its dates', A.factsLine({ ...facts, begin_area: 'London', began: '1965-01-01', ended: true, ended_on: '2014-11-10' }), 'Group · London · 1965 to 2014')
  check('...ended, its end not known', A.factsLine({ ...facts, ended: true }), 'Group · Bristol · 1991, ended')
  check('...a place from the area or the country when there is no birthplace', [A.factsLine({ ...facts, begin_area: '' }), A.factsLine({ ...facts, begin_area: '', area: '' })],
    ['Group · United Kingdom · since 1991', 'Group · GB · since 1991'])
  check('...nothing known: nothing said', [A.factsLine({ type: '', area: '', begin_area: '', country: '', began: '', ended_on: '', ended: false, disambiguation: '' }), A.factsLine(null)], ['', ''])
  check('4 albums in your library', [A.albumCountLine(4), A.albumCountLine(1), A.albumCountLine(0), A.albumCountLine(undefined)], ['4 albums in your library', '1 album in your library', '', ''])
}

console.log('\nLibrary > Artists, and the count')
{
  const artists = [{ name: 'Massive Attack', albumCount: 2 }, { name: 'Portishead', albumCount: 3 }, { name: 'The Beatles', albumCount: 3 }, { name: 'Tricky' }]
  //? (2.0.0-player.59, on purpose) by deadwax's own fold key, no longer Navidrome's order: "The Beatles" under B, and a
  //? name no letter heads (digits, symbols, another script) after Z, so the Library's letter headers run unbroken
  check('by name: folded, "The" set aside', A.sortArtists(artists, 'name').map((a) => a.name), ['The Beatles', 'Massive Attack', 'Portishead', 'Tricky'])
  check('...names no letter heads after Z, a tie in Navidrome\'s order', A.sortArtists([{ name: '10cc' }, { name: 'Björk' }, { name: 'ABBA' }, { name: '坂本龍一' }, { name: 'abba' }], 'name').map((a) => a.name),
    ['ABBA', 'abba', 'Björk', '10cc', '坂本龍一'])
  check('most albums first, a tie in Navidrome\'s order, none counted last', A.sortArtists(artists, 'albums').map((a) => a.name), ['Portishead', 'The Beatles', 'Massive Attack', 'Tricky'])
  check('...never the list it was handed, rearranged', artists.map((a) => a.name), ['Massive Attack', 'Portishead', 'The Beatles', 'Tricky'])
  check('the orders offered', A.ARTIST_ORDERS.map((o) => o.label), ['Name', 'Most albums'])
  check('the count, once known', [A.countText(114, 'album', 'albums'), A.countText(1, 'artist', 'artists'), A.countText(0, 'song', 'songs'), A.countText(null, 'album', 'albums')],
    ['114 albums', '1 artist', '0 songs', ''])
}

console.log('\nthe id bridge: Also, This pressing, the folder')
{
  const row = (navidrome_id, edition, year) => ({ id: 1, path: `p/${edition}`, release_mbid: null, artist: '', album: '', edition, year, formats: ['flac'], track_count: 11, navidrome_id })
  const answer = { release_mbid: CD, release_group_mbid: 'rg-dummy', navidrome_id: 'nd-cd', present: [], other_pressings: [
    row('nd-vinyl', '20th Anniversary Reissue 180gram', '2014'), row(null, 'Remaster', '2017'), row('nd-cd', '', '1994'), row('nd-vinyl', 'again', '2014'),
    row('nd-a', '', '2001'), row('nd-b', '', 'x'), row('nd-c', 'Fourth', ''),
  ] }
  check('a chip for each other pressing Navidrome has - not one it hasn\'t found, not the album showing, each once, three at most',
    B.alsoChips(answer, 'nd-cd'), [
      { navidromeId: 'nd-vinyl', label: 'Also: 20th Anniversary Reissue 180gram' },
      { navidromeId: 'nd-a', label: 'Also: the 2001 pressing' },
      { navidromeId: 'nd-b', label: 'Also: another pressing' },
    ])
  check('...none without an answer', B.alsoChips(null, 'nd-cd'), [])
  //? "Other pressings ›" (2.0.0-player.41): the group the album's folders carry, as MusicBrainz writes an id
  const RG = 'e9aff11d-e3a0-3f7b-8d7c-1a0ef7a48a57'
  check('"Other pressings" opens the group its folders carry - lowercased, only an id as MusicBrainz writes one, none without',
    [B.otherPressingsGroup({ release_group_mbid: RG }), B.otherPressingsGroup({ release_group_mbid: ` ${RG.toUpperCase()} ` }), B.otherPressingsGroup({ release_group_mbid: 'rg-dummy' }),
      B.otherPressingsGroup({ release_group_mbid: null }), B.otherPressingsGroup({ release_group_mbid: `${RG}&inc=x` }), B.otherPressingsGroup(null)],
    [RG, RG, null, null, null, null])
  check('This pressing: its edition, year and formats', B.pressingLine([{ edition: '20th Anniversary Reissue 180gram', year: '2014', formats: ['flac'] }]),
    'This pressing: 20th Anniversary Reissue 180gram · 2014 · FLAC')
  check('...a set kept one folder per disc: the formats of all of them', B.pressingLine([{ edition: '', year: '1994', formats: ['flac'] }, { edition: '', year: '1994', formats: ['mp3'] }]),
    'This pressing: 1994 · FLAC/MP3')
  check('...not held: no line', [B.pressingLine([]), B.pressingLine([{ edition: '', year: '', formats: [] }])], [null, null])
  check('the folder, each of a set on its own line', [B.folderLine([{ path: 'Portishead/Dummy (1994)' }]), B.folderLine([{ path: 'A (Disc 1)' }, { path: 'A (Disc 2)' }]), B.folderLine([])],
    ['Portishead/Dummy (1994)', 'A (Disc 1)\nA (Disc 2)', null])
  check('the releases of a MusicBrainz album you hold, by its group', [B.heldReleases(LIBRARY, 'rg-dummy'), B.heldReleases(LIBRARY, 'rg-third'), B.heldReleases(null, 'rg-dummy'), B.heldReleases(LIBRARY, null)],
    [[CD, VINYL], [], [], []])
}

/* ===== the artist page, as the main page had it (2.0.0-player.45): lib/artistManage.ts ===== */

const JAYZ = '66666666-6666-4666-8666-666666666666'
const NIRVANA_US = '77777777-7777-4777-8777-777777777777'
const NIRVANA_UK = '88888888-8888-4888-8888-888888888888'
const YE_LIBRARY = O.buildOwnedIndex([
  { path: 'Kanye West/Donda (2021)', artist: 'Kanye West', album: 'Donda', release_mbid: DONDA, release_group_mbid: 'rg-donda', albumartist_mbids: [YE] },
  { path: 'Ye/BULLY (2025)', artist: 'Ye', album: 'BULLY', release_mbid: BULLY, release_group_mbid: 'rg-bully', albumartist_mbids: [YE] },
  //? a collaboration's folder is its own, whoever is in it
  { path: 'JAY-Z & Ye/Watch the Throne (2011)', artist: 'JAY‐Z & Ye', album: 'Watch the Throne', release_mbid: SELFTITLED, albumartist_mbids: [JAYZ, YE] },
  //? an untagged rip that goes by their name, and one Navidrome lists under them by its release
  { path: 'Ye/Tapes (2003)', artist: 'Ye', album: 'Tapes', release_mbid: null, albumartist_mbids: [] },
  { path: 'Misc/Graduation (2007)', artist: 'Kanye', album: 'Graduation', release_mbid: ROSELAND, albumartist_mbids: [] },
  //? somebody else's, tagged so
  { path: 'Portishead/Dummy (1994)', artist: 'Portishead', album: 'Dummy', release_mbid: CD, albumartist_mbids: [PORTISHEAD] },
])
const NIRVANAS = O.buildOwnedIndex([
  { path: 'Nirvana/Nevermind (1991)', artist: 'Nirvana', album: 'Nevermind', release_mbid: null, albumartist_mbids: [NIRVANA_US] },
  { path: 'Nirvana (UK)/Local Anaesthetic (1971)', artist: 'Nirvana', album: 'Local Anaesthetic', release_mbid: null, albumartist_mbids: [NIRVANA_UK] },
  { path: 'Nirvana/Bleach (1989)', artist: 'nirvana', album: 'Bleach', release_mbid: null, albumartist_mbids: [] },
])
const summaryOf = (artist, path, more = {}) => ({ artist, path, folder_problem: null, album_count: 1, track_count: 10, total_size: 400 * 1024 * 1024, first_year: '2021', last_year: '2021', albums: [], art: {}, ...more })

console.log('\nthe artist page as the main page had it: which names the library files them under')
{
  check('Ye: every folder tagged with their one id (both names), an untagged one by their name, one Navidrome lists by its release - never a collaboration, never another artist',
    M.libraryNames(YE_LIBRARY, { mbid: YE, name: 'Ye', releases: [ROSELAND] }), ['Kanye', 'Kanye West', 'Ye'])
  check('...Navidrome\'s "Kanye West" page, who MusicBrainz says is Ye: the same albums, the untagged one by that name',
    M.libraryNames(YE_LIBRARY, { mbid: YE, name: 'Kanye West', releases: [] }), ['Kanye West', 'Ye'])
  check('...a folder tagged as somebody else never theirs by name', M.libraryNames(YE_LIBRARY, { mbid: YE, name: 'Portishead', releases: [CD] }), ['Kanye West', 'Ye'])
  check('...nor a collaboration, even one Navidrome lists under them - by its release or by the name it goes by',
    [M.libraryNames(YE_LIBRARY, { mbid: YE, name: 'Ye', releases: [SELFTITLED] }), M.libraryNames(YE_LIBRARY, { mbid: YE, name: 'JAY‐Z & Ye', releases: [] }),
      M.libraryNames(YE_LIBRARY, { mbid: null, name: 'JAY‐Z & Ye', releases: [SELFTITLED] })],
    [['Kanye West', 'Ye'], ['Kanye West', 'Ye'], []])
  check('nobody can say who they are (two Nirvanas tagged apart): every folder going by the name, as Navidrome shows them',
    M.libraryNames(NIRVANAS, { mbid: null, name: 'Nirvana', releases: [] }), ['nirvana', 'Nirvana'])
  //? NAMES, not folders (review): the library's routes take a name, so a name two acts share answers
  //? for both - "Nirvana" here is the US band's Nevermind and the UK band's Local Anaesthetic alike, as
  //? on the main page, which groups by name too
  check('...the US band\'s page: the name of its own folder, and the untagged one\'s by name - the UK band\'s folder giving no name of its own',
    M.libraryNames(NIRVANAS, { mbid: NIRVANA_US, name: 'Nirvana', releases: [] }), ['nirvana', 'Nirvana'])
  check('...the UK band\'s, by the name of the folder only it carries the id of - and the untagged folder\'s by name (its aside folded away), which nobody can say is not theirs',
    M.libraryNames(NIRVANAS, { mbid: NIRVANA_UK, name: 'Nirvana (UK)', releases: [] }), ['nirvana', 'Nirvana'])
  check('...a folder tagged as the other band never theirs, by name or not', M.libraryNames(O.buildOwnedIndex([
    { path: 'Nirvana/Nevermind (1991)', artist: 'Nirvana', album: 'Nevermind', release_mbid: null, albumartist_mbids: [NIRVANA_US] }]), { mbid: NIRVANA_UK, name: 'Nirvana', releases: [] }), [])
  check('no library answer, or nothing of theirs: no names', [M.libraryNames(null, { mbid: YE, name: 'Ye', releases: [] }), M.libraryNames(LIBRARY, { mbid: YE, name: 'Ye', releases: [] })], [[], []])
  check('Move albums to <name>: the names that aren\'t MusicBrainz\'s for them now - the main page\'s test, the names differing as written',
    [M.namesToMove(['Kanye West', 'Ye'], 'Ye'), M.namesToMove(['Ye'], 'Ye'), M.namesToMove(['Kanye West'], null), M.namesToMove(['JAY-Z'], 'JAY‐Z')],
    [['Kanye West'], [], [], ['JAY-Z']])
}

console.log('\n...what the library holds of them, and where their pictures go')
{
  check('one name: its albums, tracks, size, years and folder - or why there is no one folder',
    [M.libraryFacts([summaryOf('Portishead', 'Portishead', { album_count: 3, track_count: 33, first_year: '1994', last_year: '2008' })]),
      M.libraryFacts([summaryOf('Portishead', null, { folder_problem: 'this artist\'s albums are in 2 different folders, so there is no one folder to put their pictures in' })]).problem],
    [{ albums: 3, tracks: 33, size: '400 MB', years: '1994–2008', folders: ['Portishead'], problem: null },
      'this artist\'s albums are in 2 different folders, so there is no one folder to put their pictures in'])
  check('two names: added up, the years across both, each folder - and why there is no one',
    M.libraryFacts([summaryOf('Kanye West', 'Kanye West', { total_size: 1024 ** 3 }), summaryOf('Ye', 'Ye', { first_year: '2025', last_year: '2025', total_size: 1024 ** 3 })]),
    { albums: 2, tracks: 20, size: '2.0 GB', years: '2021–2025', folders: ['Kanye West', 'Ye'], problem: 'Their albums are filed under 2 names - Kanye West and Ye' })
  check('...none: nothing to say', M.libraryFacts([]), null)
  check('...the years across names in any order: the earliest to the latest (Prince, filed after The Artist)',
    M.libraryFacts([summaryOf('The Artist', 'The Artist', { first_year: '1994', last_year: '1999' }), summaryOf('Prince', 'Prince', { first_year: '1978', last_year: '2016' })]).years, '1978–2016')
  check('the years: one, a span, or none', [M.yearsText('1994', '1994'), M.yearsText('1994', '2008'), M.yearsText('', ''), M.yearsText('', '2008')], ['1994', '1994–2008', '', '2008'])
  const both = new Map([['Kanye West', summaryOf('Kanye West', 'Kanye West')], ['Ye', summaryOf('Ye', 'Ye')]])
  check('their pictures go into the current name\'s folder where the library has it, else the only name\'s',
    [M.imagesFolder(['Kanye West', 'Ye'], 'Ye', both), M.imagesFolder(['Kanye West'], 'Ye', both), M.imagesFolder(['Ye'], null, both)],
    [{ name: 'Ye', reason: null }, { name: 'Kanye West', reason: null }, { name: 'Ye', reason: null }])
  check('...under several names, none of them current: none, until they are moved',
    [M.imagesFolder(['Kanye', 'Kanye West'], 'Ye', both), M.imagesFolder(['Kanye', 'Kanye West'], null, both)],
    [{ name: null, reason: 'Their albums are filed under 2 names - move them under Ye first, so their pictures have one folder' },
      { name: null, reason: "Their albums are filed under 2 names, so there's no one folder for their pictures" }])
  check('...a name whose albums share no folder says why (the main page\'s words); one deadwax couldn\'t read says so; not yet answered, no reason',
    [M.imagesFolder(['Ye'], 'Ye', new Map([['Ye', summaryOf('Ye', null, { folder_problem: 'an album by this artist sits at the top of the library' })]])),
      M.imagesFolder(['Ye'], 'Ye', new Map([['Ye', null]])), M.imagesFolder(['Ye'], 'Ye', new Map()), M.imagesFolder([], 'Ye', both)],
    [{ name: 'Ye', reason: 'An album by this artist sits at the top of the library' }, { name: 'Ye', reason: "deadwax couldn't read their folder just now" },
      { name: 'Ye', reason: null }, { name: null, reason: null }])
}

console.log('\n...who they are, in full')
{
  check('a date as MusicBrainz writes one, in words', ['1991', '1977-06', '1977-06-08', '2008-04-00', '', 'circa 1990'].map(M.factDate),
    ['1991', 'June 1977', '8 June 1977', 'April 2008', '', 'circa 1990'])
  check('a person is Born and Died, a group Founded and Dissolved, anything else Began and Ended - an end with no date said so',
    [M.lifeRows({ type: 'Person', began: '1977-06-08', ended: false, ended_on: '' }), M.lifeRows({ type: 'Group', began: '1991', ended: true, ended_on: '2014-05' }),
      M.lifeRows({ type: 'Orchestra', began: '', ended: true, ended_on: '' }), M.lifeRows({ type: 'Character', began: '1990', ended: false, ended_on: '' }), M.lifeRows(null),
      //? review: a choir is a group too, and was unpinned
      M.lifeRows({ type: 'Choir', began: '1950-03', ended: false, ended_on: '' })],
    [[{ label: 'Born', value: '8 June 1977' }], [{ label: 'Founded', value: '1991' }, { label: 'Dissolved', value: 'May 2014' }],
      [{ label: 'Dissolved', value: 'yes, date not known' }], [{ label: 'Began', value: '1990' }], [], [{ label: 'Founded', value: 'March 1950' }]])
  const facts = { name: 'Portishead', type: 'Group', begin_area: 'Bristol', area: 'United Kingdom', country: 'GB', began: '1991', ended: false, ended_on: '', aliases: ['Portis Head', 'ポーティスヘッド'], genres: [], links: [], members: [], disambiguation: '', sort_name: '' }
  check('the About rows: type, where from (where they began, else their area, else country), when, their other names',
    [M.aboutRows(facts), M.aboutRows({ ...facts, begin_area: '', area: '', aliases: [], type: '' }).map((row) => row.label), M.aboutRows(null)],
    [[{ label: 'Type', value: 'Group' }, { label: 'From', value: 'Bristol' }, { label: 'Founded', value: '1991' }, { label: 'Other names', value: 'Portis Head, ポーティスヘッド' }],
      ['From', 'Began'], []])
  check('a member\'s years and first three roles', [M.memberYears({ began: '1991-04', ended: null, current: true }), M.memberYears({ began: null, ended: '1999', current: false }),
    M.memberYears({ began: '1991', ended: '1999-01-01', current: false }), M.memberRoles({ roles: ['lead vocals', 'guitar', 'bass', 'drums'] })],
    ['1991–', '?–1999', '1991–1999', 'lead vocals, guitar, bass'])
  check('a long list folded: what shows, and how many wait behind "N more" - none once opened', [M.folded([1, 2, 3, 4], 3, false), M.folded([1, 2, 3, 4], 3, true), M.folded([1, 2], 3, false)],
    [{ items: [1, 2, 3], more: 1 }, { items: [1, 2, 3, 4], more: 0 }, { items: [1, 2], more: 0 }])
  check('ten members and eight links before the fold, as the main page showed them', [M.MEMBERS_SHOWN, M.LINKS_SHOWN], [10, 8])
}

console.log('\n...Artist images…, the main page\'s picker\'s rules')
{
  const thumb = { kind: 'thumb', url: 'https://commons/a.jpg', preview: 'https://commons/a.jpg?w=600', source: 'wikidata', label: 'Wikidata image' }
  const banner = { kind: 'banner', url: 'https://fanart/b.jpg', preview: 'https://fanart/b.jpg', source: 'fanarttv', label: 'fanart.tv Banner' }
  check('everything, best source first, to start with', M.bestUrls({ best: { thumb, banner } }), { thumb: thumb.url, banner: banner.url })
  check('a picture chosen for a slot - again, and that slot is left as it is - any picture in any slot',
    [M.toggleChoice({ thumb: thumb.url }, 'thumb', thumb.url), M.toggleChoice({}, 'fanart', thumb.url), M.toggleChoice({ thumb: 'x' }, 'thumb', thumb.url)],
    [{}, { fanart: thumb.url }, { thumb: thumb.url }])
  check('the pictures by slot', Object.keys(M.byKind([thumb, banner, { ...thumb, url: 'u2' }])).map((kind) => [kind, M.byKind([thumb, banner, { ...thumb, url: 'u2' }])[kind].length]), [['thumb', 2], ['banner', 1]])
  check('a slot\'s line: the file on disk, nothing found, or nothing to say', [M.slotLine('artist.jpg', 2), M.slotLine(null, 0), M.slotLine(undefined, 3)], ['artist.jpg on disk', 'none found for this', ''])
  check('the notes on keys not set: neither, fanart.tv\'s, none', [M.imageNotes({ has_key: false, sources: { fanarttv: false, theaudiodb: false } }).length,
    M.imageNotes({ has_key: true, sources: { fanarttv: false, theaudiodb: true } })[0].startsWith('fanart.tv isn\'t set up'), M.imageNotes({ has_key: true, sources: { fanarttv: true, theaudiodb: false } })],
    [1, true, []])
  check('...and where the keys go said as deadwax\'s settings has them (Connections)', M.imageNotes({ has_key: false, sources: {} })[0].includes('under Connections'), true)
  check('what a save says', [M.savedLine({ written: ['artist.jpg', 'banner.png'], problems: [] }), M.savedLine({ written: [], problems: ['the banner could not be fetched'] }), M.savedLine({ written: [], problems: [] })],
    ['Saved artist.jpg, banner.png.', 'the banner could not be fetched', 'Nothing needed writing.'])
  check('...and what a save did not write, beside what it did (3.0.27): each as a sentence, fanart.tv keeping its case',
    [M.savedLine({ written: ['artist.jpg'], problems: ["the banner chosen couldn't be checked", "fanart.tv could not be reached just now, so its pictures aren't offered"] }),
      M.savedLine({ written: ['artist.jpg', 'banner.jpg'], problems: ['the logo could not be fetched'] }), M.savedLine({ written: ['artist.jpg'], problems: [''] })],
    ["Saved artist.jpg. The banner chosen couldn't be checked. fanart.tv could not be reached just now, so its pictures aren't offered.",
      'Saved artist.jpg, banner.jpg. The logo could not be fetched.', 'Saved artist.jpg.'])
  check('an artist found: the name they matched as, what tells them apart',
    [M.matchLine({ name: 'Ye', matched_as: 'Kanye West', disambiguation: 'US rapper', type: 'Person', country: 'US' }), M.matchLine({ name: 'Nirvana', matched_as: 'Nirvana', disambiguation: '', type: 'Group', country: 'GB' }), M.matchLine({ name: 'X', matched_as: '', disambiguation: '', type: '', country: '' })],
    ['as Kanye West · US rapper · Person · US', 'Group · GB', ''])
}

console.log('\n...Move albums to …, across every name')
{
  const plan = (moves, refused = [], problems = []) => ({ current_name: 'Ye', to_folder: 'Ye', artist_mbid: YE, moves, refused, problems, empty: !moves.length })
  const move = (path, target, files, retagged) => ({ album: path, path, target_path: target, files, retag: Array.from({ length: retagged }, (_, n) => ({ filename: `${n}.flac`, changes: {} })) })
  const view = M.refileView([{ name: 'Kanye West', plan: plan([move('Kanye West/Donda (2021)', 'Ye/Donda (2021)', 2, 2)]) },
    { name: 'Kanye', plan: plan([], [{ album: 'Graduation', path: 'Misc/Graduation (2007)', reason: 'tagged as a different artist' }]) }])
  check('every name\'s plan as one: each move and refusal, empty only when no name has anything to move',
    [view.moves.map((one) => one.path), view.refused.map((one) => one.reason), view.empty, view.currentName, view.toFolder],
    [['Kanye West/Donda (2021)'], ['tagged as a different artist'], false, 'Ye', 'Ye'])
  //? review: two names each holding a folder of one name - each name's plan is the route's for it alone,
  //? so both planned the move to Ye/Graduation (2007), and the button said "Move 2 albums"
  const twice = M.refileView([{ name: 'Kanye', plan: plan([move('Kanye/Graduation (2007)', 'Ye/Graduation (2007)', 3, 3)]) },
    { name: 'Kanye West', plan: plan([move('Kanye West/Graduation (2007)', 'Ye/Graduation (2007)', 3, 3), move('Kanye West/Donda (2021)', 'Ye/Donda (2021)', 2, 2)]) }])
  check('two names moving folders to one place: the later shown staying, and why - the button counting what can move',
    [twice.moves.map((one) => one.path), twice.refused, M.moveButton(twice.moves.length)],
    [['Kanye/Graduation (2007)', 'Kanye West/Donda (2021)'], [{ album: 'Kanye West/Graduation (2007)', path: 'Kanye West/Graduation (2007)', reason: "another album moves to 'Ye/Graduation (2007)'" }], 'Move 2 albums'])
  const result = (moved, failed = []) => ({ moved: moved.map((from) => ({ from, to: `Ye/${from.split('/')[1]}` })), failed, pictures_moved: [], removed_folders: [] })
  const previewed = [{ name: 'Kanye', plan: plan([move('Kanye/Graduation (2007)', 'Ye/Graduation (2007)', 3, 3)]) },
    { name: 'Kanye West', plan: plan([move('Kanye West/Graduation (2007)', 'Ye/Graduation (2007)', 3, 3), move('Kanye West/Donda (2021)', 'Ye/Donda (2021)', 2, 2)]) }]
  check('after the applies: each album the preview showed moving that the apply\'s own plan kept is said, never dropped; the names every album of which moved',
    M.refileAfter(previewed, [{ name: 'Kanye', plan: plan([move('x', 'y', 1, 0)]), results: result(['Kanye/Graduation (2007)']) },
      { name: 'Kanye West', plan: plan([move('Kanye West/Donda (2021)', 'Ye/Donda (2021)', 2, 2)], [{ album: 'Graduation', path: 'Kanye West/Graduation (2007)', reason: "'Ye/Graduation (2007)' is already there" },
        { album: 'Donda', path: 'Kanye West/Donda (2021)', reason: "'Ye/Donda (2021)' is already there" }]), results: result([]) }], twice),
    { stayed: ["Donda: stays - 'Ye/Donda (2021)' is already there"], emptied: ['Kanye'] })
  const one = [{ name: 'Kanye West', plan: plan([move('Kanye West/Donda (2021)', 'Ye/Donda (2021)', 2, 2)]) }]
  const oneView = M.refileView(one)
  check('...a name is empty only when every album of it moved: none refused at the preview or the apply, none failed - and not one never applied',
    [M.refileAfter(one, [{ name: 'Kanye West', plan: plan([]), results: result(['Kanye West/Donda (2021)']) }], oneView).emptied,
      M.refileAfter(one, [{ name: 'Kanye West', plan: plan([]), results: result([], [{ album: 'Donda', reason: "a tag wouldn't write" }]) }], oneView).emptied,
      M.refileAfter([{ name: 'Kanye West', plan: plan([move('Kanye West/Donda (2021)', 'Ye/Donda (2021)', 2, 2)], [{ album: 'X', path: 'Kanye West/X', reason: 'tagged as a different artist' }]) }],
        [{ name: 'Kanye West', plan: plan([]), results: result(['Kanye West/Donda (2021)']) }], oneView).emptied,
      M.refileAfter(one, [], oneView).emptied,
      //? an album filed under the name since the preview, its tag refusing at the apply: as many moved as
      //? were previewed, and still the name isn't empty
      M.refileAfter(one, [{ name: 'Kanye West', plan: plan([]), results: result(['Kanye West/Donda (2021)'], [{ album: 'Late Orchestration', reason: "a tag wouldn't write" }]) }], oneView).emptied,
      //? review: an album filed under the name since the preview, REFUSED by the apply's own plan (a
      //? collaboration): every album the preview showed moved, nothing failed - and the name still holds one
      M.refileAfter(one, [{ name: 'Kanye West', plan: plan([], [{ album: 'X', path: 'Kanye West/X', reason: 'a collaboration - its folder is its own' }]), results: result(['Kanye West/Donda (2021)']) }], oneView).emptied],
    [['Kanye West'], [], [], [], [], []])
  check('names listed: "a", "a and b", "a, b and c"', [M.listed(['a']), M.listed(['a', 'b']), M.listed(['a', 'b', 'c']), M.listed([])], ['a', 'a and b', 'a, b and c', ''])
  check('Move only with something to move and no problem', [M.canMove(view), M.canMove(M.refileView([{ name: 'x', plan: plan([]) }])), M.canMove(M.refileView([{ name: 'x', plan: plan([move('a', 'b', 1, 0)], [], ['MusicBrainz could not be reached just now']) }])), M.canMove(null)],
    [true, false, false, false])
  //? review: each name's plan says MusicBrainz's problem of its own - said once, not once a name
  check('...the problems every name\'s plan has, said once',
    M.refileView([{ name: 'Kanye', plan: plan([move('Kanye/Graduation (2007)', 'Ye/Graduation (2007)', 3, 3)], [], ['MusicBrainz could not be reached just now']) },
      { name: 'Kanye West', plan: plan([], [], ['MusicBrainz could not be reached just now', 'another problem']) }]).problems,
    ['MusicBrainz could not be reached just now', 'another problem'])
  check('a move\'s line and the button', [M.moveLine({ files: 2, retag: [1, 2] }), M.moveLine({ files: 1, retag: [] }), M.moveButton(1), M.moveButton(3)],
    ['2 tracks, 2 retagged', '1 track', 'Move 1 album', 'Move 3 albums'])
  check('what became of it, every name\'s results joined',
    [M.refileOutcome([{ moved: [{ from: 'a', to: 'b' }], failed: [], pictures_moved: ['artist.jpg'], removed_folders: ['Kanye West'] }], 'Ye'),
      M.refileOutcome([{ moved: [], failed: [{ album: 'Donda', reason: "a tag wouldn't write" }], pictures_moved: [], removed_folders: [] }], 'Ye')],
    [{ moved: 1, text: 'Moved 1 album into Ye/. Their pictures came too: artist.jpg. Kanye West/ was left empty and removed.', failures: [] },
      { moved: 0, text: 'Nothing was moved.', failures: ["Donda: a tag wouldn't write"] }])
  //? Needs a look's "Artist under two names" says how to fix it - in words the artist page's button carries
  const hint = /"artist_split": \{[\s\S]*?"hint": ([\s\S]*?),\n\s*"severity"/.exec(fs.readFileSync(path.join(UI, '..', 'src/metadata_health.py'), 'utf8'))?.[1].replace(/"\s*\n\s*"/g, '') ?? ''
  check('Needs a look\'s "Artist under two names" hint names the button the artist page draws',
    [hint.includes('Move albums to … on the artist\'s page'), /Move albums to \{facts\.name\}/.test(fs.readFileSync(path.join(UI, 'src/app/ArtistPage.tsx'), 'utf8'))], [true, true])
}

console.log('\nthe page\'s search (2.1.80): which titles hold the words typed, and whose a song is')
{
  check('a title as the words the search goes by: case and accents folded, "&" read as "and", an apostrophe closed up, anything else a gap',
    [A.titleWords('Ágætis byrjun'), A.titleWords("Don't Look Back (Live)"), A.titleWords('Rhythm & Blues'), A.titleWords('The Dark-Side: of/the Moon'), A.titleWords('  '), A.titleWords(null)],
    [['agætis', 'byrjun'], ['dont', 'look', 'back', 'live'], ['rhythm', 'and', 'blues'], ['the', 'dark', 'side', 'of', 'the', 'moon'], [], []])
  const holds = (title, text) => A.titleHolds(title, A.titleWords(text))
  check('every word typed is a word of the title - the last one need only begin one',
    [holds('Roseland NYC Live', 'rose'), holds('Roseland NYC Live', 'live rose'), holds('Roseland NYC Live', 'nyc l'), holds('Roseland NYC Live', 'ROSELAND NYC LIVE')],
    [true, true, true, true])
  check('...a word before the last is whole or nothing; a word in the middle of one never matches; a word not there fails it all',
    [holds('Roseland NYC Live', 'rose live'), holds('Roseland NYC Live', 'land'), holds('Roseland NYC Live', 'roseland paris'), holds('Dummy', 'dummy dummy')],
    [false, false, false, true])
  check('...accents and apostrophes typed or not; brackets and a leading "The" are words to find it by (a name drops them, a title here keeps them)',
    [holds('Ágætis byrjun', 'agæt'), holds('Homogenic', 'Homogén'), holds("Don't Look Back", 'dont'), holds('Dont Look Back', "don't l"), holds('Dummy (Deluxe Edition)', 'delu'), holds('The Bends', 'the b'), holds('R&B Hits', 'and')],
    [true, true, true, true, true, true, true])
  check('...no words typed: nothing holds them', [holds('Dummy', ''), holds('Dummy', ' - '), holds('', 'dummy'), holds(null, 'dummy')], [false, false, false, false])
  const rows = A.artistRows(HELD, [THIRD_G, DUMMY_G, PORTISHEAD_G, ROSELAND_G], LIBRARY, [group('rg-sour', 'Sour Times', '1994-08-01', { 'primary-type': 'Single' })])
  check('the page\'s rows whose title holds the words, in the page\'s order (newest first) - what you have and what you don\'t alike',
    [A.rowsCalled(rows, 'd').map((row) => row.title), A.rowsCalled(rows, 'TIMES s').map((row) => row.title), A.rowsCalled(rows, 'p').map((row) => [row.title, row.held]),
      A.rowsCalled(rows, 'live').map((row) => [row.title, row.kind]), A.rowsCalled(rows, 'zzz'), A.rowsCalled(rows, '  ')],
    [['Dummy'], ['Sour Times'], [['Portishead', true]], [['Roseland NYC Live', 'Live album']], [], []])
  const mine = [{ id: 's1', title: 'Roads', artist: 'Portishead', artistId: 'ar-portishead' }, { id: 's2', title: 'Roads', artist: 'Portishead', artistId: 'ar-other' },
    { id: 's3', title: 'Roads (live)', artist: 'PORTISHEAD' }, { id: 's4', title: 'Roads', artist: 'Someone Else' }, { id: 's5', title: 'Roads' }]
  check('the library\'s songs kept to the artist: by Navidrome\'s id when a song says one (never by a name another artist shares), by the name as names are compared when it says none',
    [A.songsBy(mine, { id: 'ar-portishead', name: 'Portishead' }).map((song) => song.id), A.songsBy(mine, { id: null, name: 'Portishead' }).map((song) => song.id),
      A.songsBy(mine, { id: 'ar-portishead', name: '' }).map((song) => song.id), A.songsBy([], { id: 'ar-portishead', name: 'Portishead' })],
    [['s1', 's3'], ['s3'], ['s1'], []])
  check('the search\'s words: the box, an artist only searched in what is here, nothing found (never said of lists that couldn\'t be read), a list cut at 500',
    [A.FIND_PLACEHOLDER, A.findLabel('Portishead'), A.findLabel(''), A.findOnlyHeld(), A.findOnlyHeld(true), A.noAlbumsFor('zzz', true), A.noAlbumsFor('zzz', false), A.noAlbumsFor('zzz', false, true),
      A.noSongsFor('zzz', true), A.noSongsFor('zzz', false), A.songsOnNoAlbum('zzz'), A.findCut(true, true), A.findCut(true, false), A.findCut(false, true), A.findCut(false, false)],
    ['Search their albums and songs', "Search Portishead's albums and songs", 'Search their albums and songs',
      "Only what you have of theirs is searched - their other albums and songs can't be found.", "Only what is in the collection of theirs is searched - their other albums and songs can't be found.",
      'No albums, singles or EPs of theirs for “zzz”.', 'None of their albums you have for “zzz”.', 'None of their albums in the collection for “zzz”.',
      'No songs of theirs for “zzz”.', 'None of their songs you have for “zzz”.', "Found songs of theirs for “zzz”, but none is on an album yet - there's nothing to get.",
      'Only their first 500 albums, and their first 500 singles and EPs, are searched.', 'Only their first 500 albums are searched.', 'Only their first 500 singles and EPs are searched.', ''])
}

/* ===== the page itself: app/ArtistPage.tsx, rendered with every answer given by hand ===== */

const PAGE = fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-artist-page-'))
execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
  'src/app/ArtistPage.tsx', 'src/app/ArtistPanel.tsx', '--rootDir', 'src', '--outDir', PAGE,
  '--module', 'commonjs', '--target', 'es2022', '--skipLibCheck', '--moduleResolution', 'node',
  '--lib', 'es2022,dom,dom.iterable', '--jsx', 'react-jsx', '--jsxImportSource', 'preact',
], { cwd: UI, stdio: 'inherit' })

//? JSX as plain objects, and hooks with a cursor whose effects run on commit - group.sim.cjs's stand-in
fs.mkdirSync(path.join(PAGE, 'node_modules/preact'), { recursive: true })
fs.writeFileSync(path.join(PAGE, 'node_modules/preact/index.js'), `exports.Fragment = 'fragment'\n`)
fs.writeFileSync(path.join(PAGE, 'node_modules/preact/jsx-runtime.js'), `
exports.jsx = exports.jsxs = (type, props, key) => ({ type, props: props || {}, key })
exports.Fragment = 'fragment'
`)
fs.writeFileSync(path.join(PAGE, 'node_modules/preact/hooks.js'), `
let current = null
function slot(init) { const i = current.cursor++; if (!(i in current.slots)) current.slots[i] = init(); return current.slots[i] }
const changed = (a, b) => !a || !b || a.length !== b.length || a.some((v, i) => !Object.is(v, b[i]))
exports.useState = (v) => { const s = slot(() => ({ v: typeof v === 'function' ? v() : v })); return [s.v, (x) => { s.v = typeof x === 'function' ? x(s.v) : x }] }
exports.useMemo = (f, deps) => { const s = slot(() => ({})); if (changed(s.deps, deps)) { s.v = f(); s.deps = deps } return s.v }
exports.useRef = (v) => slot(() => ({ current: v }))
exports.useEffect = exports.useLayoutEffect = (f, deps) => {
  const s = slot(() => ({}))
  if (changed(s.deps, deps)) { s.deps = deps; current.effects.push(s); s.f = f }
}
exports.root = (component) => {
  const root = { slots: [], cursor: 0, effects: [] }
  const render = (props) => {
    const outer = current; current = root; root.cursor = 0
    try { return component(props) } finally { current = outer }
  }
  render.commit = () => { for (const s of root.effects.splice(0)) { if (typeof s.cleanup === 'function') s.cleanup(); s.cleanup = s.f() } }
  return render
}
`)

//? Navidrome, MusicBrainz, the bridge and /library/owned: every ask kept, each answered when the test says
const write = (file, body) => fs.writeFileSync(path.join(PAGE, file), body)
write('api/musicbrainz.js', `
exports.getArtistFacts = (mbid) => globalThis.__page.ask('facts', mbid)
//? (2.1.79) the albums' browse and the singles and EPs', each asked - and answered - under its own name
exports.getDiscography = (mbid, studioOnly, signal, kinds = 'album') => globalThis.__page.ask(kinds === 'album' ? 'discography' : 'singles', mbid, studioOnly, ...(kinds === 'album' ? [] : [kinds]))
exports.getReleaseGroup = (id) => globalThis.__page.ask('releaseGroup', id)
//? (2.1.80) the page's search: MusicBrainz's songs of theirs, asked - and answered - under its own name
exports.searchSongs = (query, limit, signal) => globalThis.__page.ask('songs', query, limit, !!signal)
exports.searchSongsPath = (query, limit) => '/search_musicbrainz/songs?query=' + encodeURIComponent(query) + '&limit=' + limit
`)
write('api/store.js', `exports.navidromeAlbumFor = (releases) => globalThis.__page.ask('bridge', releases)\n`)
write('player/api.js', `
exports.artistAlbums = (id) => globalThis.__page.ask('artistAlbums', id)
exports.libraryArtists = (fresh) => globalThis.__page.ask('libraryArtists', !!fresh)
exports.artistIndexAge = () => globalThis.__page.indexAge
exports.prefetchAlbum = (id) => globalThis.__page.ask('prefetch', id)
exports.rememberQueue = (albums) => globalThis.__page.remembered.push(albums.map((album) => album.id))
exports.toQueueTrack = (song, album) => ({ id: song.id, albumId: album.id })
//? (2.1.80) the library's own search, for the page's box
exports.searchLibrary = (text, signal, page) => globalThis.__page.ask('library', text, page.counts, !!signal)
exports.dropPrefetch = () => {}
`)
write('player/Cover.js', `exports.Cover = function Cover() { return null }\n`)
write('player/icons.js', `exports.CheckIcon = exports.ChevronLeftIcon = exports.ChevronRightIcon = exports.ChevronDownIcon = exports.MoreIcon = exports.SearchIcon = exports.PlayIcon = exports.ShuffleIcon = exports.PinIcon = function Icon() { return null }\n`)
//? the app's one store of pins (2.0.0-player.18): what is pinned, given by the test, and every pin asked for kept
write('app/usePins.js', `
exports.usePins = () => globalThis.__page.pins
exports.setPinned = (target, on) => { globalThis.__page.pinned.push([target, on]); return Promise.resolve() }
exports.sayPins = (text) => globalThis.__page.said.push(text)
`)
write('app/ArchiveCover.js', `exports.ArchiveCover = function ArchiveCover() { return null }\n`)
write('app/context.js', `exports.usePlayerActions = () => ({ playTracks: (...args) => globalThis.__page.plays.push(args) })\n`)
write('app/pressingLists.js', `exports.keep = () => {}\nexports.kept = () => null\nexports.usualGet = (group) => ({ release: { title: group.title }, subtitle: group.title })\nexports.songGet = (album, recordings, pressings) => (pressings ? { release: { title: album.title }, song: recordings } : null)\n`)
write('app/useSheet.js', `exports.takeOpener = (event) => event?.currentTarget ?? null
exports.useSheet = (options) => { globalThis.__page.sheets.push(options) }
`)
//? the library's routes the artist page and its panel ask (2.0.0-player.45), each answered when the test says
write('api/library.js', `
exports.fetchArtist = (name, signal) => globalThis.__page.ask('summary', name, !!signal)
exports.previewArtistRefile = (name, mbid, signal) => globalThis.__page.ask('refilePreview', name, mbid, !!signal)
exports.applyArtistRefile = (name, mbid) => globalThis.__page.ask('refileApply', name, mbid)
exports.previewArtistImages = (name, options, signal) => globalThis.__page.ask('imagesPreview', name, options.artistMbid ?? null, !!signal)
exports.applyArtistImages = (name, choices, options) => globalThis.__page.ask('imagesApply', name, choices, options)
exports.searchArtists = (query, signal) => globalThis.__page.ask('artistSearch', query, !!signal)
`)
//? (2.0.0-player.61) what this person may do - the page reads it from the access store: a mount's `admin` says which
write('app/access.js', `exports.useAccess = () => ({ permissions: globalThis.__page.permissions, on: true, unverified: false })
exports.accessNow = exports.useAccess
//? (2.0.4) whether this reader runs deadwax (an error's own words, under its sentence): a listener's page unless a case says
exports.seesDetail = () => globalThis.__page.runs === true
`)
//? (2.0.13) the page's description: what it was asked with kept, and what it answers given by the test - by default
//? settled with none, so the albums wait for nothing more than they did
write('app/useDescription.js', `exports.useDescription = (kind, ids, page) => {
  globalThis.__page.describeAsks.push([kind, ids, page])
  return globalThis.__page.describing
}
`)
write('app/useOwned.js', `
exports.ownedNow = () => globalThis.__page.owned
exports.useOwned = () => globalThis.__page.owned
exports.whenOwned = () => globalThis.__page.owned ? Promise.resolve() : new Promise((resolve) => globalThis.__page.ownedWaiting.push(resolve))
`)

const W = globalThis.__page = {
  asks: [], open: [], owned: null, ownedWaiting: [], indexAge: 0, plays: [], remembered: [], sheets: [],
  pins: { pins: [], known: true, canSave: true, problem: null }, pinned: [], said: [],
  describeAsks: [], describing: { description: null, settled: true, holding: false },
  ask(name, ...args) {
    W.asks.push([name, ...args])
    let resolve, reject
    const promise = new Promise((yes, no) => { resolve = yes; reject = no })
    W.open.push({ name, args, resolve, reject })
    return promise
  },
}
const asked = (name) => W.asks.filter((one) => one[0] === name).map((one) => one.slice(1))
const outstanding = (name) => W.open.filter((one) => one.name === name)
function answer(name, value, which = () => true) {
  const at = W.open.findIndex((one) => one.name === name && which(...one.args))
  if (at < 0) throw new Error(`nothing asked of ${name}`)
  const [one] = W.open.splice(at, 1)
  if (value instanceof Error) one.reject(value)
  else one.resolve(typeof value === 'function' ? value(...one.args) : value)
}
function ownedAnswers(index) {
  W.owned = index ? { index, artists: [] } : { index: O.buildOwnedIndex([]), artists: [] }
  for (const resolve of W.ownedWaiting.splice(0)) resolve()
}
function reset() {
  W.asks.length = 0; W.open.length = 0; W.owned = null; W.ownedWaiting.length = 0; W.indexAge = 0; W.plays.length = 0; W.remembered.length = 0; W.sheets.length = 0
  W.pins = { pins: [], known: true, canSave: true, problem: null }; W.pinned.length = 0; W.said.length = 0
  W.describeAsks.length = 0; W.describing = { description: null, settled: true, holding: false }
  if (typeof forgetAnswers === 'function') forgetAnswers()
}

//? the albums' wait (ROWS_WAIT_MS) and the sections' (ABOUT_WAIT_MS): timers the test fires by hand -
//? every one at once, or (review) only those of one delay
const timers = []
globalThis.setTimeout = (fn, ms) => { const timer = { fn, ms, live: true }; timers.push(timer); return timer }
globalThis.clearTimeout = (timer) => { if (timer) timer.live = false }
const waitOver = () => { for (const timer of timers.splice(0)) if (timer.live) timer.fn() }
const fire = (ms) => {
  const due = timers.filter((timer) => timer.ms === ms)
  for (const timer of due) timers.splice(timers.indexOf(timer), 1)
  for (const timer of due) if (timer.live) timer.fn()
  return due.length
}

const hooks = require(path.join(PAGE, 'node_modules/preact/hooks.js'))
const { ArtistPage, ARTIST_GONE, PREFETCH_AT_ONCE, forgetKeptArtist } = require(path.join(PAGE, 'app/ArtistPage.js'))
const { PINS_UNSAVED: P_UNSAVED } = require(path.join(PAGE, 'app/PinToggle.js'))
//? (2.1.80) Search's kept MusicBrainz answers, which the page's search keeps its songs' answers in: emptied by reset()
const { forgetAnswers } = require(path.join(PAGE, 'app/searchAnswers.js'))

let tree = null
function find(test, within = tree) {
  const hits = []
  const visit = (node) => {
    if (!node || typeof node !== 'object') return
    if (Array.isArray(node)) { node.forEach(visit); return }
    if (test(node)) hits.push(node)
    visit(node.props?.children)
  }
  visit(within)
  return hits
}
function words(node) {
  if (node === null || node === undefined || node === false || node === true) return ''
  if (typeof node === 'string' || typeof node === 'number') return String(node)
  if (Array.isArray(node)) return node.map(words).join('')
  if (typeof node.type !== 'string' && node.type !== 'fragment') return ''
  return words(node.props?.children)
}
const byClass = (name) => (node) => typeof node.props?.class === 'string' && node.props.class.split(' ').includes(name)
const classed = (name) => find(byClass(name))
const rowKeys = () => find((node) => node.type === 'li' && byClass('app-artist-row')(node)).map((node) => node.key)
const rowLines = () => classed('app-artist-line-text').map(words)
const getChips = () => classed('app-result-get').map((node) => node.props['aria-label'])
const pills = () => classed('pl-pill').map((node) => [words(node), node.props.disabled])
const playsWords = () => words(classed('app-artist-plays')[0])

/** A page, mounted: draw it (effects and all), and again after answers land. */
function mount(props = {}) {
  //? (2.0.0-player.61) an admin has every permission; anyone else Get albums alone
  W.permissions = new Set(props.admin === false ? ['request'] : ['request', 'edit', 'library', 'downloads', 'server', 'people'])
  const render = hooks.root(ArtistPage)
  const opened = [], groups = [], gets = []
  const all = {
    id: 'ar-portishead', preview: null, navidromeOk: true, shown: true, onBack() {}, backLabel: 'Library',
    onOpenAlbum: (album) => opened.push(album), onOpenGroup: (group) => groups.push(group), onGet: (request) => gets.push(request), ...props,
  }
  const draw = (more = {}) => {
    Object.assign(all, more)
    tree = render(all)
    render.commit()
    return tree
  }
  //? drawn, its effects not yet run - as Preact does, which runs them after the browser paints
  const drawOnly = (more = {}) => {
    Object.assign(all, more)
    tree = render(all)
    return { commit: () => render.commit() }
  }
  const settled = async (more = {}) => {
    for (let round = 0; round < 4; round++) {
      draw(more)
      await settle()
    }
    return draw(more)
  }
  return { draw, drawOnly, settled, opened, groups, gets }
}

const PORTISHEAD_ARTIST = { id: 'ar-portishead', name: 'Portishead', musicBrainzId: PORTISHEAD, coverArt: 'ar-p', albumCount: 3, album: HELD }
const DISCOGRAPHY = { 'release-groups': [THIRD_G, DUMMY_G, PORTISHEAD_G], truncated: false }
const songsOf = (id) => ({ id, name: id, song: [{ id: `${id}-1` }, { id: `${id}-2` }] })

async function page() {
  console.log('\nthe page: the albums wait for every answer, then draw once, and keep their keys')
  {
    reset()
    const one = mount()
    one.draw()
    check('first frame: no rows yet, the sweep saying what it waits for', [rowKeys(), words(classed('app-asking')[0])], [[], 'Looking in your library…'])
    check('...Play and Shuffle there from the first frame, disabled, and the line saying so', [pills(), playsWords()],
      [[['Play', true], ['Shuffle', true]], 'Looking for their albums in your library…'])
    answer('artistAlbums', PORTISHEAD_ARTIST)
    await one.settled()
    check('Navidrome answered: MusicBrainz asked for the artist\'s albums, Studio only', asked('discography'), [[PORTISHEAD, true]])
    check('...still no rows: MusicBrainz and the library haven\'t answered', rowKeys(), [])
    answer('discography', DISCOGRAPHY)
    await one.settled()
    check('MusicBrainz answered, the library not: still waiting', rowKeys(), [])
    waitOver()
    await one.settled()
    check('the wait over: drawn - every row MusicBrainz has, Navidrome\'s albums claimed by title', rowKeys(), ['group:rg-third', 'group:rg-portishead', 'group:rg-dummy'])
    check('...and no verdict, and no Get, where only the library could say', [rowLines(), getChips()], [['2008', '1997 · in your library', '1994 · in your library · 2 pressings'], []])
    check('...Play still disabled: which copies are one album is the library\'s to say', pills().map((pill) => pill[1]), [true, true])
    ownedAnswers(LIBRARY)
    await one.settled()
    check('the library answered: the same rows, the same keys, Third "not in your library" with its Get',
      [rowKeys(), rowLines()[0], getChips()], [['group:rg-third', 'group:rg-portishead', 'group:rg-dummy'], '2008 · not in your library', ['Get Third']])
    check('the albums Play plays asked for, one copy of Dummy', asked('prefetch').map((one) => one[0]).sort(), ['nd-cd', 'nd-self'])
    while (outstanding('prefetch').length) answer('prefetch', songsOf)
    await one.settled()
    check('every album in hand: Play and Shuffle live', [pills(), playsWords()], [[['Play', false], ['Shuffle', false]], 'Plays the 2 albums you have'])
    classed('pl-pill')[0].props.onClick()
    check('Play: every album remembered for Info and the turntable, then the queue - Dummy once', [W.remembered, W.plays.map((p) => [p[0].map((t) => t.id), p[1], p[2]])],
      [[['nd-self', 'nd-cd']], [[['nd-self-1', 'nd-self-2', 'nd-cd-1', 'nd-cd-2'], 0, false]]])

    find((node) => node.type === 'button' && words(node) === 'Studio only')[0].props.onClick()
    one.draw()
    one.draw()
    check('Studio only off: asked again - the rows on screen meanwhile, busy', [asked('discography').slice(-1), rowKeys(), classed('app-artist-albums')[0].props['aria-busy']],
      [[[PORTISHEAD, false]], ['group:rg-third', 'group:rg-portishead', 'group:rg-dummy'], true])
    answer('discography', { 'release-groups': [...DISCOGRAPHY['release-groups'], ROSELAND_G] })
    await one.settled()
    check('...its answer drawn', rowKeys(), ['group:rg-third', 'group:rg-roseland', 'group:rg-portishead', 'group:rg-dummy'])

    const again = mount()
    again.draw()
    check('the page come back to (Back): its rows on the first frame, from the session', rowKeys(), ['group:rg-third', 'group:rg-roseland', 'group:rg-portishead', 'group:rg-dummy'])
    check('...asking MusicBrainz nothing again', asked('discography').length, 2)
    //? (2.0.13) its description still out (left before it came): the rows on the first frame all the same - the
    //? scroll put back needs them - the description, when it comes, in the room held for it (2.1.52)
    W.describing = { description: null, settled: false, holding: true }
    const thirdTime = mount()
    thirdTime.draw()
    check('...come back to with its description still out: the rows on the first frame still', rowKeys().length, 4)
    W.describing = { description: null, settled: true, holding: false }
  }

  console.log('\nthe page: MusicBrainz slow - what you have drawn, keyed as its rows will be')
  {
    reset()
    ownedAnswers(LIBRARY)
    const one = mount({ id: 'ar-portishead-2' })
    one.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-2' })
    await one.settled()
    waitOver()
    await one.settled()
    check('the wait over, MusicBrainz still out: one row per album you have, Dummy once', [rowKeys(), rowLines()],
      [['group:rg-portishead', 'group:rg-dummy'], ['1997 · in your library', '1994 · in your library · 2 pressings']])
    check('...and Play asks for one copy of Dummy', asked('prefetch').map((one) => one[0]).sort(), ['nd-cd', 'nd-self'])
    answer('discography', DISCOGRAPHY)
    await one.settled()
    check('MusicBrainz answering adds what you don\'t have and moves no key', rowKeys(), ['group:rg-third', 'group:rg-portishead', 'group:rg-dummy'])
  }

  console.log('\nthe page: Singles & EPs (2.1.79) - a second browse, mixed into the albums, its trouble its own')
  {
    reset()
    ownedAnswers(LIBRARY)
    const SOUR_G = group('rg-sour', 'Sour Times', '1994-08-01', { 'primary-type': 'Single' })
    const GLORY_G = group('rg-glory', 'Glory Times', '1995-03-01', { 'primary-type': 'EP' })
    const chip = (label) => find((node) => node.type === 'button' && byClass('app-chip')(node) && words(node) === label)[0]
    const notes = () => classed('app-search-empty').map(words)
    const busy = () => classed('app-artist-albums')[0].props['aria-busy']
    const ALBUMS = ['group:rg-third', 'group:rg-portishead', 'group:rg-dummy']
    const one = mount({ id: 'ar-portishead-singles' })
    one.draw()
    check('no chip before who they are is known', [!!chip('Studio only'), !!chip('Singles & EPs')], [false, false])
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-singles' })
    await one.settled()
    answer('discography', DISCOGRAPHY)
    await one.settled()
    check('the switch beside Studio only, off to begin with - and MusicBrainz asked for albums alone',
      [chip('Studio only').props['aria-pressed'], chip('Singles & EPs').props['aria-pressed'], asked('discography'), asked('singles'), rowKeys()],
      [true, false, [[PORTISHEAD, true]], [], ALBUMS])
    chip('Singles & EPs').props.onClick()
    one.draw()
    one.draw()
    check('on: their singles and EPs asked for, Studio only as it stands - the rows on screen meanwhile, busy, a line saying what is out',
      [asked('singles'), asked('discography').length, chip('Singles & EPs').props['aria-pressed'], rowKeys(), busy(), classed('app-asking-text').map(words)],
      [[[PORTISHEAD, true, 'single,ep']], 1, true, ALBUMS, true, ['Loading their singles and EPs…']])
    answer('singles', { 'release-groups': [SOUR_G, GLORY_G], truncated: false })
    await one.settled()
    check('...answered: mixed into the albums by year, each saying what it is, with its Get',
      [rowKeys(), rowLines(), getChips(), busy()],
      [['group:rg-third', 'group:rg-portishead', 'group:rg-glory', 'group:rg-dummy', 'group:rg-sour'],
        ['2008 · not in your library', '1997 · in your library', '1995 · EP · not in your library', '1994 · in your library · 2 pressings', '1994 · Single · not in your library'],
        ['Get Third', 'Get Glory Times', 'Get Sour Times'], false])
    check('...Play plays what it played: the albums you have', asked('prefetch').map((each) => each[0]).sort(), ['nd-cd', 'nd-self'])

    chip('Singles & EPs').props.onClick()
    one.draw()
    one.draw()
    check('off: the albums alone again, nothing asked', [rowKeys(), asked('singles').length, asked('discography').length], [ALBUMS, 1, 1])
    chip('Singles & EPs').props.onClick()
    one.draw()
    one.draw()
    check('on again: from the session, MusicBrainz asked nothing', [rowKeys().length, asked('singles').length], [5, 1])

    chip('Studio only').props.onClick()
    one.draw()
    one.draw()
    check('Studio only off with the switch on: both lists asked again, the rows staying',
      [asked('discography').slice(-1), asked('singles').slice(-1), rowKeys().length, busy()], [[[PORTISHEAD, false]], [[PORTISHEAD, false, 'single,ep']], 5, true])
    answer('discography', { 'release-groups': [...DISCOGRAPHY['release-groups'], ROSELAND_G] })
    await one.settled()
    check('...the albums\' answer in, the singles\' out: drawn with the singles as they last were, and a line for what is still out',
      [rowKeys().includes('group:rg-roseland'), rowKeys().includes('group:rg-sour'), classed('app-asking-text').map(words), busy()], [true, true, ['Loading their singles and EPs…'], true])
    const { MusicBrainzUnavailable } = require(path.join(PAGE, 'api/http.js'))
    answer('singles', new MusicBrainzUnavailable('MusicBrainz is unreachable right now'))
    await one.settled()
    const again = () => find((node) => node.type === 'button' && byClass('app-button')(node) && words(node) === 'Try again')
    check('MusicBrainz away for the singles: said of them alone, with Try again - the albums untouched, the singles\' rows gone (they answered another question)',
      [notes(), again().length, rowKeys()], [["Their singles and EPs can't be shown right now - try again in a few minutes."], 1, ['group:rg-third', 'group:rg-roseland', 'group:rg-portishead', 'group:rg-dummy']])
    again()[0].props.onClick()
    one.draw()
    check('Try again asks for the singles and EPs alone', [asked('singles').length, asked('discography').length], [3, 2])
    answer('singles', { 'release-groups': Array.from({ length: 3 }, (_, n) => group(`rg-s${n}`, `Single ${n}`, `200${n}`, { 'primary-type': 'Single' })), truncated: true })
    await one.settled()
    check('a list cut at 500 says so for itself', [notes(), rowKeys().length], [['Showing their first 500 singles and EPs.'], 7])

    const back = mount({ id: 'ar-portishead-singles' })
    back.draw()
    check('the page come back to: the switch as it was left, its rows on the first frame, nothing asked',
      [chip('Singles & EPs').props['aria-pressed'], rowKeys().length, asked('singles').length], [true, 7, 3])

    reset()
    ownedAnswers(LIBRARY)
    const none = mount({ id: 'ar-portishead-nosingles' })
    none.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-nosingles' })
    await none.settled()
    answer('discography', DISCOGRAPHY)
    await none.settled()
    chip('Singles & EPs').props.onClick()
    none.draw()
    none.draw()
    answer('singles', { 'release-groups': [] })
    await none.settled()
    check('no single or EP of theirs: said, so the switch isn\'t taken for broken - the albums as they were',
      [notes(), rowKeys()], [['No singles or EPs found - turn off Studio only to see them all.'], ALBUMS])

    //? (review) the switch turned off while its answer is out, Studio only toggled, then on: nothing of the old
    //? question is shown, its late answer draws nothing, and the new question is asked - no line left for ever
    reset()
    ownedAnswers(LIBRARY)
    const flip = mount({ id: 'ar-portishead-flip' })
    flip.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-flip' })
    await flip.settled()
    answer('discography', DISCOGRAPHY)
    await flip.settled()
    chip('Singles & EPs').props.onClick()
    flip.draw()
    flip.draw()
    chip('Singles & EPs').props.onClick()
    flip.draw()
    flip.draw()
    check('off while its answer is out: no line, not busy, the albums alone', [classed('app-asking-text').map(words), busy(), rowKeys()], [[], false, ALBUMS])
    answer('singles', { 'release-groups': [SOUR_G] })
    await flip.settled()
    check('...its late answer draws nothing', [rowKeys(), notes()], [ALBUMS, []])
    chip('Studio only').props.onClick()
    flip.draw()
    flip.draw()
    answer('discography', DISCOGRAPHY)
    await flip.settled()
    chip('Singles & EPs').props.onClick()
    const first = flip.drawOnly()
    check('Studio only toggled, then on again: on the frame before the new question is asked, no word of the old one', [classed('app-asking-text').map(words), notes(), busy()], [[], [], false])
    first.commit()
    flip.draw()
    check('...the new question asked (the answer called off was never kept), its line shown', [asked('singles').slice(-1), asked('singles').length, classed('app-asking-text').map(words)],
      [[[PORTISHEAD, false, 'single,ep']], 2, ['Loading their singles and EPs…']])
    //? MusicBrainz breaking off part way: the route's 200 with a `problem` is not their singles and EPs
    answer('singles', { 'release-groups': [SOUR_G], problem: 'the request failed' })
    await flip.settled()
    check('a list MusicBrainz broke off is never drawn as theirs: said, with Try again',
      [rowKeys(), notes(), again().length], [ALBUMS, ["Their singles and EPs can't be shown right now - try again in a few minutes."], 1])

    //? (review) a page come back to with the switch on and its answer not kept (it failed): the albums at once
    const kept = mount({ id: 'ar-portishead-flip' })
    kept.draw()
    check('come back to with the singles\' answer not kept: the albums on the first frame, never held back for it',
      [chip('Singles & EPs').props['aria-pressed'], rowKeys()], [true, ALBUMS])
  }

  console.log('\nthe page: a few albums asked for at a time')
  {
    reset()
    ownedAnswers(O.buildOwnedIndex([]))
    const many = Array.from({ length: 9 }, (_, n) => nd(`nd-${n}`, `Album ${n}`, 2000 + n))
    const one = mount({ id: 'ar-many' })
    one.draw()
    answer('artistAlbums', { id: 'ar-many', name: 'Many', album: many })
    await one.settled()
    check(`at most ${PREFETCH_AT_ONCE} out at once, in the page's order`, outstanding('prefetch').map((one) => one.args[0]), ['nd-8', 'nd-7', 'nd-6', 'nd-5'])
    answer('prefetch', songsOf)
    await one.settled()
    check('...the next as one answers', outstanding('prefetch').map((one) => one.args[0]), ['nd-7', 'nd-6', 'nd-5', 'nd-4'])
    while (outstanding('prefetch').length) { answer('prefetch', songsOf); await one.settled() }
    classed('pl-pill')[1].props.onClick()
    check('Shuffle: all nine remembered, every song queued, shuffled', [W.remembered[0]?.length, W.plays[0]?.[0].length, W.plays[0]?.[1], W.plays[0]?.[2]], [9, 18, null, true])
  }

  console.log('\nthe page: an artist opened from MusicBrainz')
  {
    reset()
    ownedAnswers(O.buildOwnedIndex([]))
    W.indexAge = 60_000
    const one = mount({ id: `mb:${YE}` })
    one.draw()
    check('Play and Shuffle there from the first frame, Navidrome being up', [pills().length, playsWords()], [2, 'Looking for their albums in your library…'])
    answer('libraryArtists', [{ id: 'ar-x', name: 'Someone else' }])
    await one.settled()
    check('not in a list kept a while: asked for afresh', asked('libraryArtists'), [[false], [true]])
    answer('libraryArtists', [{ id: 'ar-x', name: 'Someone else' }, { id: 'ar-ye', name: 'Ye', musicBrainzId: YE }])
    await one.settled()
    check('...and found there: their albums asked for', asked('artistAlbums'), [['ar-ye']])

    reset()
    ownedAnswers(O.buildOwnedIndex([]))
    const none = mount({ id: 'mb:aaaaaaaa-0000-4000-8000-000000000001' })
    none.draw()
    answer('libraryArtists', [])
    await none.settled()
    check('nobody of theirs in Navidrome (a list just asked for): said under the buttons, which stay', [asked('libraryArtists'), pills().length, playsWords()],
      [[[false]], 2, 'None of their albums are here to play.'])

    reset()
    ownedAnswers(O.buildOwnedIndex([]))
    const failing = mount({ id: 'mb:aaaaaaaa-0000-4000-8000-000000000002' })
    failing.draw()
    //? (2.0.4) as api/http.ts throws Navidrome's 502: said in a listener's words, never its address or its error
    answer('libraryArtists', new (require(path.join(PAGE, 'api/http.js')).ApiError)(502, "Navidrome couldn't be reached at http://navidrome:4533: All connection attempts failed", 'GET /navidrome/artists failed', false, null, null, '/navidrome/artists'))
    await failing.settled()
    const retry = find((node) => node.type === 'button' && words(node) === 'Try again' && byClass('pl-text-button')(node))
    check('the look failing: why, in a listener\'s words, and Try again', [words(classed('pl-notice')[0]), retry.length],
      ["Can't reach the music server right now. If it keeps happening, tell whoever runs deadwax.Try again", 1])
    retry[0].props.onClick()
    await failing.settled()
    check('...which looks again', asked('libraryArtists').length, 2)

    //? (review) an artist the music server no longer has - an old pin or link: a sentence for anyone, never
    //? "Navidrome has nothing by that id", and no Try again, which can't find them
    reset()
    const gone = mount({ id: 'nosuchartist' })
    gone.draw()
    answer('artistAlbums', new (require(path.join(PAGE, 'api/http.js')).ApiError)(404, 'Navidrome has nothing by that id', 'GET /navidrome/artists/nosuchartist failed', false, null, null, '/navidrome/artists/nosuchartist'))
    await gone.settled()
    check('an artist that\'s gone: said so, with no Try again',
      [words(classed('pl-notice')[0]), find((node) => node.type === 'button' && words(node) === 'Try again' && byClass('pl-text-button')(node)).length],
      [ARTIST_GONE, 0])

    reset()
    const away = mount({ id: 'mb:aaaaaaaa-0000-4000-8000-000000000003', navidromeOk: false })
    away.draw()
    check('Navidrome not answering: no Play to draw at all', pills().length, 0)
  }

  console.log('\nthe page: a row\'s lookup that lands after the page stopped showing opens nothing')
  {
    reset()
    ownedAnswers(LIBRARY)
    const one = mount({ id: `mb:${PORTISHEAD}` })  // the one page of theirs opened from MusicBrainz
    one.draw()
    answer('libraryArtists', [])
    await one.settled()
    answer('discography', { 'release-groups': [DUMMY_G] })
    await one.settled()
    check('held by the store\'s word, Navidrome having no artist for them: in your library', rowLines(), ['1994 · in your library · 2 pressings'])
    find((node) => byClass('app-artist-album')(node))[0].props.onClick()
    one.draw()
    check('the tap asks the bridge, the row faded while it looks', [asked('bridge'), classed('app-artist-album')[0].props.class], [[[[CD, VINYL]]], 'app-artist-album is-busy'])
    const hidden = one.drawOnly({ shown: false })
    answer('bridge', 'nd-cd')
    await settle()
    check('...gone to another tab, its answer landing before the effects ran: nothing opened there', [one.opened, one.groups], [[], []])
    hidden.commit()
    await one.settled()
    check('...nor after', [one.opened, one.groups], [[], []])
    one.draw({ shown: true })
    find((node) => byClass('app-artist-album')(node))[0].props.onClick()
    answer('bridge', 'nd-cd')
    await one.settled()
    check('...a tap with the page showing opens the album you have', one.opened.map((album) => album.id), ['nd-cd'])
    ownedAnswers(LIBRARY)
    await one.settled()
    answer('libraryArtists', [{ id: 'ar-p2', name: 'Portishead', musicBrainzId: PORTISHEAD }])
    await one.settled()
    check('Navidrome\'s artist found later (the library answered again): their albums asked for, the rows staying on screen meanwhile',
      [asked('artistAlbums').slice(-1), rowKeys()], [[['ar-p2']], ['group:rg-dummy']])
  }

  console.log('\nthe page: "MusicBrainz doesn\'t know who this is" only once the library has had its say')
  {
    reset()
    const one = mount({ id: 'ar-anon' })
    one.draw()
    answer('artistAlbums', { id: 'ar-anon', name: 'Anon', album: [nd('nd-a', 'Tape', 1990)] })
    await one.settled()
    waitOver()
    await one.settled()
    check('Navidrome has no id for them, the library hasn\'t answered: nothing claimed', words(classed('app-search-empty')[0]), '')
    ownedAnswers(O.buildOwnedIndex([]))
    await one.settled()
    check('...it has, and can\'t say either: said', words(classed('app-search-empty')[0]), "Only the albums you have are shown - their other albums can't be found.")
  }

  console.log('\nthe page: the pin (2.0.0-player.18)')
  {
    reset()
    const one = mount({ id: 'ar-pinme' })
    one.draw()
    //? the PinToggle element, drawn as it draws itself (a leaf with no hooks of its own)
    const pin = () => {
      const element = find((node) => typeof node.type === 'function' && node.type.name === 'PinToggle')[0]
      return element ? element.type(element.props) : undefined
    }
    check('drawn in the hero\'s top row from the first frame - not live while who they are isn\'t settled', [!!pin(), pin().props['aria-disabled'], words(pin())], [true, true, 'Pin'])
    pin().props.onClick()
    check('...its tap doing nothing then', W.pinned, [])
    //? the pins not answered yet: whether they are pinned isn't known, so "Pin" can't be claimed
    W.pins = { pins: null, known: false, canSave: true, problem: null }
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-pinme' })
    await one.settled()
    check('Navidrome named their MusicBrainz id, the pins not in yet: still not live', pin().props['aria-disabled'], true)
    W.pins = { pins: [], known: true, canSave: true, problem: null }
    one.draw()
    check('Navidrome named their MusicBrainz id: live', pin().props['aria-disabled'], false)
    pin().props.onClick()
    check('...a tap pins them by it, with Navidrome\'s id, their name and picture', W.pinned,
      [[{ kind: 'artist', mbid: PORTISHEAD, navidrome_id: 'ar-pinme', name: 'Portishead', cover: 'ar-p' }, true]])
    W.pins = { pins: [{ kind: 'artist', ref: `mb:${PORTISHEAD}`, label: 'Portishead', sub: '', state: 'present', navidrome_id: 'ar-other', cover: null, mbid: PORTISHEAD }], known: true, canSave: true, problem: null }
    one.draw()
    check('pinned (by their MusicBrainz id, whatever Navidrome\'s id was then): pressed, "Pinned"', [pin().props['aria-pressed'], words(pin())], [true, 'Pinned'])
    pin().props.onClick()
    check('...a tap unpins them', W.pinned.slice(-1).map((one) => one[1]), [false])
    W.pins = { pins: [], known: true, canSave: false, problem: null }
    one.draw()
    check('deadwax can\'t keep pins: not live', pin().props['aria-disabled'], true)
    pin().props.onClick()
    //? (2.0.4) and, to someone who doesn't run deadwax, to tell whoever does
    check('...a tap says why in the app\'s notice, and pins nothing', [W.said, W.pinned.length], [[`${P_UNSAVED}. Tell whoever runs deadwax.`], 2])
    W.pins = { pins: null, known: true, canSave: true, problem: "Couldn't get your pins: Failed to fetch" }
    one.draw()
    check('the pins couldn\'t be had: live all the same (not held for ever), reading "Pin"', [pin().props['aria-disabled'], words(pin())], [false, 'Pin'])

    reset()
    const anon = mount({ id: 'ar-anon-pin' })
    anon.draw()
    answer('artistAlbums', { id: 'ar-anon-pin', name: 'Anon', album: [nd('nd-a', 'Tape', 1990)] })
    await anon.settled()
    check('no MusicBrainz id from Navidrome, the library not answered: still not live', pin().props['aria-disabled'], true)
    ownedAnswers(O.buildOwnedIndex([]))
    await anon.settled()
    pin().props.onClick()
    check('...nobody can say one: live, pinning them by name and Navidrome\'s id', [pin().props['aria-disabled'], W.pinned],
      [false, [[{ kind: 'artist', mbid: null, navidrome_id: 'ar-anon-pin', name: 'Anon', cover: null }, true]]])
  }

  console.log('\nthe page: their description (2.0.13; always under Play since 2.1.52) - asked once who they are is settled, its room held meanwhile, the albums waiting for nothing of it')
  {
    reset()
    W.describing = { description: null, settled: false, holding: true }
    const one = mount({ id: 'ar-desc' })
    one.draw()
    const blocks = () => find((node) => node.type?.name === 'DescriptionBlock')
    check('first frame: not asked - Navidrome\'s artist and their facts still to come', W.describeAsks.at(-1), ['artist', null, 'ar-desc'])
    check('...its room held all the same: one block, an artist\'s, told to hold', blocks().map((node) => [node.props.kind, node.props.description, node.props.holding]), [['artist', null, true]])
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-desc' })
    await one.settled()
    check('Navidrome answered, the facts not: still not asked (deadwax\'s lookup of them is the facts\' own)', W.describeAsks.at(-1)[1], null)
    answer('facts', { mbid: PORTISHEAD, name: 'Portishead', genres: [], aliases: [], links: [], members: [] })
    await one.settled()
    check('...the facts in: asked by their MusicBrainz id and Navidrome\'s', W.describeAsks.at(-1).slice(0, 2), ['artist', { mbid: PORTISHEAD, navidromeId: 'ar-desc' }])
    answer('discography', DISCOGRAPHY)
    ownedAnswers(LIBRARY)
    await one.settled()
    check('every other answer in, the description not: the albums drawn - they wait for nothing of it - under the room still held', [rowKeys().length, blocks().map((node) => node.props.holding)], [3, [true]])
    const WIKI = { paragraph: { text: 'Portishead are an English electronic band.', source: 'wikipedia', url: 'https://en.wikipedia.org/wiki/Portishead_(band)' },
      subtitle: 'English band' }
    W.describing = { description: WIKI, settled: true, holding: false }
    await one.settled()
    check('...it answered: the paragraph in that same one block - under Play, above the albums - its subtitle not in it, the albums as they were',
      [rowKeys().length, blocks().map((node) => [node.props.kind, node.props.holding]), blocks()[0]?.props.description.paragraph.text, blocks()[0]?.props.description.subtitle], [3, [['artist', false]], WIKI.paragraph.text, null])
    const names = classed('app-artist-names')[0]
    const subtitle = classed('app-artist-subtitle')[0]
    check('...the subtitle under their name, in the hero (fixed in height: it moves nothing below), as text, its direction its own',
      [!!subtitle && find((node) => node === subtitle, names).length, subtitle?.props.children, subtitle?.props.dir,
        names.props.children.flat(Infinity).findIndex((node) => node?.type === 'h1') < names.props.children.flat(Infinity).indexOf(subtitle)], [1, 'English band', 'auto', true])
    const body = classed('app-artist-body')[0].props.children.flat ? classed('app-artist-body')[0].props.children.flat(Infinity) : []
    const at = (test) => body.findIndex((node) => node && typeof node === 'object' && test(node))
    check('...in the body after Play and before the albums', [at((node) => node.props?.class === 'app-artist-play') < at((node) => node.type?.name === 'DescriptionBlock'),
      at((node) => node.type?.name === 'DescriptionBlock') < at((node) => node.props?.class === 'app-artist-albums')], [true, true])
    check('...and never the body\'s last thing: the foot it went to when it came late is gone (2.1.52)', body.filter((node) => node && typeof node === 'object').at(-1)?.type?.name === 'DescriptionBlock', false)
  }
  console.log('\nthe page: a subtitle alone - drawn in the hero, nothing in the body')
  {
    reset()
    W.describing = { description: { paragraph: null, subtitle: 'Icelandic band' }, settled: true, holding: false }
    const one = mount({ id: 'ar-desc-sub' })
    one.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-desc-sub' })
    await one.settled()
    check('the subtitle in the hero; the block has nothing, and holds no room', [words(classed('app-artist-subtitle')[0]), find((node) => node.type?.name === 'DescriptionBlock').map((node) => [node.props.description, node.props.holding])], ['Icelandic band', [[null, false]]])
    W.describing = { description: null, settled: true, holding: false }
    one.draw()
    check('none: no subtitle line at all', classed('app-artist-subtitle').length, 0)
  }

  console.log('\nthe page: the library failed - its notice and Try again drawn - the description\'s room held all the same, never landing over them')
  {
    reset()
    W.describing = { description: null, settled: false, holding: true }
    const one = mount({ id: 'ar-desc-fail' })
    one.draw()
    answer('artistAlbums', new Error('Navidrome away'))
    await one.settled()
    //? (2.1.52) the room is there before the notice is, so a description landing later moves neither it nor Try again
    check('Navidrome failed: the notice drawn, the description asked all the same, its room still held',
      [find((node) => node.props?.class === 'pl-notice' && words(node).includes('Try again')).length > 0, W.describeAsks.at(-1)[1] !== null,
        find((node) => node.type?.name === 'DescriptionBlock').map((node) => node.props.holding)],
      [true, true, [true]])
  }

  console.log('\nthe page: the albums never wait for the description (2.1.52)')
  {
    reset()
    W.describing = { description: null, settled: false, holding: true }
    const one = mount({ id: 'ar-desc-2' })
    one.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-desc-2' })
    await one.settled()
    answer('facts', { mbid: PORTISHEAD, name: 'Portishead', genres: [], aliases: [], links: [], members: [] })
    answer('discography', DISCOGRAPHY)
    ownedAnswers(LIBRARY)
    await one.settled()
    check('the description still out, no timer fired: the albums drawn', rowKeys().length, 3)
  }
}
/* ===== the page's search (2.1.80): the box, their albums filtered on the device, their songs asked ===== */

async function search() {
  const { MusicBrainzUnavailable, ApiError } = require(path.join(PAGE, 'api/http.js'))
  const SOUR_G = group('rg-sour', 'Sour Times', '1994-08-01', { 'primary-type': 'Single' })
  const DUB_G = group('rg-dub', 'Dub Plate', '1996-02-01', { 'primary-type': 'EP' })
  const DUTCH_G = group('rg-dutch', 'Dutch Sessions', '2010-05-01', { 'secondary-types': ['Live'] })
  const WIDE = { 'release-groups': [THIRD_G, DUMMY_G, PORTISHEAD_G, ROSELAND_G, DUTCH_G], truncated: false }
  const SINGLES = { 'release-groups': [SOUR_G, DUB_G], truncated: false }
  const ALBUMS = ['group:rg-third', 'group:rg-portishead', 'group:rg-dummy']
  const SONG_COUNTS = { artistCount: 0, albumCount: 0, songCount: 100 }
  const query = (terms) => `arid:${PORTISHEAD} AND recording:(${terms})`
  const recording = (id, title, on) => ({ id, title, 'artist-credit': [{ name: 'Portishead', artist: { id: PORTISHEAD, name: 'Portishead' } }],
    releases: [{ id: `rel-${id}`, status: 'Official', date: on['first-release-date'], 'release-group': { id: on.id, title: on.title, 'primary-type': on['primary-type'], 'secondary-types': on['secondary-types'] ?? [] },
      media: [{ position: 1, track: [{ id: `t-${id}`, number: '1', title, length: 240000 }] }] }] })
  const mySong = (id, title, artistId, more = {}) => ({ id, title, artist: 'Portishead', artistId, albumId: 'nd-cd', album: 'Dummy', coverArt: 'al-nd-cd', ...more })
  const chip = (label) => find((node) => node.type === 'button' && byClass('app-chip')(node) && words(node) === label)[0]
  const box = () => classed('app-search-input')[0]
  const form = () => classed('app-artist-find')[0]
  const type = (text) => box().props.onInput({ currentTarget: { value: text } })
  const notes = () => classed('app-search-empty').map(words)
  const waits = () => classed('app-asking-text').map(words)
  //? the innermost section under that heading (the page itself is one too)
  const section = (title) => find((node) => node.type === 'section' && find((inner) => inner.type === 'h2' && words(inner) === title, node).length > 0).at(-1)
  const busy = (title) => section(title)?.props['aria-busy']
  const again = (within) => find((node) => node.type === 'button' && byClass('app-button')(node) && words(node) === 'Try again', within)
  //? a found song's row: Search's own, by its key
  const songRows = () => find((node) => node.type === 'button' && byClass('app-result')(node) && !byClass('app-song-album')(node)).map((node) => node.props['data-row'])
  const songRow = (key) => find((node) => node.type === 'button' && node.props['data-row'] === key)[0]
  /** A page of the artist's, drawn with Navidrome's and MusicBrainz's first answers in: Studio only on, as it begins. */
  async function open(id, more = {}) {
    const one = mount({ id, onOpenSongAlbum: (album, song) => one.songAlbums.push([album, [...song]]), onQueueMenu: (event, pick) => one.menus.push(pick), ...more })
    one.songAlbums = []
    one.menus = []
    one.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id })
    await one.settled()
    answer('discography', DISCOGRAPHY)
    await one.settled()
    return one
  }
  /** Typed, and drawn: the first draw runs what typing set off, the second shows it. */
  const typed = (one, text) => {
    type(text)
    one.draw()
    one.draw()
  }

  //? a page before this one left timers of its own (its waits): none of them is this search's
  const fresh = () => {
    reset()
    timers.length = 0
  }

  console.log('\nthe page\'s search (2.1.80): the box, and their albums - all of theirs, filtered on the device, at once')
  {
    fresh()
    ownedAnswers(LIBRARY)
    const bare = mount({ id: 'ar-find', onOpenSongAlbum() {} })
    bare.draw()
    check('the box is there from the first frame, empty, Search\'s own field in a form of the page\'s - bounded as Search\'s is',
      [form().type, form().props.role, box().props.value, box().props.placeholder, box().props['aria-label'], box().props.maxLength, box().props.type, box().props.enterKeyHint, !!section('Songs')],
      ['form', 'search', '', 'Search their albums and songs', 'Search their albums and songs', 200, 'search', 'search', false])
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-find' })
    await bare.settled()
    answer('discography', DISCOGRAPHY)
    await bare.settled()
    const one = bare
    one.songAlbums = []
    check('...named for the artist once they are known; the page as it always was under it',
      [box().props['aria-label'], rowKeys(), chip('Studio only').props['aria-pressed'], asked('discography'), asked('singles'), asked('library'), asked('songs')],
      ["Search Portishead's albums and songs", ALBUMS, true, [[PORTISHEAD, true]], [], [], []])

    typed(one, 'du')
    check('the first words typed: what you have of theirs for them is there AT ONCE, before MusicBrainz answers - and all of theirs is asked for, Studio only off (their albums, their singles and EPs)',
      [rowKeys(), rowLines(), asked('discography'), asked('singles'), box().props.value],
      [['group:rg-dummy'], ['1994 · in your library · 2 pressings'], [[PORTISHEAD, true], [PORTISHEAD, false]], [[PORTISHEAD, false, 'single,ep']], 'du'])
    check('...the two switches step aside while the box holds words; the lists still out are said, the section busy; a Songs section under it',
      [!!chip('Studio only'), !!chip('Singles & EPs'), waits(), busy('Albums'), busy('Songs'), notes()], [false, false, ['Searching their albums…', 'Searching their songs…'], true, true, []])
    answer('discography', WIDE, (mbid, studio) => studio === false)
    await one.settled()
    check('their albums in full answer: a live album found with Studio only on, saying what it is - UNDER the row already drawn, though it is the newer (nothing under a finger moves)',
      [rowKeys(), rowLines(), busy('Albums'), getChips()],
      [['group:rg-dummy', 'group:rg-dutch'], ['1994 · in your library · 2 pressings', '2010 · Live album · not in your library'], true, ['Get Dutch Sessions']])
    answer('singles', SINGLES)
    await one.settled()
    check('...their singles and EPs too: an EP found, saying what it is, with its Get - under the others; nothing out any more',
      [rowKeys(), rowLines().slice(-1), getChips(), busy('Albums'), waits()],
      [['group:rg-dummy', 'group:rg-dutch', 'group:rg-dub'], ['1996 · EP · not in your library'], ['Get Dutch Sessions', 'Get Dub Plate'], false, ['Searching their songs…']])
    typed(one, 'd')
    check('other words: the list laid out afresh, in the page\'s order (newest first) - instantly, MusicBrainz asked nothing more',
      [rowKeys(), asked('discography').length, asked('singles').length], [['group:rg-dutch', 'group:rg-dub', 'group:rg-dummy'], 2, 1])
    typed(one, 'TIMES so')
    check('every word must be in the title, the last as it begins - case folded: a single found',
      [rowKeys(), rowLines(), getChips()], [['group:rg-sour'], ['1994 · Single · not in your library'], ['Get Sour Times']])
    find((node) => byClass('app-artist-album')(node))[0].props.onClick()
    check('a found row opens as the page\'s rows do: the album you don\'t have', one.groups.map((each) => each.id), ['rg-sour'])
    getChips()
    classed('app-result-get')[0].props.onClick({ currentTarget: null })
    one.draw()
    check('...and its Get is the page\'s own: its pressings asked for, the chip busy', [asked('releaseGroup').slice(-1), classed('app-result-get')[0].props['aria-busy']], [[['rg-sour']], true])
    one.draw({ navidromeOk: false })
    one.draw({ navidromeOk: true })
    check('...and it goes on as Navidrome goes and comes back under the same words (3.0.32): the box is as it was, so nothing is called off',
      classed('app-result-get')[0].props['aria-busy'], true)
    typed(one, 'zzz')
    check('nothing of theirs for the words: said - of albums, singles and EPs, since all three were looked through', [rowKeys(), notes().filter((note) => note.includes('albums'))], [[], ['No albums, singles or EPs of theirs for “zzz”.']])
    answer('releaseGroup', { id: 'rg-sour', releases: [], problem: null })
    await one.settled()
    check('...the Get still out was called off as the box changed: a late answer opens nothing (3.0.32: looked at once it has landed - read before, it was empty either way)', one.gets, [])

    typed(one, '')
    check('the box emptied: the page exactly as it was - its rows, Studio only on, Singles & EPs off - with no Songs section and nothing asked',
      [rowKeys(), chip('Studio only').props['aria-pressed'], chip('Singles & EPs').props['aria-pressed'], !!section('Songs'), notes(), waits(), busy('Albums'), asked('discography').length, asked('singles').length],
      [ALBUMS, true, false, false, [], [], false, 2, 1])
    chip('Studio only').props.onClick()
    one.draw()
    one.draw()
    check('...and what the search asked is the page\'s own kept answer: Studio only turned off asks MusicBrainz nothing',
      [asked('discography').length, rowKeys()], [2, ['group:rg-dutch', 'group:rg-third', 'group:rg-roseland', 'group:rg-portishead', 'group:rg-dummy']])
  }

  console.log('\nthe page\'s search: kept for the artist across Back - the page come back to is the search as it was left')
  {
    fresh()
    ownedAnswers(LIBRARY)
    const DUMB_G = group('rg-dumb', 'Dumb Luck Sessions', '2012-03-01', { 'secondary-types': ['Live'] })
    //? what the search asks (Navidrome's artist is the page's own to ask again as it comes, as it always has)
    const counts = () => ['discography', 'singles', 'library', 'songs', 'releaseGroup'].map((name) => asked(name).length)
    const comeBack = (drawn = []) => mount({ id: 'ar-find-back', onOpenSongAlbum() {}, onDrawn: (all) => drawn.push(all) })
    const one = await open('ar-find-back')
    typed(one, 'dum')
    answer('discography', { 'release-groups': [...WIDE['release-groups'], DUMB_G], truncated: false }, (mbid, studio) => studio === false)
    answer('singles', SINGLES)
    await one.settled()
    form().props.onSubmit({ preventDefault() {} })
    one.draw()
    answer('songs', { recordings: [recording('r-a', 'Dum Dum', THIRD_G), recording('r-b', 'Dum Two', DUB_G)], count: 2 })
    await one.settled()
    fire(1500)
    one.draw()
    answer('library', { songs: [mySong('s-mine', 'Dum Mine', 'ar-find-back')] })
    await one.settled()
    const second = songRows()[1]
    songRow(second).props.onClick()
    one.draw()
    const left = { albums: rowKeys(), songs: songRows(), counts: counts() }
    check('as it was left: an album found under the one drawn first (though newer), MusicBrainz\'s songs with yours under them (the library landed late), a song opened - Enter\'s question the one asked',
      [left.albums, left.songs.length, left.songs[2], songRow(second)?.props['aria-expanded'], asked('songs')], [['group:rg-dummy', 'group:rg-dumb'], 3, 'song:s-mine', true, [[query('"dum"'), 25, true]]])

    const drawn = []
    const back = comeBack(drawn)
    const first = back.drawOnly()
    check('Back from an album: on its FIRST frame the box\'s words, the albums found and the songs in the order they were in, the open song still open - the switches still aside',
      [box().props.value, rowKeys(), songRows(), songRow(second)?.props['aria-expanded'], !!chip('Studio only'), busy('Albums'), busy('Songs')],
      ['dum', left.albums, left.songs, true, false, false, false])
    check('...the Songs section in the tree before the page says it is drawn (App puts the scroll back then)', [!!section('Songs'), drawn.length, (first.commit(), drawn.length)], [true, 0, 1])
    fire(200)
    fire(700)
    await back.settled()
    check('...and nothing in hand is asked again: no browse, no library search, no MusicBrainz question (Enter\'s answer is not asked over as the typing\'s)',
      [counts(), rowKeys(), songRows(), songRow(second)?.props['aria-expanded']], [left.counts, left.albums, left.songs, true])

    typed(back, 'glory')
    fire(200)
    fire(700)
    answer('library', new Error('Failed to fetch'))
    answer('songs', new MusicBrainzUnavailable('MusicBrainz is unreachable right now'))
    await back.settled()
    const failed = counts()
    check('both halves failed for other words: each said, with its Try again', [again(section('Songs')).length, notes().slice(-1)], [2, ["Their other songs can't be searched right now - try again in a few minutes."]])
    const after = comeBack()
    const frame = after.drawOnly()
    check('the page come back to with a half that had failed: its words in the box, nothing claimed of their songs - no failure left standing, no "no songs" - and the section busy',
      [box().props.value, notes().filter((note) => /song/i.test(note)), again(section('Songs')).length, busy('Songs')], ['glory', [], 0, true])
    frame.commit()
    check('...each asked again, at once (no pause: nobody is typing)', [asked('library').slice(-1), asked('songs').slice(-1), counts().map((count, at) => count - failed[at])],
      [[['glory', SONG_COUNTS, true]], [[query('glory*'), 25, true]], [0, 0, 1, 1, 0]])
    answer('library', { songs: [mySong('s-glory', 'Glory Box', 'ar-find-back')] })
    answer('songs', { recordings: [], count: 0 })
    await after.settled()
    check('...and answered', [songRows(), busy('Songs')], [['song:s-glory'], false])

    typed(after, '')
    const emptied = counts()
    const plain = comeBack()
    plain.draw()
    check('the box emptied, then the page left and come back to: the box empty, the page\'s own rows, its switches as they were, no Songs section - nothing asked',
      [box().props.value, rowKeys(), chip('Studio only')?.props['aria-pressed'], chip('Singles & EPs')?.props['aria-pressed'], !!section('Songs'), counts()],
      ['', ALBUMS, true, false, false, emptied])

    //? another artist chosen ("Which artist is this?") while the box holds words: the songs kept are the last one's
    fresh()
    ownedAnswers(O.buildOwnedIndex([{ path: 'Nirvana/Bleach (1989)', artist: 'Nirvana', album: 'Bleach', release_mbid: null, albumartist_mbids: [] }]))
    const managed = []
    const who = mount({ id: 'ar-find-who', admin: true, onManage: (request) => managed.push(request), onOpenSongAlbum() {} })
    who.draw()
    answer('artistAlbums', { id: 'ar-find-who', name: 'Nirvana', album: [nd('nd-bleach', 'Bleach', 1989)] })
    await who.settled()
    waitOver()
    await who.settled()
    find((node) => words(node) === 'Which artist is this?' && node.type === 'button')[0].props.onClick({ currentTarget: null })
    managed[0].onChosen({ mbid: NIRVANA_US, name: 'Nirvana', disambiguation: '90s US grunge band' })
    await who.settled()
    timers.length = 0
    typed(who, 'ble')
    fire(200)
    fire(700)
    const theirOwn = (mbid, terms) => `arid:${mbid} AND recording:(${terms})`
    answer('library', { songs: [] })
    answer('songs', { recordings: [{ ...recording('r-us', 'Bleached', THIRD_G), 'artist-credit': [{ name: 'Nirvana', artist: { id: NIRVANA_US, name: 'Nirvana' } }] }], count: 1 })
    await who.settled()
    check('an artist chosen here: their songs asked by the id chosen, and drawn', [asked('songs'), songRows().length], [[[theirOwn(NIRVANA_US, 'ble*'), 25, true]], 1])
    managed[0].onChosen({ mbid: NIRVANA_UK, name: 'Nirvana', disambiguation: '60s UK band' })
    who.draw()
    check('another chosen with words in the box: the last one\'s songs are not theirs - gone on the frame the choice is drawn, the section busy', [songRows(), busy('Songs')], [[], true])
    const other = mount({ id: 'ar-find-who', admin: true, onOpenSongAlbum() {} })
    const begun = other.drawOnly()
    check('...nor on the page come back to, though they are what was kept: the box\'s words, none of the other artist\'s songs', [box().props.value, songRows(), busy('Songs')], ['ble', [], true])
    begun.commit()
    fire(200)
    fire(700)
    check('...and the question is asked of the artist chosen now', asked('songs').slice(-1), [[theirOwn(NIRVANA_UK, 'ble*'), 25, true]])
  }

  console.log('\nthe page\'s search: MusicBrainz away is never "nothing found" - and an artist it can\'t be asked about')
  {
    fresh()
    ownedAnswers(LIBRARY)
    const one = await open('ar-find-away')
    typed(one, 'zzz')
    answer('discography', new MusicBrainzUnavailable('MusicBrainz is unreachable right now'), (mbid, studio) => studio === false)
    await one.settled()
    check('their albums in full not had, their singles still out: nothing claimed yet', [notes(), waits().includes('Searching their albums…')], [[], true])
    answer('singles', SINGLES)
    await one.settled()
    check('...settled: said that their other albums couldn\'t be searched, with Try again - never that none was found',
      [notes(), again(section('Albums')).length, rowKeys()], [["Their other albums can't be searched right now - try again in a few minutes."], 1, []])
    typed(one, 'du')
    check('...what you have, and the list that did answer, are searched all the same', [rowKeys(), notes()], [['group:rg-dub', 'group:rg-dummy'], ["Their other albums can't be searched right now - try again in a few minutes."]])
    again(section('Albums'))[0].props.onClick()
    one.draw()
    check('Try again asks for the list that failed alone', [asked('discography').slice(-1), asked('discography').length, asked('singles').length, busy('Albums')], [[[PORTISHEAD, false]], 3, 1, true])
    answer('discography', { 'release-groups': [...WIDE['release-groups']], truncated: true }, (mbid, studio) => studio === false)
    await one.settled()
    check('...answered, cut at 500: its rows under those drawn, and the cut said - so a miss isn\'t taken for "they made none"',
      [rowKeys(), notes()], [['group:rg-dub', 'group:rg-dummy', 'group:rg-dutch'], ['Only their first 500 albums are searched.']])
    typed(one, 'zzz')
    check('...said beside a miss too', notes().filter((note) => /album/.test(note)), ['No albums, singles or EPs of theirs for “zzz”.', 'Only their first 500 albums are searched.'])

    fresh()
    const anon = mount({ id: 'ar-find-anon', onOpenSongAlbum() {} })
    anon.draw()
    answer('artistAlbums', { id: 'ar-find-anon', name: 'Anon', album: [nd('nd-a', 'Tape', 1990), nd('nd-b', 'Reel', 1992)] })
    await anon.settled()
    ownedAnswers(O.buildOwnedIndex([]))
    await anon.settled()
    typed(anon, 'ta')
    check('an artist with no MusicBrainz id: the box all the same, for what you have of theirs - and a line saying so; MusicBrainz asked nothing',
      [rowKeys(), words(classed('app-artist-find-note')[0]), asked('discography'), asked('singles'), busy('Albums')],
      [['album:nd-a'], "Only what you have of theirs is searched - their other albums and songs can't be found.", [], [], false])
    fire(200)
    anon.draw()
    check('...their songs you have asked of the library, MusicBrainz not at all - however much is typed, and on Enter',
      [asked('library'), (typed(anon, 'tape'), fire(200), fire(700), form().props.onSubmit({ preventDefault() {} }), anon.draw(), asked('songs'))], [[['ta', SONG_COUNTS, true]], []])
    answer('library', { songs: [] }, (text) => text === 'tape')
    await anon.settled()
    typed(anon, 'zzz')
    fire(200)
    answer('library', { songs: [] }, (text) => text === 'zzz')
    await anon.settled()
    check('...nothing for the words: said of what you have alone, never of albums that can\'t be looked through',
      notes(), ['None of their albums you have for “zzz”.', 'None of their songs you have for “zzz”.'])
  }

  console.log('\nthe page\'s search: their songs - yours first, then MusicBrainz\'s, asked as Search asks')
  {
    fresh()
    ownedAnswers(LIBRARY)
    const one = await open('ar-find-songs')
    typed(one, 'ro')
    answer('discography', WIDE, (mbid, studio) => studio === false)
    answer('singles', SINGLES)
    await one.settled()
    check('two letters: nothing asked of the library before typing stops, nor of MusicBrainz at all', [asked('library'), asked('songs')], [[], []])
    fire(200)
    one.draw()
    check('...typing stopped (200 ms): the library\'s own search asked for its songs, as Search\'s Songs asks it', asked('library'), [['ro', SONG_COUNTS, true]])
    answer('library', { songs: [mySong('s-roads', 'Roads', 'ar-find-songs'), mySong('s-other', 'Roads', 'ar-someone')] })
    await one.settled()
    check('...yours by THEM drawn - a song of the same name by another artist never - and a line that more letters, or Enter, finds the rest; MusicBrainz still not asked',
      [songRows(), notes().slice(-1), (fire(700), asked('songs')), busy('Songs')], [['song:s-roads'], ["Type a little more, or press Search, to find their songs you don't have yet."], [], false])
    typed(one, 'road')
    check('three letters or more: MusicBrainz asked only once typing has stopped for 700 ms - for the artist by id, the last word still being typed',
      [asked('songs'), (fire(200), fire(700), asked('songs'))], [[], [[query('road*'), 25, true]]])
    typed(one, 'roads')
    fire(200)
    fire(700)
    answer('songs', { recordings: [recording('r-old', 'Roadhouse', THIRD_G)], count: 1 }, (asked) => asked === query('road*'))
    answer('library', { songs: [mySong('s-late', 'Roadhouse', 'ar-find-songs')] }, (text) => text === 'road')
    await one.settled()
    check('typed on: answers for the words before draw nothing (only the newest answer draws)', [songRows(), asked('songs').slice(-1), asked('library').slice(-1)], [[], [[query('roads*'), 25, true]], [['roads', SONG_COUNTS, true]]])
    answer('songs', { recordings: [recording('r-roads', 'Roads', DUMMY_G), recording('r-trip', 'Roads Trip', THIRD_G)], count: 40 })
    await one.settled()
    check('MusicBrainz first, the library still out: its rows wait for yours (so nothing drawn is pushed down)', [songRows(), busy('Songs'), waits()], [[], true, ['Searching their songs…']])
    answer('library', { songs: [mySong('s-roads', 'Roads', 'ar-find-songs')] })
    await one.settled()
    const mine = songRow('song:s-roads')
    const theirs = songRows()[1]
    check('...yours first, then MusicBrainz\'s less the song you have - Search\'s own rows; and that more match than are shown',
      [songRows().length, songRows()[0], words(find(byClass('app-result-title'), songRow(theirs))[0]), notes().slice(-1), busy('Songs')],
      [2, 'song:s-roads', 'Roads Trip', ['More songs match than are shown - add a word to narrow it.'], false])
    mine.props.onClick()
    check('a song of yours OPENS ITS ALBUM - this page plays only from Play and Shuffle: no play mark, and its row says so',
      [one.opened.slice(-1), W.plays.length, classed('app-result-play').length, words(find(byClass('app-visually-hidden'), mine)[0])],
      [[{ id: 'nd-cd', name: 'Dummy', artist: 'Portishead', coverArt: 'al-nd-cd' }], 0, 0, ', opens its album'])
    find(byClass('app-row-more'))[0].props.onClick({ currentTarget: null })
    check('...its ••• is the app\'s song menu, with the song', one.menus.map((pick) => [pick.label, pick.tracks]), [['Roads', [{ id: 's-roads', albumId: 'nd-cd' }]]])
    check('a song of theirs you don\'t have: a row that opens onto the albums it is on, its id clear of any of Search\'s',
      [songRow(theirs).props['aria-expanded'], songRow(theirs).props['aria-controls']], [false, 'app-song-albums-10001'])
    songRow(theirs).props.onClick()
    one.draw()
    const onAlbum = () => find((node) => node.type === 'button' && byClass('app-song-album')(node))
    check('...opened: the album it is on', [songRow(theirs).props['aria-expanded'], onAlbum().map((node) => words(find(byClass('app-result-title'), node)[0]))], [true, ['Third']])
    onAlbum()[0].props.onClick()
    check('...whose tap opens the album you don\'t have with the song marked, as Search does (app/songDoors.ts)', one.songAlbums, [[{ id: 'rg-third', title: 'Third' }, ['r-trip']]])
    const songGet = find((node) => node.type === 'button' && byClass('app-result-get')(node), section('Songs'))[0]
    songGet.props.onClick({ currentTarget: null })
    one.draw()
    answer('releaseGroup', { id: 'rg-third', releases: [{ id: 'rel-r-trip' }], problem: null })
    await one.settled()
    check('...and its Get is Search\'s: the album\'s pressings asked, the Sources sheet on one with the song', [asked('releaseGroup').slice(-1), one.gets], [[['rg-third']], [{ release: { title: 'Third' }, song: ['r-trip'] }]])

    const before = asked('songs').length
    form().props.onSubmit({ preventDefault() {} })
    one.draw()
    check('Enter: MusicBrainz asked at once, the last word whole - the rows for the same words staying on screen meanwhile; the library, answered, not asked again',
      [asked('songs').length - before, asked('songs').slice(-1), songRows().length, busy('Songs'), asked('library').length], [1, [[query('"roads"'), 25, true]], 2, true, 3])
    answer('songs', { recordings: [recording('r-roads', 'Roads', DUMMY_G)], count: 1 })
    await one.settled()
    check('...answered: the song you have, once, and nothing else - no word of a miss', [songRows(), notes().filter((note) => /song/i.test(note)), busy('Songs')], [['song:s-roads'], [], false])
    typed(one, 'roads ')
    fire(200)
    check('a space after the word: it is whole, so the question is Enter\'s - answered from the session, MusicBrainz asked nothing',
      [fire(700), asked('songs').length - before, songRows(), asked('library').length], [0, 1, ['song:s-roads'], 3])
    typed(one, 'ro')
    check('cut back below three letters: MusicBrainz\'s rows for the longer words are dropped', [songRows(), busy('Songs')], [[], true])

    typed(one, 'glory')
    fire(200)
    fire(700)
    answer('library', { songs: [] })
    answer('songs', new MusicBrainzUnavailable('MusicBrainz is unreachable right now'))
    await one.settled()
    check('MusicBrainz away for their songs: said, with Try again - never "no songs"', [notes().slice(-1), again(section('Songs')).length, busy('Songs')],
      [["Their other songs can't be searched right now - try again in a few minutes."], 1, false])
    again(section('Songs'))[0].props.onClick()
    one.draw()
    check('...Try again asks the same question', [asked('songs').slice(-1), busy('Songs')], [[[query('glory*'), 25, true]], true])
    answer('songs', { recordings: [], count: 0 })
    await one.settled()
    check('...and nothing found is said only when MusicBrainz answered with nothing', notes().slice(-1), ['No songs of theirs for “glory”.'])
    typed(one, 'glory b')
    fire(200)
    fire(700)
    answer('library', { songs: [] })
    answer('songs', new ApiError(422, "That search couldn't be read - try other words", 'failed'))
    await one.settled()
    check('words MusicBrainz refuses (the route\'s 422, with its words): said, with no Try again - it would be refused again',
      [notes().slice(-1), again(section('Songs')).length], [["That search couldn't be read - try other words"], 0])
    typed(one, 'glory bo')
    fire(200)
    fire(700)
    answer('library', { songs: [] })
    answer('songs', new MusicBrainzUnavailable('busy', true))
    await one.settled()
    check('MusicBrainz shedding searches: said as Search says it, with Try again', [notes().slice(-1), again(section('Songs')).length], [['Too many searches just now - try again in a moment.'], 1])
    typed(one, 'numb')
    fire(200)
    fire(700)
    answer('library', new Error('Failed to fetch'))
    answer('songs', { recordings: [recording('r-numb', 'Numb', DUMMY_G), recording('r-loose', 'Numb (demo)', { id: '', title: '' })], count: 2 })
    await one.settled()
    check('the library\'s search failing: said for itself, with its own Try again - MusicBrainz\'s rows drawn all the same',
      [songRows().length, again(section('Songs')).length, notes().filter((note) => /song/i.test(note))], [1, 1, []])
    again(section('Songs'))[0].props.onClick()
    one.draw()
    check('...which asks the library again', asked('library').slice(-1), [['numb', SONG_COUNTS, true]])

    typed(one, 'sour')
    fire(200)
    fire(700)
    answer('songs', { recordings: [recording('r-sour', 'Sour Times', SOUR_G)], count: 1 })
    await one.settled()
    check('the library slow: MusicBrainz\'s rows wait for it', songRows(), [])
    fire(1500)
    one.draw()
    const first = songRows()
    answer('library', { songs: [mySong('s-sour', 'Sour Times', 'ar-find-songs')] }, (text) => text === 'sour')
    await one.settled()
    check('...1.5 s at most, then drawn - and the library landing after that goes UNDER them, for these words', [first.length, songRows().length, songRows()[0] === first[0], songRows()[1]], [1, 2, true, 'song:s-sour'])

    one.draw({ shown: false })
    one.draw()
    one.draw({ shown: true })
    typed(one, '')
    typed(one, 'sour')
    check('the box emptied and the same words typed again: nothing of the last search shown until it is asked for', [songRows(), busy('Songs')], [[], true])
    fire(200)
    check('...and MusicBrainz\'s answer for them is the session\'s, taken with no request', [asked('songs').filter((each) => each[0] === query('sour*')).length], [1])
  }
}

async function manage() {
  const { RefileBody, ImagesBody, WhoBody, ArtistPanel } = require(path.join(PAGE, 'app/ArtistPanel.js'))
  const link = (n) => ({ label: `Link ${n}`, url: `https://example.org/${n}` })
  const member = (n, current) => ({ name: `Member ${n}`, mbid: `m${n}`, began: '1991', ended: current ? null : '1999', current, roles: n === 1 ? ['lead vocals', 'guitar'] : [] })
  const FULL = {
    mbid: PORTISHEAD, name: 'Portishead', sort_name: 'Portishead', type: 'Group', disambiguation: 'Bristol trip hop band', country: 'GB', area: 'United Kingdom',
    begin_area: 'Bristol', began: '1991', ended_on: '', ended: false, genres: ['trip hop', 'electronic'], aliases: ['Portis Head'],
    links: Array.from({ length: 10 }, (_, n) => link(n + 1)), members: [...Array.from({ length: 3 }, (_, n) => member(n + 1, true)), ...Array.from({ length: 9 }, (_, n) => member(n + 4, false))],
  }
  const titles = () => find((node) => node.type === 'h2' && byClass('app-section-title')(node)).map(words)
  const manageButtons = () => classed('app-artist-manage-button').map((node) => [words(node), node.props['aria-disabled'] ?? null])
  const factRows = () => classed('app-artist-fact').map((node) => [words(find((one) => one.type === 'dt', node)[0]), words(find((one) => one.type === 'dd', node)[0])])
  //? MusicBrainz's artists for a name: MatchList, a leaf with no hooks, drawn as it draws itself
  const matchRows = () => find((node) => typeof node.type === 'function' && node.type.name === 'MatchList')
    .flatMap((element) => find(byClass('app-artist-match'), element.type(element.props)))

  console.log('\nas the main page had it: the page\'s In your library, About and Line-up - drawn under the albums, in one go')
  {
    reset()
    const managed = [], followed = []
    const drawn = []
    const one = mount({ id: 'ar-portishead-full', admin: true, onManage: (request, opener) => managed.push([request, opener]), onMoved: (...args) => followed.push(args), onDrawn: (all) => drawn.push(all) })
    one.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-full' })
    await one.settled()
    check('who they are asked of MusicBrainz once their id is known - one request, the full facts', asked('facts'), [[PORTISHEAD]])
    check('...nothing drawn under the albums before they are', classed('app-artist-more').length, 0)
    ownedAnswers(LIBRARY)
    await one.settled()
    check('the library answered: each name it files them under asked of /library/artist, through a latestOnly (a signal)', asked('summary'), [['Portishead', true]])
    answer('discography', DISCOGRAPHY)
    answer('facts', FULL)
    await one.settled()
    check('...the albums drawn, the library\'s word still out: In your library and the rest wait for it', [rowKeys().length, classed('app-artist-more').length], [3, 0])
    answer('summary', summaryOf('Portishead', 'Portishead', { album_count: 3, track_count: 33, first_year: '1994', last_year: '2008', art: { fanart: 'fanart.jpg', logo: 'logo.png', thumb: 'artist.jpg' } }))
    await one.settled()
    check('everything answered: drawn, under the albums - In your library, About, Line-up', titles(), ['Albums', 'In your library', 'About', 'Line-up'])
    check('In your library: albums, tracks, size, years, the folder', factRows().slice(0, 5),
      [['Albums', '3'], ['Songs', '33'], ['Size', '400 MB'], ['Years', '1994–2008'], ['Folder', 'Portishead']])
    check('About: what tells them apart, then type, where from, founded, other names - no "Now" (the library files them as MusicBrainz names them)',
      [words(classed('app-artist-disambiguation')[0]), factRows().slice(5)],
      ['Bristol trip hop band', [['Type', 'Group'], ['From', 'Bristol'], ['Founded', '1991'], ['Other names', 'Portis Head']]])
    check('their genres, as tags', classed('app-artist-genre').map(words), ['trip hop', 'electronic'])
    const links = () => classed('app-artist-link')
    check('the links: eight, then a fold for the rest - each opening beside the app, its address in its tooltip',
      [links().length, links().every((a) => a.type === 'a' && a.props.target === '_blank' && a.props.rel === 'noopener' && a.props.title === a.props.href),
        words(classed('app-artist-fold')[0]), classed('app-artist-fold')[0].props['aria-expanded']],
      [8, true, '2 more links', false])
    classed('app-artist-fold')[0].props.onClick()
    one.draw()
    check('...opened: all ten, the fold saying Fewer', [links().length, words(classed('app-artist-fold')[0]), classed('app-artist-fold')[0].props['aria-expanded']], [10, 'Fewer links', true])
    const members = () => classed('app-artist-member')
    check('the line-up: the first ten (the current ones first), a past member stepped back, roles and years - "2 earlier members" behind a fold',
      [members().length, members()[0].props.class, words(members()[0]), members()[3].props.class, words(classed('app-artist-fold')[1])],
      [10, 'app-row app-artist-member', 'Member 1lead vocals, guitar1991–', 'app-row app-artist-member is-past', '2 earlier members'])
    //? review: the links' fold was pinned both ways, the line-up's only shut
    classed('app-artist-fold')[1].props.onClick()
    one.draw()
    check('...opened: all twelve, the fold saying Fewer members', [members().length, words(classed('app-artist-fold')[1]), classed('app-artist-fold')[1]?.props['aria-expanded']],
      [12, 'Fewer members', true])
    const hero = classed('app-artist-picture')[0]
    check('the hero: their background on disk, and their logo in their name\'s place (named as the name)',
      [hero.type, hero.props.src, find((node) => node.type === 'img' && byClass('app-artist-logo')(node))[0]?.props.alt,
        find((node) => node.type === 'img' && byClass('app-artist-logo')(node))[0]?.props.src],
      ['img', '/deadwax/library/artist/art?artist=Portishead&kind=fanart', 'Portishead', '/deadwax/library/artist/art?artist=Portishead&kind=logo'])
    check('an admin\'s: Artist images…, live - their one folder', manageButtons(), [['Artist images…', null]])
    classed('app-artist-manage-button')[0].props.onClick({ currentTarget: 'images-button' })
    const [request, opener] = managed[0]
    check('...its tap opens the panel for the pictures, for the folder of the name the library files them under',
      [request.mode, request.page, request.mbid, request.currentName, request.moveNames, request.imagesName, request.version, opener],
      ['images', 'ar-portishead-full', PORTISHEAD, 'Portishead', [], 'Portishead', 0, 'images-button'])
    one.draw({ managing: 'images' })
    check('...pressed while the panel shows it', classed('app-artist-manage-button')[0].props['aria-pressed'], true)
    request.onSaved()
    await one.settled()
    check('pictures saved: the library asked again, and the pictures on disk asked past the browser\'s cache',
      [asked('summary').length, classed('app-artist-picture')[0].props.src], [2, '/deadwax/library/artist/art?artist=Portishead&kind=fanart&v=1'])
    check('App told as the albums were drawn, then the sections under them - what it puts a scroll back on (review: a page a move made of another drew nothing on its first frame)',
      drawn, [false, true])
    answer('summary', summaryOf('Portishead', 'Portishead', { album_count: 3, track_count: 33, first_year: '1994', last_year: '2008', art: { fanart: 'fanart.jpg', logo: 'logo.png', thumb: 'artist.jpg' } }))
    await one.settled()
    //? review: the re-ask after a move was pinned only as wiring
    const albumsAsked = asked('artistAlbums').length, summariesAsked = asked('summary').length
    await one.settled({ refresh: 1 })
    check('App\'s refresh (a move Navidrome has had time to scan): Navidrome\'s albums and the library\'s word on their names asked again',
      [asked('artistAlbums').length - albumsAsked, asked('summary').length - summariesAsked], [1, 1])
    await one.settled({ refresh: 1 })
    check('...once for each new number, never again for the same one', [asked('artistAlbums').length - albumsAsked, asked('summary').length - summariesAsked], [1, 1])

    reset()
    ownedAnswers(LIBRARY)
    const plain = mount({ id: 'ar-portishead-full', admin: false, onManage: () => {} })
    plain.draw()
    check('not an admin: the same sections, no managing (the session\'s answers drawn at once)', [titles(), manageButtons()], [['Albums', 'In your library', 'About', 'Line-up'], []])
  }

  console.log('\n...a renamed artist: "Now: Ye", Move albums to Ye, and the page following them')
  {
    reset()
    ownedAnswers(YE_LIBRARY)
    const managed = [], followed = []
    const one = mount({ id: 'ar-kanye', admin: true, onManage: (request) => managed.push(request), onMoved: (...args) => followed.push(args) })
    one.draw()
    answer('artistAlbums', { id: 'ar-kanye', name: 'Kanye West', album: [nd('nd-donda', 'Donda', 2021, DONDA)] })
    await one.settled()
    check('Navidrome\'s "Kanye West", whose folder says Ye\'s id: both names the library files them under asked', asked('summary').map((one) => one[0]), ['Kanye West', 'Ye'])
    answer('discography', { 'release-groups': [group('rg-donda', 'Donda', '2021-08-29'), group('rg-bully', 'BULLY', '2025-03-01')] })
    answer('facts', { ...FULL, mbid: YE, name: 'Ye', type: 'Person', disambiguation: 'US rapper', began: '1977-06-08', begin_area: 'Atlanta', links: [], members: [], genres: [], aliases: ['Kanye West'] })
    answer('summary', summaryOf('Kanye West', 'Kanye West'), (name) => name === 'Kanye West')
    answer('summary', summaryOf('Ye', 'Ye', { first_year: '2025', last_year: '2025', art: { thumb: 'artist.jpg' } }), (name) => name === 'Ye')
    await one.settled()
    check('In your library: both names added up, each folder, and why there is no one folder',
      [factRows().slice(0, 1), words(classed('is-folder')[0])],
      [[['Albums', '2']], 'FoldersKanye West\nYeTheir albums are filed under 2 names - Kanye West and Ye'])
    check('About: "Now: Ye" first - Move albums to Ye on its row - then type and where from', [factRows().slice(5, 8).map((row) => row.join(': ')), words(classed('is-now')[0])],
      [['Now known as: Ye', 'Type: Person', 'From: Atlanta'], 'Now known asYeMove albums to Ye'])
    check('...and Born', factRows().find((row) => row[0] === 'Born'), ['Born', '8 June 1977'])
    check('an admin\'s: Artist images… (their pictures into Ye\'s folder) and Move albums to Ye', manageButtons().map((one) => one[0]), ['Artist images…', 'Move albums to Ye'])
    find((node) => byClass('app-artist-manage-button')(node) && words(node) === 'Move albums to Ye')[0].props.onClick({ currentTarget: null })
    check('...Move opens the panel for the names that aren\'t Ye, Ye\'s folder kept for the pictures',
      [managed[0].mode, managed[0].moveNames, managed[0].currentName, managed[0].imagesName, managed[0].mbid], ['refile', ['Kanye West'], 'Ye', 'Ye', YE])
    //? review: followed only from a page of a name every album of which moved
    managed[0].onMoved({ mbid: YE, name: 'Ye', moved: 1, emptied: [] })
    managed[0].onMoved({ mbid: YE, name: 'Ye', moved: 1, emptied: ['Kanye'] })
    managed[0].onMoved({ mbid: YE, name: 'Ye', moved: 1, emptied: ['kanye west'] })
    check('moved: the page told - to follow them by their MusicBrainz id, under their name now, only when its own name (Navidrome\'s "Kanye West") has no album left',
      followed, [['ar-kanye', { mbid: YE, name: 'Ye' }, false], ['ar-kanye', { mbid: YE, name: 'Ye' }, false], ['ar-kanye', { mbid: YE, name: 'Ye' }, true]])
    const back = mount({ id: 'ar-kanye', admin: true })
    back.draw()
    check('...and what the session kept of the page forgotten (its folders have moved): nothing drawn from it', [rowKeys(), classed('app-artist-more').length], [[], 0])
  }

  console.log('\n...their page by the name they have now: the other names still in use, Move albums to Ye - and the page stays')
  {
    reset()
    ownedAnswers(YE_LIBRARY)
    const managed = [], followed = []
    const one = mount({ id: 'ar-ye', admin: true, onManage: (request) => managed.push(request), onMoved: (...args) => followed.push(args) })
    one.draw()
    answer('artistAlbums', { id: 'ar-ye', name: 'Ye', musicBrainzId: YE, album: [nd('nd-bully', 'BULLY', 2025, BULLY)] })
    await one.settled()
    answer('discography', { 'release-groups': [group('rg-donda', 'Donda', '2021-08-29'), group('rg-bully', 'BULLY', '2025-03-01')] })
    answer('facts', { ...FULL, mbid: YE, name: 'Ye', type: 'Person', disambiguation: 'US rapper', began: '1977-06-08', begin_area: 'Atlanta', links: [], members: [], genres: [], aliases: ['Kanye West'] })
    answer('summary', summaryOf('Kanye West', 'Kanye West'), (name) => name === 'Kanye West')
    answer('summary', summaryOf('Ye', 'Ye', { first_year: '2025', last_year: '2025' }), (name) => name === 'Ye')
    await one.settled()
    check('Navidrome\'s "Ye", Donda still filed as Kanye West: never "Now: Ye" on Ye\'s own page - the name still in use, with Move albums to Ye',
      [words(classed('is-now')[0]), manageButtons().map((one) => one[0])], ['Also known here asKanye WestMove albums to Ye', ['Artist images…', 'Move albums to Ye']])
    find((node) => byClass('app-artist-manage-button')(node) && words(node) === 'Move albums to Ye')[0].props.onClick({ currentTarget: null })
    check('...Move moves the other name\'s albums, from this page', [managed[0].page, managed[0].name, managed[0].moveNames, managed[0].currentName], ['ar-ye', 'Ye', ['Kanye West'], 'Ye'])
    managed[0].onMoved({ mbid: YE, name: 'Ye', moved: 1, emptied: ['Kanye West'] })
    check('...moved, every album of Kanye West\'s included: this page - still Navidrome\'s Ye - stays where it is', followed, [['ar-ye', { mbid: YE, name: 'Ye' }, false]])
    managed[0].onMoved({ mbid: YE, name: 'Ye', moved: 1, emptied: [] })
    const mbPage = mount({ id: `mb:${YE}`, admin: true, onManage: (request) => managed.push(request), onMoved: (...args) => followed.push(args) })
    mbPage.draw()
    answer('libraryArtists', [{ id: 'ar-ye', name: 'Ye', musicBrainzId: YE }])
    answer('facts', { ...FULL, mbid: YE, name: 'Ye', links: [], members: [], genres: [], aliases: [] })
    answer('discography', { 'release-groups': [group('rg-bully', 'BULLY', '2025-03-01')] })
    await mbPage.settled()
    answer('artistAlbums', { id: 'ar-ye', name: 'Ye', musicBrainzId: YE, album: [nd('nd-bully', 'BULLY', 2025, BULLY)] })
    await mbPage.settled()
    while (outstanding('summary').length) answer('summary', (name) => summaryOf(name, name))
    await mbPage.settled()
    managed.length = 0
    find((node) => byClass('app-artist-manage-button')(node) && words(node) === 'Move albums to Ye')[0]?.props.onClick({ currentTarget: null })
    managed[0]?.onMoved({ mbid: YE, name: 'Ye', moved: 1, emptied: [] })
    check('...their page by MusicBrainz id is already where a move would take it (App changes nothing for it)', followed.slice(-1), [[`mb:${YE}`, { mbid: YE, name: 'Ye' }, true]])
    const findsBefore = asked('libraryArtists').length, albumsBefore = asked('artistAlbums').length
    await mbPage.settled({ refresh: 1 })
    check('App\'s refresh on a page by MusicBrainz id: Navidrome\'s artist for them found in a FRESH list (the scan may have made a new one), their albums asked again',
      [asked('libraryArtists').slice(findsBefore), asked('artistAlbums').length - albumsBefore], [[[true]], 1])
  }

  console.log('\n...MusicBrainz doesn\'t know who this is: Which artist is this?')
  {
    reset()
    ownedAnswers(O.buildOwnedIndex([{ path: 'Nirvana/Bleach (1989)', artist: 'Nirvana', album: 'Bleach', release_mbid: null, albumartist_mbids: [] }]))
    const managed = []
    const one = mount({ id: 'ar-nirvana', admin: true, onManage: (request) => managed.push(request) })
    one.draw()
    answer('artistAlbums', { id: 'ar-nirvana', name: 'Nirvana', album: [nd('nd-bleach', 'Bleach', 1989)] })
    await one.settled()
    waitOver()
    await one.settled()
    check('said, and for an admin, Which artist is this?', [words(classed('app-search-empty')[0]).startsWith('Only the albums you have are shown'), manageButtons().map((one) => one[0]).includes('Which artist is this?')],
      [true, true])
    find((node) => words(node) === 'Which artist is this?' && node.type === 'button')[0].props.onClick({ currentTarget: null })
    check('...its tap opens the panel to choose, with the page\'s name to search for', [managed[0].mode, managed[0].name, managed[0].mbid], ['who', 'Nirvana', null])
    managed[0].onChosen({ mbid: NIRVANA_US, name: 'Nirvana', disambiguation: '90s US grunge band' })
    await one.settled()
    check('chosen: the page is theirs - who they are and their albums asked by that id', [asked('facts'), asked('discography')], [[[NIRVANA_US]], [[NIRVANA_US, true]]])
    answer('facts', { ...FULL, mbid: NIRVANA_US, name: 'Nirvana', disambiguation: '90s US grunge band', links: [], members: [] })
    answer('discography', { 'release-groups': [group('rg-bleach', 'Bleach', '1989-06-15')] })
    if (outstanding('summary').length) answer('summary', summaryOf('Nirvana', 'Nirvana'))
    await one.settled()
    check('...the page says it was chosen here, with Change', [words(classed('app-artist-chosen')[0]), find((node) => byClass('app-artist-change')(node)).length],
      ['You chose who this is, for this visit. Change', 1])
    //? review: this was `asked('discography').length >= 1 && rowKeys().length > 0`, true whether the
    //? choice was kept or not - Navidrome's own Bleach drew a row either way
    const discAsked = asked('discography').length
    const again = mount({ id: 'ar-nirvana', admin: true })
    again.draw()
    check('...kept for the visit: the page come back to is theirs at once - their album (MusicBrainz\'s row) drawn from what was kept, nothing asked again',
      [rowKeys(), asked('discography').length - discAsked], [['group:rg-bleach'], 0])

    //? review: choosing another left the first one's facts up - for good, if MusicBrainz failed for the new one
    tree = null
    one.draw({ managing: null })
    find((node) => byClass('app-artist-change')(node))[0].props.onClick({ currentTarget: null })
    managed[1].onChosen({ mbid: NIRVANA_UK, name: 'Nirvana', disambiguation: '60s UK band' })
    await one.settled()
    const aboutOf = () => find((node) => node.type === 'section' && node.props['aria-labelledby'] === 'app-artist-about-title')[0]
    check('another chosen (Change): asked for by its id - and meanwhile nothing of the last one\'s said as theirs, Change still there',
      [asked('facts').slice(-1), classed('app-artist-disambiguation').length, classed('app-artist-facts').length, words(find(byClass('app-asking-text'), aboutOf())[0]),
        find((node) => byClass('app-artist-change')(node)).length],
      [[[NIRVANA_UK]], 0, 0, 'Loading…', 1])
    answer('facts', new Error('MusicBrainz is unreachable right now'), (mbid) => mbid === NIRVANA_UK)
    await one.settled()
    check('...MusicBrainz failing for them: said, with Try again - and Change, the way to another', [words(find(byClass('app-search-empty'), aboutOf())[0]),
      find((node) => node.type === 'button' && words(node) === 'Try again', aboutOf()).length, find((node) => byClass('app-artist-change')(node)).length, classed('app-artist-disambiguation').length],
      ["Artist details can't be loaded right now.", 1, 1, 0])

    reset()
    ownedAnswers(O.buildOwnedIndex([]))
    const plain = mount({ id: 'ar-nirvana-2', admin: false, onManage: () => {} })
    plain.draw()
    answer('artistAlbums', { id: 'ar-nirvana-2', name: 'Nirvana', album: [nd('nd-bleach', 'Bleach', 1989)] })
    await plain.settled()
    check('not an admin: said, and no way to choose', [words(classed('app-search-empty')[0]).startsWith('Only the albums you have are shown'), manageButtons()], [true, []])
  }

  console.log('\n...MusicBrainz not answering for who they are')
  {
    reset()
    ownedAnswers(LIBRARY)
    const one = mount({ id: 'ar-portishead-down' })
    one.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-down' })
    await one.settled()
    answer('discography', DISCOGRAPHY)
    answer('facts', new Error('MusicBrainz is unreachable right now'))
    answer('summary', summaryOf('Portishead', 'Portishead'))
    await one.settled()
    const about = find((node) => node.type === 'section' && node.props['aria-labelledby'] === 'app-artist-about-title')[0]
    check('About says so, with Try again - the albums and the library half drawn all the same',
      [words(find((node) => byClass('app-search-empty')(node), about)[0]), titles()], ["Artist details can't be loaded right now.", ['Albums', 'In your library', 'About']])
    find((node) => node.type === 'button' && words(node) === 'Try again', about)[0].props.onClick()
    await one.settled()
    //? review: only the second ask was pinned - the failure could have stayed on screen while it asked
    const aboutNow = find((node) => node.type === 'section' && node.props['aria-labelledby'] === 'app-artist-about-title')[0]
    check('...which asks again - the failure giving way to "Asking MusicBrainz…" while it does',
      [asked('facts').length, words(find(byClass('app-asking-text'), aboutNow)[0]), find(byClass('app-search-empty'), aboutNow).length], [2, 'Loading…', 0])
  }

  console.log('\n...the sections\' wait: under the albums once they are drawn, for MusicBrainz and the library, or ABOUT_WAIT_MS (review: none of it was pinned)')
  {
    const PORTISHEAD_SUMMARY = summaryOf('Portishead', 'Portishead', { album_count: 3, track_count: 33, first_year: '1994', last_year: '2008' })
    reset()
    ownedAnswers(LIBRARY)
    const norows = mount({ id: 'ar-portishead-norows' })
    norows.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-norows' })
    await norows.settled()
    answer('facts', FULL)
    answer('summary', PORTISHEAD_SUMMARY)
    await norows.settled()
    check('the library and MusicBrainz answered, MusicBrainz\'s albums still out: no albums yet, so nothing under them', [rowKeys().length, classed('app-artist-more').length], [0, 0])
    check('...not even once ABOUT_WAIT_MS is over - never drawn above albums still to come', [fire(3000) > 0, await norows.settled() && classed('app-artist-more').length], [true, 0])
    fire(1500)
    await norows.settled()
    check('...the albums drawn (ROWS_WAIT_MS): then the sections, in one go', [rowKeys().length > 0, titles()], [true, ['Albums', 'In your library', 'About', 'Line-up']])

    reset()
    ownedAnswers(LIBRARY)
    const slowmb = mount({ id: 'ar-portishead-slowmb' })
    slowmb.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-slowmb' })
    await slowmb.settled()
    answer('discography', DISCOGRAPHY)
    answer('summary', PORTISHEAD_SUMMARY)
    await slowmb.settled()
    check('the albums drawn and the library answered, MusicBrainz\'s facts still out: the sections wait for them', [rowKeys().length, classed('app-artist-more').length], [3, 0])
    fire(1500)
    await slowmb.settled()
    check('...past ROWS_WAIT_MS, still', classed('app-artist-more').length, 0)
    fire(3000)
    await slowmb.settled()
    check('...ABOUT_WAIT_MS over: drawn with what has answered - In your library first, About saying it is asking',
      [titles(), words(find(byClass('app-asking-text'), find((node) => node.type === 'section' && node.props['aria-labelledby'] === 'app-artist-about-title')[0])[0])],
      [['Albums', 'In your library', 'About'], 'Loading…'])
    //? the names change once drawn (a folder of theirs filed under another name): what it said stays while it is asked
    W.owned = { index: O.buildOwnedIndex([...A.everyOwned(LIBRARY), { path: 'Portishead Live/Roseland (1998)', artist: 'Portishead Live', album: 'Roseland', release_mbid: ROSELAND, albumartist_mbids: [PORTISHEAD] }]), artists: [] }
    await slowmb.settled()
    check('...their names changing once drawn: what In your library said stays, in its place, while the library is asked again',
      [titles(), factRows()[0], asked('summary').slice(-2).map((one) => one[0])], [['Albums', 'In your library', 'About'], ['Albums', '3'], ['Portishead', 'Portishead Live']])

    reset()
    const late = mount({ id: 'ar-portishead-late' })
    late.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-late' })
    await late.settled()
    answer('discography', DISCOGRAPHY)
    answer('facts', FULL)
    await late.settled()
    fire(1500)
    await late.settled()
    check('/library/owned slow (a restart walking a spun-down array): the albums drawn at ROWS_WAIT_MS, the sections waiting for the library', [rowKeys().length, classed('app-artist-more').length], [3, 0])
    fire(3000)
    await late.settled()
    check('...ABOUT_WAIT_MS over: drawn - In your library LAST, saying it is looking, so it can\'t land above About (review)',
      [titles(), words(find(byClass('app-asking-text'), find((node) => node.type === 'section' && node.props['aria-labelledby'] === 'app-artist-library-title')[0])[0])],
      [['Albums', 'About', 'Line-up', 'In your library'], 'Looking in your library…'])
    ownedAnswers(LIBRARY)
    await late.settled()
    answer('summary', PORTISHEAD_SUMMARY)
    await late.settled()
    check('...the library answering: filled in where it is, under what was already on screen', [titles(), factRows().slice(-5, -4)], [['Albums', 'About', 'Line-up', 'In your library'], [['Albums', '3']]])

    reset()
    const nothing = mount({ id: `mb:${NIRVANA_UK}` })
    nothing.draw()
    answer('libraryArtists', [])
    answer('facts', { ...FULL, mbid: NIRVANA_UK, name: 'Nirvana', links: [], members: [] })
    answer('discography', { 'release-groups': [group('rg-anaesthetic', 'Local Anaesthetic', '1971-01-01')] })
    await nothing.settled()
    fire(1500)
    fire(3000)
    await nothing.settled()
    ownedAnswers(LIBRARY)
    await nothing.settled()
    check('...drawn last and the library having nothing of theirs: said so, in its place', [titles(), words(find(byClass('app-search-empty'), find((node) => node.type === 'section' && node.props['aria-labelledby'] === 'app-artist-library-title')[0])[0])],
      [['Albums', 'About', 'In your library'], 'Nothing of theirs in your library.'])
  }

  console.log('\n...Artist images…: why it can\'t be used, a tap then refused, and the square on disk only once saved here')
  {
    reset()
    ownedAnswers(YE_LIBRARY)
    const managed = []
    const one = mount({ id: 'ar-kanye-unread', admin: true, onManage: (request) => managed.push(request) })
    one.draw()
    answer('artistAlbums', { id: 'ar-kanye-unread', name: 'Kanye West', album: [nd('nd-donda', 'Donda', 2021, DONDA)] })
    await one.settled()
    answer('discography', { 'release-groups': [group('rg-donda', 'Donda', '2021-08-29')] })
    answer('facts', { ...FULL, mbid: YE, name: 'Ye', links: [], members: [], genres: [], aliases: [] })
    answer('summary', summaryOf('Kanye West', 'Kanye West'), (name) => name === 'Kanye West')
    answer('summary', new Error('deadwax is unreachable'), (name) => name === 'Ye')
    await one.settled()
    check('the library couldn\'t say of the name their pictures go under: In your library from the rest, and Artist images… stepped back, saying why',
      [factRows()[0], manageButtons(), words(classed('app-artist-why')[0])],
      [['Albums', '1'], [['Artist images…', 'true'], ['Move albums to Ye', null]], "deadwax couldn't read their folder just now"])
    find((node) => byClass('app-artist-manage-button')(node) && words(node) === 'Artist images…')[0].props.onClick({ currentTarget: null })
    check('...a tap on it, while it can\'t be used, opens nothing', managed.length, 0)

    reset()
    ownedAnswers(LIBRARY)
    const thumbs = []
    const square = mount({ id: 'ar-portishead-square', admin: true, onManage: (request) => thumbs.push(request) })
    square.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-square' })
    await square.settled()
    answer('discography', DISCOGRAPHY)
    answer('facts', FULL)
    answer('summary', summaryOf('Portishead', 'Portishead', { art: { thumb: 'artist.jpg' } }))
    await square.settled()
    check('their square on disk and Navidrome\'s picture: Navidrome\'s shown (its own copy of that square)', typeof classed('app-artist-picture')[0].type, 'function')
    find((node) => byClass('app-artist-manage-button')(node) && words(node) === 'Artist images…')[0].props.onClick({ currentTarget: null })
    thumbs[0].onSaved()
    await square.settled()
    check('...pictures saved here: the square on disk, past the browser\'s cache - Navidrome\'s copy is cached', [classed('app-artist-picture')[0].type, classed('app-artist-picture')[0].props.src],
      ['img', '/deadwax/library/artist/art?artist=Portishead&kind=thumb&v=1'])
  }

  //? review (2.0.0-player.45): a failed /library/artist read drew "nothing of theirs" - or nothing at all
  console.log('\n...the library not answering for their names: said so, with Try again - never "nothing of theirs", never gone')
  {
    const PORTISHEAD_SUMMARY = summaryOf('Portishead', 'Portishead', { album_count: 3, track_count: 33, first_year: '1994', last_year: '2008', art: { fanart: 'fanart.jpg' } })
    const librarySection = () => find((node) => node.type === 'section' && node.props['aria-labelledby'] === 'app-artist-library-title')[0]
    const retry = () => find(byClass('app-artist-retry'), librarySection())[0]
    reset()
    ownedAnswers(LIBRARY)
    const managed = []
    const one = mount({ id: 'ar-portishead-unread-1', admin: true, onManage: (request) => managed.push(request) })
    one.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-unread-1' })
    await one.settled()
    answer('discography', DISCOGRAPHY)
    answer('facts', FULL)
    answer('summary', new Error('deadwax is unreachable'))
    await one.settled()
    check('the library couldn\'t say a word of their one name: In your library drawn all the same, in its place - saying so, with Try again',
      [titles(), words(find(byClass('app-search-empty'), librarySection())[0]), words(retry())],
      [['Albums', 'In your library', 'About', 'Line-up'], "deadwax couldn't read your library just now.", 'Try again'])
    check('...Artist images… still drawn, stepped back, saying why',
      [manageButtons(), words(classed('app-artist-why')[0])], [[['Artist images…', 'true']], "deadwax couldn't read their folder just now"])
    find((node) => byClass('app-artist-manage-button')(node) && words(node) === 'Artist images…')[0].props.onClick({ currentTarget: null })
    check('...a tap on it opening nothing', managed.length, 0)
    const back = mount({ id: 'ar-portishead-unread-1' })
    back.draw()
    check('...and the failure not kept: the page come back to asks the library again rather than drawing it', [rowKeys().length, classed('app-artist-more').length, outstanding('summary').length], [3, 0, 1])
    answer('summary', PORTISHEAD_SUMMARY)
    await back.settled()
    one.draw()
    retry().props.onClick()
    await one.settled()
    check('Try again: the library asked again, the button busy while it is',
      [outstanding('summary').length, retry().props['aria-busy']], [1, true])
    retry().props.onClick()
    await one.settled()
    check('...a second tap meanwhile asking nothing more', outstanding('summary').length, 1)
    answer('summary', PORTISHEAD_SUMMARY)
    await one.settled()
    check('...answered: what the library holds, where the failure was - Artist images… live', [titles(), factRows()[0], manageButtons()],
      [['Albums', 'In your library', 'About', 'Line-up'], ['Albums', '3'], [['Artist images…', null]]])

    reset()
    ownedAnswers(LIBRARY)
    const saved = []
    const two = mount({ id: 'ar-portishead-unread-2', admin: true, onManage: (request) => saved.push(request) })
    two.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-unread-2' })
    await two.settled()
    answer('discography', DISCOGRAPHY)
    answer('facts', FULL)
    answer('summary', PORTISHEAD_SUMMARY)
    await two.settled()
    find((node) => byClass('app-artist-manage-button')(node) && words(node) === 'Artist images…')[0].props.onClick({ currentTarget: null })
    saved[0].onSaved()
    await two.settled()
    answer('summary', new Error('deadwax is unreachable'))
    await two.settled()
    check('pictures saved, the library\'s word asked again and not had: what In your library said stays, in its place, saying so - About doesn\'t move up',
      [titles(), factRows()[0], words(classed('app-artist-stale')[0])],
      [['Albums', 'In your library', 'About', 'Line-up'], ['Albums', '3'], "deadwax couldn't read your library just now - this is what it said before. Try again"])
    check('...the hero keeping their picture on disk (asked past the cache), and Artist images… its folder as the library last said',
      [classed('app-artist-picture')[0].props.src, manageButtons()], ['/deadwax/library/artist/art?artist=Portishead&kind=fanart&v=1', [['Artist images…', null]]])
    retry().props.onClick()
    await two.settled()
    answer('summary', PORTISHEAD_SUMMARY)
    await two.settled()
    check('...Try again answered: the note gone', [classed('app-artist-stale').length, factRows()[0]], [0, ['Albums', '3']])
    //? their names changing (a folder of theirs filed under another), and the library answering for none of them
    W.owned = { index: O.buildOwnedIndex([...A.everyOwned(LIBRARY), { path: 'Portishead Live/Roseland (1998)', artist: 'Portishead Live', album: 'Roseland', release_mbid: ROSELAND, albumartist_mbids: [PORTISHEAD] }]), artists: [] }
    await two.settled()
    while (outstanding('summary').length) answer('summary', new Error('deadwax is unreachable'))
    await two.settled()
    check('...their names changing and the library answering for none of them: what it said of the old ones stays, saying so',
      [titles(), factRows()[0], classed('app-artist-stale').length], [['Albums', 'In your library', 'About', 'Line-up'], ['Albums', '3'], 1])

    reset()
    const three = mount({ id: 'ar-portishead-unread-3' })
    three.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-unread-3' })
    await three.settled()
    answer('discography', DISCOGRAPHY)
    answer('facts', FULL)
    await three.settled()
    fire(1500)
    fire(3000)
    await three.settled()
    ownedAnswers(LIBRARY)
    await three.settled()
    answer('summary', new Error('deadwax is unreachable'))
    await three.settled()
    check('drawn last (/library/owned slow) and then not answering for them: said so, where it is - never "Nothing of theirs" under their albums',
      [titles(), words(find(byClass('app-search-empty'), librarySection())[0])], [['Albums', 'About', 'Line-up', 'In your library'], "deadwax couldn't read your library just now."])
  }

  //? review: these rules were stated in the notes, and nothing held them there
  console.log('\n...the rules under them: who wins, what the sections wait for, a picture that won\'t load')
  {
    reset()
    const BLEACH = { path: 'Nirvana/Bleach (1989)', artist: 'Nirvana', album: 'Bleach', release_mbid: null, albumartist_mbids: [] }
    ownedAnswers(O.buildOwnedIndex([BLEACH]))
    const managed = []
    const one = mount({ id: 'ar-nirvana-tagged', admin: true, onManage: (request) => managed.push(request) })
    one.draw()
    answer('artistAlbums', { id: 'ar-nirvana-tagged', name: 'Nirvana', album: [nd('nd-bleach', 'Bleach', 1989)] })
    await one.settled()
    while (outstanding('summary').length) answer('summary', summaryOf('Nirvana', 'Nirvana'))
    waitOver()
    await one.settled()
    find((node) => words(node) === 'Which artist is this?' && node.type === 'button')[0].props.onClick({ currentTarget: null })
    managed[0].onChosen({ mbid: NIRVANA_UK, name: 'Nirvana', disambiguation: '60s UK band' })
    await one.settled()
    answer('facts', { ...FULL, mbid: NIRVANA_UK, name: 'Nirvana', disambiguation: '60s UK band', links: [], members: [] })
    await one.settled()
    check('an artist chosen: the page is theirs', [asked('facts').slice(-1), classed('app-artist-chosen').length], [[[NIRVANA_UK]], 1])
    //? an Edit panel apply writes the US band's id into the folder
    W.owned = { index: O.buildOwnedIndex([{ ...BLEACH, albumartist_mbids: [NIRVANA_US] }]), artists: [] }
    await one.settled()
    check('...the files then saying who they are: their word wins over the choice - asked by their id, "You chose" gone',
      [asked('facts').slice(-1), classed('app-artist-chosen').length], [[[NIRVANA_US]], 0])

    reset()
    ownedAnswers(LIBRARY)
    forgetKeptArtist(`mb:${PORTISHEAD}`)
    const slow = mount({ id: `mb:${PORTISHEAD}` })
    slow.draw()
    answer('facts', FULL)
    answer('discography', DISCOGRAPHY)
    await slow.settled()
    while (outstanding('summary').length) answer('summary', summaryOf('Portishead', 'Portishead'))
    await slow.settled()
    fire(1500)
    await slow.settled()
    check('opened from MusicBrainz, Navidrome still looking for them: the albums drawn at ROWS_WAIT_MS, the sections still waiting - Navidrome is the library\'s word too',
      [rowKeys().length, classed('app-artist-more').length, outstanding('libraryArtists').length > 0], [3, 0, true])
    while (outstanding('libraryArtists').length) answer('libraryArtists', [])
    await slow.settled()
    check('...Navidrome answered: drawn', titles(), ['Albums', 'In your library', 'About', 'Line-up'])

    reset()
    ownedAnswers(LIBRARY)
    const pics = []
    const broken = mount({ id: 'ar-portishead-broken', admin: true, onManage: (request) => pics.push(request) })
    broken.draw()
    answer('artistAlbums', { ...PORTISHEAD_ARTIST, id: 'ar-portishead-broken' })
    await broken.settled()
    answer('discography', DISCOGRAPHY)
    answer('facts', FULL)
    answer('summary', summaryOf('Portishead', 'Portishead', { art: { fanart: 'fanart.jpg', logo: 'logo.png' } }))
    await broken.settled()
    const logo = () => find((node) => node.type === 'img' && byClass('app-artist-logo')(node))[0]
    const heroWords = () => words(find((node) => node.type === 'h1' && byClass('app-artist-name')(node))[0])
    check('their background and logo on disk drawn', [classed('app-artist-picture')[0].props.src, logo()?.props.src],
      ['/deadwax/library/artist/art?artist=Portishead&kind=fanart', '/deadwax/library/artist/art?artist=Portishead&kind=logo'])
    classed('app-artist-picture')[0].props.onError()
    logo().props.onError()
    broken.draw()
    check('...neither loading: the hero falls back past them - to Navidrome\'s picture - and their name written out in the logo\'s place',
      [typeof classed('app-artist-picture')[0].type, logo(), heroWords()], ['function', undefined, 'Portishead'])
    find((node) => byClass('app-artist-manage-button')(node) && words(node) === 'Artist images…')[0].props.onClick({ currentTarget: null })
    pics[0].onSaved()
    await broken.settled()
    check('...pictures saved: asked for again, past the cache', classed('app-artist-picture')[0].props.src, '/deadwax/library/artist/art?artist=Portishead&kind=fanart&v=1')
  }

  console.log('\nthe artist page\'s panel: Move albums to …, across every name')
  {
    reset()
    const moved = [], settled = [], closed = []
    const request = { key: 1, mode: 'refile', page: 'ar-kanye', name: 'Kanye West', mbid: YE, currentName: 'Ye', moveNames: ['Kanye West', 'Kanye'], imagesName: 'Ye', version: 0,
      onMoved: (outcome) => moved.push(outcome) }
    const render = hooks.root(RefileBody)
    const props = { request, live: true, onClose: () => closed.push(1), onSettle: (mbid) => settled.push(mbid) }
    const draw = () => { tree = render(props); render.commit(); return tree }
    const drawn = async () => { for (let n = 0; n < 4; n++) { draw(); await settle() } }
    draw()
    check('each name\'s plan asked of the refile route\'s preview, by the artist\'s id, through a latestOnly', asked('refilePreview'), [['Kanye West', YE, true], ['Kanye', YE, true]])
    check('...meanwhile it says so, and Move can\'t be pressed', [words(classed('app-asking-text')[0]), classed('app-artist-panel-primary')[0].props.disabled], ['Working out the moves…', true])
    const plan = (moves, refused = [], problems = []) => ({ current_name: 'Ye', to_folder: 'Ye', artist_mbid: YE, moves, refused, problems, empty: !moves.length })
    answer('refilePreview', plan([{ album: 'Donda', path: 'Kanye West/Donda (2021)', target_path: 'Ye/Donda (2021)', files: 2, retag: [{}, {}] }]), (name) => name === 'Kanye West')
    answer('refilePreview', plan([], [{ album: 'Graduation', path: 'Misc/Graduation (2007)', reason: 'tagged as a different artist' }]), (name) => name === 'Kanye')
    await drawn()
    check('drawn as one: each move (where it is, where it goes, its tracks) and each album that stays, and why',
      [classed('app-artist-move').map((li) => classed('app-artist-move-path').length && words(li)), words(classed('app-artist-panel-primary')[0]), classed('app-artist-panel-primary')[0].props.disabled],
      [['Kanye West/Donda (2021)→ Ye/Donda (2021)2 tracks, 2 retagged', 'Misc/Graduation (2007)stays - tagged as a different artist'], 'Move 1 album', false])
    classed('app-artist-panel-primary')[0].props.onClick()
    draw()
    check('Move: the apply for each name with something to move - the route recomputing its plan - and none for a name with nothing',
      [asked('refileApply'), words(classed('app-artist-panel-primary')[0]), classed('app-artist-panel-primary')[0].props['aria-disabled']],
      [[['Kanye West', YE]], 'Moving…', 'true'])
    answer('refileApply', { plan: {}, results: { moved: [{ from: 'Kanye West/Donda (2021)', to: 'Ye/Donda (2021)' }], failed: [], pictures_moved: [], removed_folders: ['Kanye West'] } })
    await drawn()
    check('moved: the page told (by the artist\'s id, under their name now, the names left empty), the wait for Navidrome begun for the page moved from, and what happened said with Done',
      [moved, settled, words(classed('app-artist-panel-outcome')[0]), words(classed('app-artist-panel-primary')[0])],
      [[{ mbid: YE, name: 'Ye', moved: 1, emptied: ['Kanye West'] }], ['ar-kanye'], 'Moved 1 album into Ye/. Kanye West/ was left empty and removed.', 'Done'])
    classed('app-artist-panel-primary')[0].props.onClick()
    check('...Done closes the panel', closed.length, 1)

    reset()
    const told = []
    const two = hooks.root(RefileBody)
    const twoProps = { request: { ...request, moveNames: ['Kanye West', 'Kanye'], onMoved: (outcome) => told.push(outcome) }, live: true, onClose: () => {} }
    const drawTwo = async () => { for (let n = 0; n < 4; n++) { tree = two(twoProps); two.commit(); await settle() } }
    await drawTwo()
    answer('refilePreview', plan([{ album: 'Donda', path: 'Kanye West/Donda (2021)', target_path: 'Ye/Donda (2021)', files: 2, retag: [] }]), (name) => name === 'Kanye West')
    answer('refilePreview', plan([{ album: 'Graduation', path: 'Kanye/Graduation (2007)', target_path: 'Ye/Graduation (2007)', files: 3, retag: [] }]), (name) => name === 'Kanye')
    await drawTwo()
    classed('app-artist-panel-primary')[0].props.onClick()
    await drawTwo()
    check('two names to move: one at a time - the second only once the first has answered', asked('refileApply'), [['Kanye West', YE]])
    answer('refileApply', { plan: {}, results: { moved: [{ from: 'a', to: 'b' }], failed: [], pictures_moved: [], removed_folders: [] } })
    await drawTwo()
    check('...then the second', asked('refileApply'), [['Kanye West', YE], ['Kanye', YE]])
    twoProps.live = false
    await drawTwo()
    answer('refileApply', { plan: {}, results: { moved: [], failed: [{ album: 'Graduation', reason: "a tag wouldn't write" }], pictures_moved: [], removed_folders: [] } })
    await drawTwo()
    check('closed while the move was out: the page still told what moved - the outcome not drawn into a closed panel - and Kanye, whose album didn\'t, not left empty',
      [told, classed('app-artist-panel-outcome').length], [[{ mbid: YE, name: 'Ye', moved: 1, emptied: ['Kanye West'] }], 0])

    reset()
    const stuck = hooks.root(RefileBody)
    const stuckProps = { request: { ...request, moveNames: ['Kanye West'] }, live: true, onClose: () => {} }
    tree = stuck(stuckProps); stuck.commit()
    answer('refilePreview', plan([{ album: 'Donda', path: 'Kanye West/Donda (2021)', target_path: 'Ye/Donda (2021)', files: 2, retag: [] }], [], ['MusicBrainz could not be reached just now']))
    for (let n = 0; n < 4; n++) { tree = stuck(stuckProps); stuck.commit(); await settle() }
    check('a problem: said, and Move can\'t be pressed', [classed('is-warning').map(words), classed('app-artist-panel-primary')[0].props.disabled], [['MusicBrainz could not be reached just now'], true])

    //? review: what the loop does when nothing moved, when an apply fails, and what an apply's own plan refuses
    const body = (moveNames, more = {}) => {
      const told = [], waits = []
      const root = hooks.root(RefileBody)
      const props = { request: { ...request, moveNames, onMoved: (outcome) => told.push(outcome) }, live: true, onClose: () => {}, onSettle: (page) => waits.push(page), ...more }
      const drawn = async () => { for (let n = 0; n < 4; n++) { tree = root(props); root.commit(); await settle() } }
      return { told, waits, drawn }
    }
    const donda = { album: 'Donda', path: 'Kanye West/Donda (2021)', target_path: 'Ye/Donda (2021)', files: 2, retag: [] }
    const failures = () => classed('app-artist-panel-outcome').flatMap((node) => find(byClass('is-warning'), node)).map(words)

    reset()
    const none = body(['Kanye West'])
    await none.drawn()
    answer('refilePreview', plan([donda]))
    await none.drawn()
    classed('app-artist-panel-primary')[0].props.onClick()
    await none.drawn()
    answer('refileApply', { plan: plan([donda]), results: { moved: [], failed: [{ album: 'Donda', reason: "a tag wouldn't write: Permission denied" }], pictures_moved: [], removed_folders: [] } })
    await none.drawn()
    check('nothing moved (every tag refused): the page not told and no wait begun - nothing changed - and why said',
      [none.told, none.waits, words(find(byClass('app-artist-panel-note'), classed('app-artist-panel-outcome')[0])[0]), failures()],
      [[], [], 'Nothing was moved.', ["Donda: a tag wouldn't write: Permission denied"]])

    reset()
    const broke = body(['Kanye West', 'Kanye'])
    await broke.drawn()
    answer('refilePreview', plan([donda]), (name) => name === 'Kanye West')
    answer('refilePreview', plan([{ album: 'Graduation', path: 'Kanye/Graduation (2007)', target_path: 'Ye/Graduation (2007)', files: 3, retag: [] }]), (name) => name === 'Kanye')
    await broke.drawn()
    classed('app-artist-panel-primary')[0].props.onClick()
    await broke.drawn()
    answer('refileApply', new Error('deadwax is unreachable'))
    await broke.drawn()
    check('an apply that fails: none after it (what the preview said is no longer what is on disk), and the failure said',
      [asked('refileApply').map((one) => one[0]), broke.told, failures()], [['Kanye West'], [], ["The move didn't work. Try again - if it keeps happening, tell whoever runs deadwax."]])

    reset()
    const same = body(['Kanye', 'Kanye West'])
    await same.drawn()
    answer('refilePreview', plan([{ album: 'Graduation', path: 'Kanye/Graduation (2007)', target_path: 'Ye/Graduation (2007)', files: 3, retag: [] }]), (name) => name === 'Kanye')
    answer('refilePreview', plan([{ album: 'Graduation', path: 'Kanye West/Graduation (2007)', target_path: 'Ye/Graduation (2007)', files: 3, retag: [] }]), (name) => name === 'Kanye West')
    await same.drawn()
    check('two names moving folders of one name to one place: one move shown, the other staying and why - "Move 1 album"',
      [classed('app-artist-move').map(words), words(classed('app-artist-panel-primary')[0])],
      [['Kanye/Graduation (2007)→ Ye/Graduation (2007)3 tracks', "Kanye West/Graduation (2007)stays - another album moves to 'Ye/Graduation (2007)'"], 'Move 1 album'])
    classed('app-artist-panel-primary')[0].props.onClick()
    await same.drawn()
    answer('refileApply', { plan: plan([]), results: { moved: [{ from: 'Kanye/Graduation (2007)', to: 'Ye/Graduation (2007)' }], failed: [], pictures_moved: [], removed_folders: ['Kanye'] } })
    await same.drawn()
    check('...only the name with a move applied; the page told Kanye is empty, Kanye West not', [asked('refileApply').map((one) => one[0]), same.told.map((one) => one.emptied), same.waits],
      [['Kanye'], [['Kanye']], ['ar-kanye']])

    reset()
    const raced = body(['Kanye West'])
    await raced.drawn()
    answer('refilePreview', plan([donda]))
    await raced.drawn()
    classed('app-artist-panel-primary')[0].props.onClick()
    await raced.drawn()
    answer('refileApply', { plan: plan([], [{ album: 'Donda', path: 'Kanye West/Donda (2021)', reason: "'Ye/Donda (2021)' is already there" }]), results: { moved: [], failed: [], pictures_moved: [], removed_folders: [] } })
    await raced.drawn()
    check('an album the preview showed moving that the apply\'s own plan kept where it is: said, never dropped',
      [raced.told, failures()], [[], ["Donda: stays - 'Ye/Donda (2021)' is already there"]])

    reset()
    const stays = body(['Kanye West'])
    await stays.drawn()
    answer('refilePreview', plan([], [{ album: 'Donda', path: 'Kanye West/Donda (2021)', reason: "'03 Three.flac' can't be read, so its tags can't be written" }]))
    await stays.drawn()
    check('every album staying: each said with why, nothing to press - never "every album is already filed under Ye"',
      [classed('app-artist-move').map(words), classed('app-artist-panel-note').map(words).slice(-1), classed('app-artist-panel-primary')[0].props.disabled],
      [["Kanye West/Donda (2021)stays - '03 Three.flac' can't be read, so its tags can't be written"], ['Nothing can move - every album stays where it is, for the reason beside it.'], true])
    reset()
    const none2 = body(['Kanye West'])
    await none2.drawn()
    answer('refilePreview', plan([]))
    await none2.drawn()
    check('...and with nothing left under the old name at all, that it is all filed under Ye', classed('app-artist-panel-note').map(words).slice(-1), ['Nothing to move - every album is already filed under Ye.'])
  }

  console.log('\nthe artist page\'s panel: Artist images…')
  {
    reset()
    const saved = []
    const request = { key: 2, mode: 'images', page: 'ar-ye', name: 'Ye', mbid: YE, currentName: 'Ye', moveNames: [], imagesName: 'Ye', version: 0, onSaved: () => saved.push(1) }
    const render = hooks.root(ImagesBody)
    const props = { request, live: true }
    const drawn = async () => { for (let n = 0; n < 4; n++) { tree = render(props); render.commit(); await settle() } }
    await drawn()
    check('the pictures asked for, of the folder\'s name, by the artist\'s id, through a latestOnly', asked('imagesPreview'), [['Ye', YE, true]])
    const thumb = { kind: 'thumb', url: 'https://c/a.jpg', preview: 'https://c/a.jpg?w=600', source: 'wikidata', label: 'Wikidata image' }
    const banner = { kind: 'banner', url: 'https://f/b.jpg', preview: 'https://f/b.jpg', source: 'theaudiodb', label: 'TheAudioDB Banner' }
    const preview = {
      artist: 'Ye', path: 'Ye', folder_problem: null, album_count: 1, track_count: 2, total_size: 1, first_year: '2025', last_year: '2025', albums: [], art: { thumb: 'artist.jpg' },
      mbid: YE, mbid_source: 'given', matches: [], facts: { name: 'Ye', disambiguation: 'US rapper' }, candidates: [thumb, banner], best: { thumb, banner },
      kinds: [{ kind: 'thumb', label: 'Square image' }, { kind: 'banner', label: 'Banner' }, { kind: 'fanart', label: 'Background' }], plan: null,
      sources: { fanarttv: false, theaudiodb: true }, has_key: true, problems: [],
    }
    answer('imagesPreview', preview)
    await drawn()
    check('who the pictures are of, with Not them?', words(classed('app-artist-panel-who')[0]), 'Showing Ye (US rapper) Not them?')
    check('the note on the key not set', classed('app-artist-panel-note').map(words).some((text) => text.startsWith('fanart.tv isn\'t set up')), true)
    check('each slot: its name, the file on disk or none found, and Use another picture',
      classed('app-artist-slot').map((slot) => [words(find((node) => node.type === 'h3', slot)[0]), words(find((node) => byClass('app-artist-slot-line')(node), slot)[0] ?? ''), words(find((node) => byClass('app-artist-slot-more')(node), slot)[0] ?? '')]),
      [['Square image', 'artist.jpg on disk', 'Use another picture (1)'], ['Banner', '', 'Use another picture (1)'], ['Background', 'none found for this', 'Use another picture (2)']])
    const options = () => classed('app-artist-option').map((node) => [node.props['aria-label'], node.props['aria-pressed']])
    check('the best of each chosen to start with', options(), [['Wikidata image, from wikidata', true], ['TheAudioDB Banner, from theaudiodb', true]])
    classed('app-artist-option')[0].props.onClick()
    find((node) => byClass('app-artist-slot-more')(node))[2].props.onClick()
    await drawn()
    check('a tap on a chosen picture leaves its slot as it is; Use another picture puts any picture in any slot',
      [options(), find((node) => byClass('app-artist-slot-more')(node))[2].props['aria-expanded']],
      [[['Wikidata image, from wikidata', false], ['TheAudioDB Banner, from theaudiodb', true], ['Wikidata image, from wikidata', false], ['TheAudioDB Banner, from theaudiodb', false]], true])
    classed('app-artist-option')[2].props.onClick()
    find((node) => byClass('app-artist-replace-box')(node))[0].props.onChange({ currentTarget: { checked: true } })
    await drawn()
    classed('app-artist-panel-primary')[0].props.onClick()
    await drawn()
    check('Save: the pictures chosen, by slot, the artist\'s id and Replace - the route honours only what their sources offered',
      asked('imagesApply'), [['Ye', { banner: banner.url, fanart: thumb.url }, { artistMbid: YE, replace: true }]])
    answer('imagesApply', { artist: 'Ye', path: 'Ye', results: { mode: 'apply', dry_run: false, written: ['banner.jpg', 'fanart.jpg'], skipped: [], problems: [] }, art: { thumb: 'artist.jpg', banner: 'banner.jpg', fanart: 'fanart.jpg' } })
    await drawn()
    check('saved: said, the page told, and the slots now say the files are on disk',
      [words(classed('app-artist-panel-said')[0]), saved.length, words(find((node) => byClass('app-artist-slot-line')(node))[1])],
      ['Saved banner.jpg, fanart.jpg.', 1, 'banner.jpg on disk'])
    check('each picture in a box of its slot\'s shape - square for the square, wide for the rest, whatever the picture - so one loading moves nothing',
      classed('app-artist-slot').map((slot) => [...new Set(find((node) => node.type === 'img', slot).map((node) => node.props.class))]),
      [['app-artist-option-image is-square'], ['app-artist-option-image'], ['app-artist-option-image']])

    //? review: Save, while another artist's pictures were coming or after that look failed, wrote the last artist's
    find((node) => byClass('app-artist-panel-inline')(node))[0].props.onClick()
    await drawn()
    find((node) => node.type === 'form' && byClass('app-artist-search')(node))[0].props.onSubmit({ preventDefault() {} })
    await drawn()
    check('Not them?: a search for the name, its button busy while it is out - Save still live, the pictures still the ones shown',
      [asked('artistSearch').slice(-1), find((node) => node.type === 'button' && node.props.type === 'submit')[0].props['aria-busy'], classed('app-artist-panel-primary')[0].props.disabled],
      [[['Ye', true]], true, false])
    answer('artistSearch', { query: 'Ye', matches: [{ mbid: NIRVANA_UK, name: 'Nirvana', disambiguation: '60s UK band', country: 'GB', type: 'Group', matched_as: 'Nirvana' }] })
    await drawn()
    matchRows()[0].props.onClick()
    await drawn()
    check('another artist picked: their pictures asked for - and meanwhile Save can\'t be pressed, the slots giving way to saying whose pictures are coming',
      [asked('imagesPreview').slice(-1), classed('app-artist-panel-primary')[0].props.disabled, words(classed('app-asking-text')[0]), classed('app-artist-slot').length, classed('app-artist-panel-who').length],
      [[['Ye', NIRVANA_UK, true]], true, 'Looking for pictures of Nirvana…', 0, 0])
    classed('app-artist-panel-primary')[0].props.onClick()
    await drawn()
    check('...a press on it then sends nothing', asked('imagesApply').length, 1)
    answer('imagesPreview', new Error('fanart.tv is unreachable'))
    await drawn()
    check('...the look failing: said, with Try again - and Save still can\'t be pressed, nothing it would write on screen',
      [classed('is-warning').map(words), classed('app-artist-panel-primary')[0].props.disabled], [["Couldn't look for pictures just now. Try again - if it keeps happening, tell whoever runs deadwax."], true])
    find((node) => node.type === 'button' && words(node) === 'Try again')[0].props.onClick()
    check('...Try again asks again for the artist last picked, not the page\'s', asked('imagesPreview').slice(-1), [['Ye', NIRVANA_UK, true]])

    reset()
    const shut = hooks.root(ImagesBody)
    const shutProps = { request: { ...request, onSaved: () => saved.push(2) }, live: true }
    const drawShut = async () => { for (let n = 0; n < 4; n++) { tree = shut(shutProps); shut.commit(); await settle() } }
    await drawShut()
    answer('imagesPreview', preview)
    await drawShut()
    classed('app-artist-panel-primary')[0].props.onClick()
    shutProps.live = false
    await drawShut()
    answer('imagesApply', { artist: 'Ye', path: 'Ye', results: { mode: 'apply', dry_run: false, written: ['artist.jpg'], skipped: [], problems: [] }, art: { thumb: 'artist.jpg' } })
    await drawShut()
    check('closed while a save was out: the page still told - what it says not drawn into a closed panel', [saved.slice(-1), words(classed('app-artist-panel-said')[0])], [[2], ''])

    reset()
    const ambiguous = hooks.root(ImagesBody)
    const ambiguousProps = { request: { ...request, mbid: null, name: 'Nirvana', imagesName: 'Nirvana' }, live: true }
    const drawAmbiguous = async () => { for (let n = 0; n < 4; n++) { tree = ambiguous(ambiguousProps); ambiguous.commit(); await settle() } }
    await drawAmbiguous()
    const m1 = { mbid: NIRVANA_US, name: 'Nirvana', disambiguation: '90s US grunge band', country: 'US', type: 'Group', matched_as: 'Nirvana' }
    const m2 = { mbid: NIRVANA_UK, name: 'Nirvana', disambiguation: '60s UK band', country: 'GB', type: 'Group', matched_as: 'Nirvana' }
    answer('imagesPreview', { ...preview, mbid: null, facts: null, candidates: [], best: {}, matches: [m1, m2], problems: ['more than one artist in MusicBrainz goes by this name'] })
    await drawAmbiguous()
    check('nobody can say who: said, the search open, MusicBrainz\'s artists of the name to choose from - Save not live',
      [classed('is-warning').map(words), matchRows().map(words), classed('app-artist-panel-primary')[0].props.disabled],
      [['more than one artist in MusicBrainz goes by this name'], ['Nirvana90s US grunge band · Group · US', 'Nirvana60s UK band · Group · GB'], true])
    matchRows()[1].props.onClick()
    await drawAmbiguous()
    check('...one chosen: their pictures asked for by its id', asked('imagesPreview').slice(-1), [['Nirvana', NIRVANA_UK, true]])
  }

  console.log('\nthe artist page\'s panel: Which artist is this?')
  {
    reset()
    const chosen = [], closed = []
    const render = hooks.root(WhoBody)
    const props = { request: { key: 3, mode: 'who', page: 'ar-nirvana', name: 'Nirvana', mbid: null, currentName: null, moveNames: [], imagesName: null, version: 0, onChosen: (match) => chosen.push(match) }, live: true, onClose: () => closed.push(1) }
    const drawn = async () => { for (let n = 0; n < 4; n++) { tree = render(props); render.commit(); await settle() } }
    await drawn()
    check('the page\'s name searched as it opens, through a latestOnly', asked('artistSearch'), [['Nirvana', true]])
    answer('artistSearch', { query: 'Nirvana', matches: [
      { mbid: NIRVANA_US, name: 'Nirvana', disambiguation: '90s US grunge band', country: 'US', type: 'Group', matched_as: 'Nirvana' },
      { mbid: YE, name: 'Ye', disambiguation: 'US rapper', country: 'US', type: 'Person', matched_as: 'Kanye West' }] })
    await drawn()
    check('each with what tells them apart - and the name an alias matched', matchRows().map(words),
      ['Nirvana90s US grunge band · Group · US', 'Yeas Kanye West · US rapper · Person · US'])
    matchRows()[0].props.onClick()
    check('one chosen: the page told, and the panel closed', [chosen, closed.length], [[{ mbid: NIRVANA_US, name: 'Nirvana', disambiguation: '90s US grunge band' }], 1])

    reset()
    const shut = hooks.root(WhoBody)
    const shutProps = { ...props, live: true }
    const drawShut = async () => { for (let n = 0; n < 4; n++) { tree = shut(shutProps); shut.commit(); await settle() } }
    await drawShut()
    shutProps.live = false
    await drawShut()
    answer('artistSearch', { query: 'Nirvana', matches: [{ mbid: NIRVANA_US, name: 'Nirvana', disambiguation: '', country: 'US', type: 'Group', matched_as: 'Nirvana' }] })
    await drawShut()
    check('closed while its search was out: the answer not drawn into a closed panel', matchRows().length, 0)
  }

  console.log('\nthe artist page\'s panel itself: a sheet on a phone, a side panel on a desktop')
  {
    reset()
    const request = { key: 4, mode: 'refile', page: 'ar-kanye', name: 'Kanye West', mbid: YE, currentName: 'Ye', moveNames: ['Kanye West'], imagesName: 'Ye', version: 0 }
    //? each drawn by a root of its own (it has hooks: useRef, and useSheet's stand-in, which notes what it was asked)
    const drawPanel = (props) => hooks.root(ArtistPanel)(props)
    const sheet = drawPanel({ open: true, request, opener: { current: null }, onClose: () => {}, panel: 'sheet' })
    const box = (tree) => find((node) => byClass('app-artist-panel')(node), tree)[0]
    check('a phone\'s: modal, its own scroll lock, focus to its close button', [W.sheets[0].modal, W.sheets[0].lockClass, sheet.props.class, box(sheet).props['aria-modal'], box(sheet).props.tabIndex],
      [true, 'app-artist-panel-open', 'app-layer app-artist-panel-layer is-open', 'true', undefined])
    check('...titled for its job, and for whom', [words(find((node) => node.type === 'h2', sheet)[0]), words(find((node) => node.type === 'p', sheet)[0])], ['Move albums', 'Kanye West → Ye'])
    const panel = drawPanel({ open: true, request: { ...request, mode: 'images' }, opener: { current: null }, onClose: () => {}, panel: 'column' })
    check('a desktop\'s: a panel beside the page - not modal, its box a tab stop', [W.sheets[1].modal, panel.props.class, box(panel).props['aria-modal'], box(panel).props.tabIndex],
      [false, 'app-layer app-artist-panel-layer is-open is-panel is-column', 'false', -1])
    const shut = drawPanel({ open: false, request, opener: { current: null }, onClose: () => {}, panel: 'drawer', covered: false })
    const under = drawPanel({ open: true, request, opener: { current: null }, onClose: () => {}, panel: 'drawer', covered: true })
    check('inert while closed, and under the visualizer', [shut.props.inert, under.props.inert, W.sheets[3].covered], [true, true, true])
    const subtitle = (more) => words(find((node) => byClass('app-artist-panel-subtitle')(node), drawPanel({ open: true, request: { ...request, ...more }, opener: { current: null }, onClose: () => {}, panel: 'sheet' }))[0])
    check('...the names whose albums move, never the page\'s own (review: "Ye → Ye" on Ye\'s page)',
      [subtitle({ name: 'Ye', moveNames: ['Kanye West'] }), subtitle({ name: 'Ye', moveNames: ['Kanye', 'Kanye West'] }), subtitle({ mode: 'images', name: 'Ye' })],
      ['Kanye West → Ye', 'Kanye and Kanye West → Ye', 'Ye'])
  }
}

;(async () => {
  while (later.length) {
    await settle()
    later.shift()()
  }
  await page()
  await search()
  await manage()
  console.log(failures ? `\n${failures} FAILED` : '\nall passed')
  process.exit(failures ? 1 : 0)
})()


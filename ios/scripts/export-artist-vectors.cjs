#!/usr/bin/env node
/**
 * The artists' vectors for the iPhone app (Phase 4, slice 4 - notes/ios-specs/phase4-library.md 2.6 and 5.2): what the
 * web app's own TypeScript answers, written as one fixture the Swift ports in ios/DeadwaxKit/Sources/DeadwaxCore
 * (Artists.swift) replay (Tests/DeadwaxCoreTests/ArtistVectorTests.swift) - so the phone sorts, heads, finds and indexes
 * a list of artists, and lines up and plays an artist's albums, exactly as the web does, and a change to the web's
 * rules shows up as a fixture that no longer matches.
 *
 * Compiles, as the sims do, ui/src/lib/shelves.ts (sortArtistsBy, groupArtists, filterArtists, artistOrderFrom and the
 * index), lib/artistPage.ts (artistRows over Navidrome's albums alone, rowLine, playOrder, playsLine, inTurns,
 * albumCountLine, countText, ARTIST_ORDERS), lib/yourLibrary.ts (yourArtists and the empty words), lib/appFrame.ts (the
 * titles) and lib/whose.ts; and reads the few words and numbers that live in components (LibrarySection.tsx's Find
 * placeholder and sort label, ArtistPage.tsx's PREFETCH_AT_ONCE, ARTISTS_KEPT and ARTIST_GONE, persisted.ts's storage
 * key) from their source. Writes ios/DeadwaxKit/Tests/DeadwaxCoreTests/Fixtures/artists/artist-vectors.json:
 *
 *   lists      artist lists - fixed awkward names (a leading "The", accents, digits and symbols, other scripts, nameless,
 *              ties, counts missing) and seeded random ones either side of the index's 50 - under both orders: the
 *              order, the groups, the index, and Find's for several words typed (one, "e", keeping 50 or more of the
 *              larger lists, where the index hides only because something is typed)
 *   yours      yourArtists over artists and albums (unknown ids, none, an album twice, an artist with no id)
 *   rows       artistRows(held, null, null) over album lists: the rows, each row's line both ways, playOrder
 *   playOrders playOrder over rows as they come - an album twice, an empty id
 *   playsLine  every albums / in hand / settled / library / personal there is
 *   turns      inTurns driven step by step: what has been started after each settle and stop
 *   words      the words and numbers the Swift copies say - ARTIST_ORDERS and artistOrderFrom over saved values among
 *              them
 *   joined     (15 Nov, the albums you don't have - ArtistJoin.swift) artistRows(held, groups, index) over albums,
 *              MusicBrainz's groups and the library's folders - fixed ones crossed, and 30 seeded: the groups an album
 *              of yours claims (a row with a group and an album), and the rest as the page draws them (a row with a
 *              group and no album), in the web's order, each with its line both ways and its kind (groupKind, the
 *              Mac's Type). (A2, 9 Dec) And artistRows(held, groups, index, more) with their singles and EPs: the
 *              name rule both ways, the albums' answer out (null), a title both lists hold, a held single tied by its
 *              folder, the two cases 2.1.79's review found, a title two albums share, and 12 seeded - each claimed
 *              row with every album of yours it claims (the fix round: not only the one it opens - claimedAlbums)
 *   mbids      artistMbid over an artist's answer and the library's folders: their own id, the folders agreeing or
 *              not, a collaboration, by name, none
 *   find       (A4a, 9 Dec - ArtistFind.swift) the artist page's own search (2.1.80): titleWords and titleHolds over
 *              awkward titles and words typed, rowsCalled and rowsInPlace over rows (a place drawn twice, rows new since),
 *              rowPlace, songsBy (Navidrome's id, a name another shares, none), artistSongQuery (lib/searchQuery.ts:
 *              typing, a space after, Return, accents, other scripts, quotes, an id in capitals, none) and the words -
 *              fixed ones, and seeded ones on a seed of their own
 *
 * The rows' ties are ICU's localeCompare on the web (foldName(title), then the row's key), which nothing on Linux has:
 * the phone compares folded titles by code unit and keys as ASCII collates. Every row vector here is checked to be one
 * where the two agree - a list that would hold the phone to ICU itself throws, rather than writing a vector the port
 * can't meet (notes/ios.md, "Phase 4, slice 4").
 *
 * Every random choice is seeded, and the output is plain ASCII (anything else as a \u escape), so a run on any machine
 * writes the same bytes. Never edit the fixture by hand - change the TypeScript, then run this.
 *
 *   node ios/scripts/export-artist-vectors.cjs           write the fixture
 *   node ios/scripts/export-artist-vectors.cjs --check   write nothing; exit 1 when the fixture differs
 *
 * Needs ui/node_modules (tsc) and a writable TMPDIR, as the sims do.
 */

const { execFileSync } = require('child_process')
const fs = require('fs'), os = require('os'), path = require('path')

const REPO = path.resolve(__dirname, '..', '..')
const UI = path.join(REPO, 'ui')
const FIXTURE = path.join(REPO, 'ios', 'DeadwaxKit', 'Tests', 'DeadwaxCoreTests', 'Fixtures', 'artists', 'artist-vectors.json')
const CHECK = process.argv.includes('--check')
const OUT = fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-artist-vectors-'))

execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
  'src/lib/shelves.ts', 'src/lib/artistPage.ts', 'src/lib/yourLibrary.ts', 'src/lib/appFrame.ts', 'src/lib/whose.ts',
  'src/lib/searchQuery.ts', '--rootDir', 'src', '--outDir', OUT, '--module', 'commonjs', '--target', 'es2022',
  '--skipLibCheck', '--moduleResolution', 'node', '--lib', 'es2022,dom,dom.iterable',
], { cwd: UI, stdio: 'inherit' })

const S = require(path.join(OUT, 'lib/shelves.js'))
const A = require(path.join(OUT, 'lib/artistPage.js'))
const Y = require(path.join(OUT, 'lib/yourLibrary.js'))
const F = require(path.join(OUT, 'lib/appFrame.js'))
const W = require(path.join(OUT, 'lib/whose.js'))
const owned = require(path.join(OUT, 'lib/owned.js'))
//? (A2) groupKind, for the Mac's Type column - lib/artistPage.ts's own import, so it is compiled with it
const R = require(path.join(OUT, 'lib/searchResults.js'))
//? (A4a) artistSongQuery, the artist page's own search's question to MusicBrainz
const Q = require(path.join(OUT, 'lib/searchQuery.js'))

/** One constant out of a component's source, which the exporter can't compile without Preact: `export const NAME = …`. */
function sourceConst(file, name) {
  const text = fs.readFileSync(path.join(UI, file), 'utf8')
  const found = text.match(new RegExp(`export const ${name} = (.+)`))
  if (!found) throw new Error(`${file} has no ${name} any more`)
  return JSON.parse(found[1].trim().replace(/^'(.*)'$/, (_, inner) => JSON.stringify(inner)))
}

/** One quoted string that follows `key:` inside a component's source - the first after `after`. */
function sourceText(file, after, key) {
  const text = fs.readFileSync(path.join(UI, file), 'utf8')
  const from = text.indexOf(after)
  if (from < 0) throw new Error(`${file} has no ${after} any more`)
  const found = text.slice(from).match(new RegExp(`${key}: '([^']*)'`))
  if (!found) throw new Error(`${file}'s ${after} has no ${key} any more`)
  return found[1]
}

/* ===== seeded randomness ===== */

let seed = 4141
const rand = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648
const pick = (list) => list[Math.floor(rand() * list.length)]
const between = (low, high) => low + Math.floor(rand() * (high - low + 1))
const cp = (...points) => String.fromCodePoint(...points)

/* ===== the lists ===== */

/** Names that each test something: the article, accents, case, digits and symbols (`#`), other scripts, ligatures and
 *  fullwidth (NFKD), brackets (foldName drops the aside), "&", spaces, nothing. */
const AWKWARD = [
  'The Beatles', 'Beatles', 'beatles', 'Björk', 'Bjork', 'ABBA', 'a-ha', 'AC/DC', '!!!', '2Pac', '50 Cent', '808 State',
  'The The', 'The', 'the the', 'La Dispute', 'Sigur Rós', 'Ólafur Arnalds', 'Æthenor', 'Ølafur', 'Øyvind',
  '宇多田ヒカル', 'BTS (방탄소년단)', '(Untitled)', 'Мумий Тролль', 'Ἀφροδίτη', 'Sinéad O’Connor', "Guns N' Roses",
  'Simon & Garfunkel', 'Simon and Garfunkel', '&', cp(0x2163) + ' Play', cp(0xfb01) + 've', 'Ｆｕｌｌ', '  Spaces  ',
  'Zola Jesus', 'zZz', 'Ásgeir', 'Édith Piaf', 'edith piaf', '...And You Will Know Us', 'Ã', '',
]

function awkwardList() {
  return AWKWARD.map((name, at) => {
    const artist = { id: `ar-${at}`, name }
    //? counts with ties, a zero, and some missing (Navidrome leaves out what it doesn't count)
    if (at % 7 !== 3) artist.albumCount = [1, 3, 3, 12, 0, 2, 7][at % 7]
    if (at % 5 === 0) artist.coverArt = `ar-ar-${at}`
    return artist
  })
}

const WORDS = ['Black', 'Sabbath', 'Low', 'Cure', 'Portishead', 'Massive', 'Attack', 'Air', 'Blur', 'Pulp', 'Suede',
  'Orbital', 'Slowdive', 'Ride', 'Lush', 'Moby', 'Tricky', 'Burial', 'Bonobo', 'Caribou', 'Mogwai', 'Yo La Tengo']
const DECOR = ['Ö', 'é', 'ñ', 'ç', 'Å', 'ø', 'ß', '&', '!', '-', '.', "'", '(Live)', '[Remix]']
const SCRIPTS = ['坂本龍一', 'ΟΔΟΣ', 'Кино', 'שלום', 'نور', 'ไทย', '방탄', 'カネコアヤノ']

function randomName() {
  const roll = rand()
  if (roll < 0.06) return ''
  if (roll < 0.14) return pick(SCRIPTS) + (rand() < 0.5 ? '' : ` ${pick(WORDS)}`)
  if (roll < 0.22) return `${between(1, 999)} ${pick(WORDS)}`
  if (roll < 0.28) return `${pick(['!', '#', '$', '(', '.', '"'])}${pick(WORDS)}`
  const words = Array.from({ length: between(1, 3) }, () => pick(WORDS))
  let name = (rand() < 0.2 ? 'The ' : '') + words.join(' ')
  if (rand() < 0.3) name += ` ${pick(DECOR)}`
  if (rand() < 0.15) name = name.toUpperCase()
  if (rand() < 0.15) name = name.toLowerCase()
  return name
}

function randomList(size, tag) {
  return Array.from({ length: size }, (_, at) => {
    const artist = { id: `${tag}-${at}`, name: randomName() }
    if (rand() < 0.9) artist.albumCount = between(0, 6)
    return artist
  })
}

/** What a list draws under one order: the order, the groups and the index (whether it is drawn or not). */
function under(list, order) {
  const sorted = S.sortArtistsBy(list, order)
  const groups = S.groupArtists(sorted, order)
  return {
    ids: sorted.map((artist) => artist.id),
    groups: groups.map((group) => ({ key: group.key, label: group.label, ids: group.items.map((artist) => artist.id) })),
    index: S.indexEntries(groups, order).map((entry) => ({ label: entry.label, aria: entry.aria, group: entry.group })),
    showsIndex: S.showsIndex(order, sorted.length, ''),
    count: A.countText(sorted.length, 'artist', 'artists'),
  }
}

/** Find's, typed over one order: what it keeps, its groups, whether the index shows, the count, the no-match words. */
function finds(list, order, typed) {
  const sorted = S.sortArtistsBy(list, order)
  const found = S.finding(typed) ? S.filterArtists(sorted, typed) : sorted
  const groups = S.groupArtists(found, order)
  return {
    typed,
    finding: S.finding(typed),
    ids: found.map((artist) => artist.id),
    heads: groups.map((group) => group.label),
    sizes: groups.map((group) => group.items.length),
    showsIndex: S.showsIndex(order, sorted.length, typed),
    count: S.finding(typed) ? S.filteredCountText(found.length, sorted.length, 'artist', 'artists') : A.countText(sorted.length, 'artist', 'artists'),
    noMatch: S.noMatchText('artists', typed),
  }
}

const TYPED_FIXED = ['', '   ', 'the', 'beatles', 'BEATLES the', 'bjork', 'björk', 'ac dc', 'and', '&', 'sigur ros', 'o',
  '50', '方', 'ヒカル', '방탄', 'untitled', 'zzz zola', 'nothing like it', ' piaf  edith ', 'ö']

function listVectors() {
  const cases = [{ name: 'awkward', list: awkwardList(), typed: TYPED_FIXED }]
  cases.push({ name: 'empty', list: [], typed: ['', 'x'] })
  cases.push({ name: 'one', list: [{ id: 'solo', name: 'Portishead', albumCount: 2 }], typed: ['', 'port', 'x'] })
  cases.push({
    name: 'ties',
    list: [
      { id: 't1', name: 'Low', albumCount: 4 }, { id: 't2', name: 'low', albumCount: 4 }, { id: 't3', name: 'LOW', albumCount: 9 },
      { id: 't4', name: 'Lów' }, { id: 't5', name: 'The Low', albumCount: 4 }, { id: 't6', name: 'Low', albumCount: 0 },
      { id: 't7', name: '#Low', albumCount: 4 }, { id: 't8', albumCount: 4 }, { id: 't9', name: 'Low (Band)', albumCount: -1 },
    ],
    typed: ['', 'low', 'band'],
  })
  for (const size of [2, 49, 50, 51, 64, 150]) {
    const list = randomList(size, `r${size}`)
    const typed = ['', ...Array.from({ length: 4 }, () => {
      const name = list[Math.floor(rand() * list.length)].name
      const cut = Math.max(1, Math.floor(name.length / 2))
      return rand() < 0.5 ? name.slice(0, cut) : name.slice(cut)
    }), pick(WORDS).toLowerCase(), 'e']
    cases.push({ name: `random ${size}`, list, typed })
  }
  return cases.map(({ name, list, typed }) => ({
    name,
    list,
    name_order: under(list, 'name'),
    albums_order: under(list, 'albums'),
    finds: typed.flatMap((each) => [{ order: 'name', ...finds(list, 'name', each) }, { order: 'albums', ...finds(list, 'albums', each) }]),
  }))
}

/* ===== your artists ===== */

function yourVectors() {
  const artists = [
    { id: 'ar-1', name: 'Portishead', albumCount: 5, coverArt: 'ar-ar-1', musicBrainzId: '8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11' },
    { id: 'ar-2', name: 'Massive Attack', albumCount: 7 },
    { id: 'ar-3', name: 'Tricky' },
    { id: 'ar-4', name: 'Björk', albumCount: 10, coverArt: 'ar-ar-4' },
  ]
  const albums = (...pairs) => pairs.map(([id, artistId]) => (artistId === undefined ? { id, name: id } : { id, name: id, artistId }))
  return [
    { name: 'some of each', artists, albums: albums(['al-1', 'ar-1'], ['al-2', 'ar-1'], ['al-3', 'ar-4'], ['al-4', 'ar-1']) },
    { name: 'none of yours', artists, albums: [] },
    { name: 'no artists', artists: [], albums: albums(['al-1', 'ar-1']) },
    { name: 'albums naming nobody listed', artists, albums: albums(['al-1', 'ar-9'], ['al-2', ''], ['al-3', undefined], ['al-4', 'ar-3']) },
    { name: 'an album twice', artists, albums: albums(['al-1', 'ar-2'], ['al-1', 'ar-2'], ['al-5', 'ar-2']) },
    { name: 'an artist twice', artists: [...artists, { id: 'ar-1', name: 'Portishead (again)', albumCount: 1 }], albums: albums(['al-1', 'ar-1']) },
    { name: 'an artist with no id', artists: [...artists, { id: '', name: 'Nobody', albumCount: 2 }], albums: albums(['al-1', ''], ['al-2', 'ar-2'], ['al-3', '']) },
  ].map((each) => ({ ...each, yours: Y.yourArtists(each.artists, each.albums) }))
}

/* ===== an artist's rows ===== */

/** ICU's order and the code unit's: the phone has only the second (see the header), so a vector must not need the first. */
function sign(n) { return n < 0 ? -1 : n > 0 ? 1 : 0 }
function units(a, b) { return a < b ? -1 : a > b ? 1 : 0 }
//? the phone's order for a row's key: as ASCII collates - letters by their case folded, digits before them, the
//? lowercase first only when nothing else differs
function asciiCollate(a, b) {
  const lower = units(a.toLowerCase(), b.toLowerCase())
  if (lower) return lower
  for (let at = 0; at < Math.min(a.length, b.length); at++) {
    if (a[at] !== b[at]) return a[at] === a[at].toLowerCase() ? -1 : 1
  }
  return units(a, b)
}

function checkTies(name, rows) {
  for (const first of rows) {
    for (const second of rows) {
      if (first === second || first.year !== second.year) continue
      const a = owned.foldName(first.title), b = owned.foldName(second.title)
      if (sign(a.localeCompare(b)) !== units(a, b)) throw new Error(`${name}: "${a}" and "${b}" order differently under ICU and by code unit`)
      if (a === b && sign(first.key.localeCompare(second.key)) !== asciiCollate(first.key, second.key)) {
        throw new Error(`${name}: keys ${first.key} and ${second.key} order differently under ICU and as ASCII`)
      }
    }
  }
}

const TITLES = ['Dummy', 'dummy', 'Dümmy', 'The Dummy', 'Third', 'Portishead', 'Roseland NYC Live', 'Roseland NYC Live (Deluxe)',
  'Glory Times', 'Ålbum', 'Album', 'album 2', 'Album 10', '', 'Ä', 'Zebra', '3 Songs', '...Baby One More Time']
const YEARS = [1994, 1994, 1997, 1998, 2008, 2008, 0, undefined, 999, 10000, -3]
const ID_CHARS = 'abcABC0129xyzXYZ'

function randomAlbums(size) {
  return Array.from({ length: size }, () => {
    const id = Array.from({ length: between(1, 4) }, () => pick(ID_CHARS.split(''))).join('')
    const album = { id, name: pick(TITLES) }
    const year = pick(YEARS)
    if (year !== undefined) album.year = year
    if (rand() < 0.6) album.coverArt = `al-${id}`
    if (rand() < 0.5) album.starred = rand() < 0.15 ? '' : '2026-10-01T12:00:00Z'
    return album
  })
}

function rowVectors() {
  const cases = [
    { name: 'none', held: [] },
    {
      name: 'Portishead',
      held: [
        { id: 'al-1', name: 'Dummy', year: 1994, coverArt: 'al-1', musicBrainzId: '76df3287-6cda-33eb-8e9a-044b5e15ffdd', starred: '2026-10-01T12:00:00Z' },
        { id: 'al-2', name: 'Third', year: 2008, coverArt: 'al-2' },
        { id: 'al-3', name: 'Portishead', year: 1997 },
        { id: 'al-4', name: 'Roseland NYC Live', year: 1998, starred: '2026-10-02T12:00:00Z' },
        { id: 'al-5', name: 'Dummy', year: 1994, coverArt: 'al-5' },
      ],
    },
    {
      name: 'ties and the undated',
      held: [
        { id: 'B1', name: 'Dummy', year: 1994 }, { id: 'a1', name: 'dummy', year: 1994 }, { id: 'A1', name: 'Dümmy', year: 1994 },
        { id: 'b1', name: 'DUMMY', year: 1994 }, { id: 'a10', name: 'Dummy', year: 1994 }, { id: 'a2', name: 'Dummy', year: 1994 },
        { id: 'aB', name: 'The Dummy', year: 1994 }, { id: 'Ab', name: 'Dummy', year: 1994 },
        { id: 'u1', name: 'Zebra' }, { id: 'u2', name: 'Album', year: 0 }, { id: 'u3', name: 'Ålbum', year: -3 }, { id: 'u4' },
        { id: 'old', name: 'Old', year: 999 }, { id: 'far', name: 'Far', year: 10000 }, { id: 'new', name: 'New', year: 2026 },
      ],
    },
    {
      name: 'twice, and other scripts in years of their own',
      held: [
        { id: 'x1', name: 'Dummy', year: 1994 }, { id: 'x1', name: 'Dummy again', year: 2000 },
        { id: 'x2', name: '坂本龍一', year: 1978 }, { id: 'x3', name: 'Кино', year: 1988, starred: '' },
        { id: 'x4', name: 'Æther', year: 2001 }, { id: 'x5', name: 'Øyvind', year: 2002, coverArt: '' },
      ],
    },
  ]
  for (const size of [1, 2, 8, 30]) cases.push({ name: `random ${size}`, held: randomAlbums(size) })
  return cases.map(({ name, held }) => {
    const rows = A.artistRows(held, null, null)
    checkTies(name, rows)
    return {
      name,
      held,
      rows: rows.map((row) => ({
        key: row.key, title: row.title, year: row.year, albumId: row.albumId, coverArt: row.coverArt, yours: row.yours,
        line: A.rowLine(row, false), personalLine: A.rowLine(row, true),
      })),
      playOrder: A.playOrder(rows),
    }
  })
}

/** playOrder over rows as they come, not only as artistRows makes them: each album once, in order, an empty id none. */
function playOrderVectors() {
  return [[], ['a'], ['a', 'b', 'a', '', 'c', 'b'], ['', ''], ['x', 'x', 'x'], ['b', 'a', 'B', 'a']]
    .map((albumIds) => ({ albumIds, playOrder: A.playOrder(albumIds.map((albumId) => ({ albumId }))) }))
}

/* ===== the line under Play ===== */

function playsVectors() {
  const out = []
  for (const albums of [0, 1, 2, 5]) {
    for (const inHand of [0, 1, 2, 5]) {
      for (const settled of [false, true]) {
        for (const library of ['asking', 'done', 'failed']) {
          for (const personal of [false, true]) out.push({ albums, inHand, settled, library, personal, text: A.playsLine(albums, inHand, settled, library, personal) })
        }
      }
    }
  }
  return out
}

/* ===== inTurns, step by step ===== */

/** inTurns over `count` items `limit` at a time, driven by `script`: each step settles the n-th of those started and not
 *  yet settled (`ok` resolving, else rejecting), or stops it (`going` false from then). After the start and after each
 *  step, every item started so far, in the order started. */
async function turnTrace(name, count, limit, script, goingAtStart = true) {
  const items = Array.from({ length: count }, (_, at) => at)
  const started = []
  const waiting = []
  let going = goingAtStart
  const flush = () => new Promise((done) => setTimeout(done, 0))
  A.inTurns(items, limit, (item) => {
    started.push(item)
    return new Promise((resolve, reject) => waiting.push({ item, resolve, reject }))
  }, () => going)
  await flush()
  const steps = [{ op: 'begin', started: [...started] }]
  for (const step of script) {
    if (step === 'stop') {
      going = false
      steps.push({ op: 'stop', started: [...started] })
      continue
    }
    if (step === 'go') {
      going = true
      steps.push({ op: 'go', started: [...started] })
      continue
    }
    const [which, ok] = step
    const settling = waiting.splice(which, 1)[0] //? -1: the last started
    if (!settling) throw new Error(`${name}: nothing waiting at ${which}`)
    if (ok) settling.resolve(settling.item)
    else settling.reject(new Error('no'))
    await flush()
    steps.push({ op: ok ? 'answered' : 'failed', item: settling.item, started: [...started] })
  }
  return { name, count, limit, goingAtStart, steps }
}

async function turnVectors() {
  const inOrder = (n, ok = true) => Array.from({ length: n }, () => [0, ok])
  const traces = [
    await turnTrace('ten, four at a time, in order', 10, 4, inOrder(10)),
    await turnTrace('ten, four at a time, the last started settling first', 10, 4, Array.from({ length: 10 }, (_, at) => [-1, at % 2 === 0])),
    await turnTrace('none', 0, 4, []),
    await turnTrace('one', 1, 4, [[0, true]]),
    await turnTrace('three under four', 3, 4, [[2, false], [0, true], [0, true]]),
    await turnTrace('exactly four', 4, 4, inOrder(4)),
    await turnTrace('five', 5, 4, [[3, true], [0, false], [2, true], [0, true], [0, true]]),
    await turnTrace('a limit of 0 is one', 3, 0, inOrder(3)),
    await turnTrace('a limit below 0 is one', 3, -2, inOrder(3, false)),
    await turnTrace('a limit past the items', 3, 10, inOrder(3)),
    await turnTrace('every one failing', 6, 2, inOrder(6, false)),
    await turnTrace('stopped midway', 9, 3, [[0, true], 'stop', [0, true], [0, false], [0, true]]),
    await turnTrace('stopped, then going again', 9, 3, [[1, true], 'stop', [0, true], 'go', [0, true], [0, true], [0, true]]),
    await turnTrace('never going', 5, 4, [], false),
  ]
  for (let at = 0; at < 6; at++) {
    const count = between(0, 14)
    const limit = between(-1, 6)
    const script = []
    let open = Math.min(count, Math.max(1, limit))
    let going = true
    let started = open
    while (open > 0) {
      if (rand() < 0.08) {
        going = !going
        script.push(going ? 'go' : 'stop')
        continue
      }
      script.push([Math.floor(rand() * open), rand() < 0.75])
      open--
      if (going && started < count) {
        open++
        started++
      }
    }
    traces.push(await turnTrace(`random ${at}`, count, limit, script))
  }
  return traces
}

/* ===== the albums you don't have: artistRows over MusicBrainz's groups, and artistMbid ===== */

//? MusicBrainz ids made to the pattern mbidOf accepts: groups, releases and artists apart by their first block
const gid = (n) => `aaaaaaaa-0000-4000-8000-${String(n).padStart(12, '0')}`
const rid = (n) => `bbbbbbbb-0000-4000-8000-${String(n).padStart(12, '0')}`
const ART = { portishead: '8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11', tricky: 'cccccccc-0000-4000-8000-000000000002', beth: 'cccccccc-0000-4000-8000-000000000003' }
const group = (n, title, date, primary, secondary) => {
  const made = { id: gid(n) }
  if (title !== undefined) made.title = title
  if (date !== undefined) made['first-release-date'] = date
  if (primary !== undefined) made['primary-type'] = primary
  if (secondary !== undefined) made['secondary-types'] = secondary
  return made
}
const shelf = (path, artist, album, extra = {}) => ({ path, artist, album, ...extra })

const J_GROUPS = {
  dummy: group(1, 'Dummy', '1994-08-22', 'Album', []),
  third: group(2, 'Third', '2008-04-28', 'Album', []),
  self: group(3, 'Portishead', '1997-09-29', 'Album', []),
  roseland: group(4, 'Roseland NYC Live', '1998-11-02', 'Album', ['Live']),
  remixed: group(5, 'Dummy Remixed', '1995-06', 'Album', ['Remix']),
  plainA: group(6, 'Plain', '2001', 'Album', []),
  plainB: group(7, 'plain', '2003-02', 'Album', []),
  undated: group(8, 'Untitled', undefined, 'Album'),
  glory: group(9, 'Glory Times', '19xx', 'Album', []),
  bristol: group(10, 'Bristol', '2001', 'Album', ['Compilation']),
  noTitle: group(11, undefined, '2003'),
  ete: group(12, 'Été', '1997', 'Album', []),
  zebra: group(13, 'Zebra', '1997-01', 'EP'),
  noId: { id: '', title: 'No id', 'first-release-date': '2004' },
}

/** The albums Navidrome has of theirs: claimed by release (an uppercase id with spaces among them), by title, by
 *  neither (two groups share the title; a folder ties it to a group MusicBrainz doesn't list), an id twice. */
const J_HELD = [
  { id: 'a-dummy', name: 'Dummy', year: 1994, coverArt: 'a-dummy', musicBrainzId: rid(1), starred: '2026-10-01T12:00:00Z' },
  { id: 'a-dummy-us', name: 'Dummy', year: 1995, musicBrainzId: ` ${rid(2).toUpperCase()} ` },
  { id: 'a-third', name: 'Third - 2018 Remaster', year: 2018, musicBrainzId: rid(4) },
  { id: 'a-self', name: 'Portishead', year: 1997 },
  { id: 'a-plain', name: 'Plain', year: 2001 },
  { id: 'a-roseland', name: 'Roseland NYC Live', year: 1998, musicBrainzId: rid(7) },
  { id: 'a-ep', name: 'Glory Times EP', year: 2000, musicBrainzId: rid(8) },
  { id: 'a-glory', name: 'Glory Times' },
  { id: 'a-dummy', name: 'Dummy', year: 1994 },
  { id: 'a-ete', name: 'ete', year: 1997 },
  { id: 'a-zebra', name: 'Zebra', year: 1997, musicBrainzId: rid(13) },
]

/** The library's folders: two pressings of one album, another's releases one with Navidrome's and one without, one
 *  held only by the store's word, a bootleg's group MusicBrainz doesn't list, an EP's, an untagged folder, and a
 *  release whose folder carries no group id (an .m4a). */
const J_FOLDERS = [
  shelf('Portishead/Dummy', 'Portishead', 'Dummy', { release_mbid: rid(1), release_group_mbid: gid(1), yours: true, albumartist_mbids: [ART.portishead] }),
  shelf('Portishead/Dummy (US)', 'Portishead', 'Dummy', { release_mbid: rid(2), release_group_mbid: gid(1), edition: 'US', yours: false, albumartist_mbids: [ART.portishead] }),
  shelf('Portishead/Third', 'Portishead', 'Third', { release_mbid: rid(3), release_group_mbid: gid(2), year: '2008' }),
  shelf('Portishead/Third (2018 Remaster)', 'Portishead', 'Third', { release_mbid: rid(4), release_group_mbid: gid(2), edition: '2018 Remaster', yours: false }),
  shelf('Portishead/Portishead', 'Portishead', 'Portishead', { release_mbid: rid(5), release_group_mbid: gid(3) }),
  shelf('Portishead/Dummy Remixed', 'Portishead', 'Dummy Remixed', { release_mbid: rid(6), release_group_mbid: gid(5), yours: true }),
  shelf('Portishead/Roseland (bootleg)', 'Portishead', 'Roseland NYC Live', { release_mbid: rid(7), release_group_mbid: gid(20), albumartist_mbids: [ART.portishead, ART.tricky] }),
  shelf('Portishead/Glory Times EP', 'Portishead', 'Glory Times EP', { release_mbid: rid(8), release_group_mbid: gid(21), albumartist_mbids: [ART.portishead] }),
  shelf('Portishead/Plain', 'Portishead', 'Plain'),
  shelf('Portishead/Zebra', 'Portishead', 'Zebra', { release_mbid: rid(13) }),
]

/** (A2's fix round) Every album of yours a claimed row claims, in its order, by the web's own walk: artistRows says
 *  only the first (the row's albumId); with that one taken out of the albums it says the next, until it says none. One
 *  the full walk draws as a row of its own is passed over and taken out too: another Navidrome album of a release the
 *  row claims, which the release's first album hid from it (artistRows' byRelease keeps a release's first) - never one
 *  it claims by name, a release it claims being tied to its group. No album is any two rows' - else this throws. */
function claimedAlbums(rows, held, groups, index, more) {
  const drawn = new Set(rows.map((row) => row.albumId).filter((id) => id))
  const found = new Map()
  for (const row of rows.filter((each) => each.group && each.albumId)) {
    const ids = [row.albumId]
    let rest = held.filter((album) => album.id !== row.albumId)
    for (;;) {
      const next = A.artistRows(rest, groups, index, more).find((each) => each.key === row.key)?.albumId
      if (!next) break
      rest = rest.filter((album) => album.id !== next)
      if (drawn.has(next)) continue
      if ([...found.values()].some((other) => other.includes(next))) {
        throw new Error(`${row.key}: ${next} is another row's`)
      }
      ids.push(next)
    }
    found.set(row.key, ids)
  }
  return found
}

/** One case: the web's rows for the albums, the groups and the folders - the groups an album of yours claims, and
 *  the rest as the page draws them (artistRows' rows with a group and no album of Navidrome's), in its order. */
function joinedCase(name, held, groups, folders, more = null) {
  const index = folders ? owned.buildOwnedIndex(folders) : null
  const rows = A.artistRows(held, groups, index, more)
  const albums = claimedAlbums(rows, held, groups, index, more)
  return {
    name,
    held,
    groups,
    folders,
    //? (A2) their singles and EPs - null with the switch off, or its answer not in
    more,
    claimed: rows.filter((row) => row.group && row.albumId).map((row) => row.key),
    //? (A2) each claimed row with the albums of yours it claims - (its fix round) every one, the one it opens first -
    //? and what it is: the phone's row of each says the kind (rowLine's), and the Mac's Type the group's kind whole
    claimedRows: rows.filter((row) => row.group && row.albumId).map((row) => ({
      key: row.key, albumIds: albums.get(row.key), kind: row.kind, type: R.groupKind(row.group),
    })),
    theirs: rows.filter((row) => row.group && !row.albumId).map((row) => ({
      key: row.key, title: row.title, year: row.year, held: row.held, yours: row.yours ?? null, editions: row.editions,
      releases: row.releases, kind: row.kind, type: R.groupKind(row.group), line: A.rowLine(row, false),
      personalLine: A.rowLine(row, true),
    })),
  }
}

const J_TITLES = ['Dummy', 'dummy', 'Third', 'Plain', 'Glory Times', 'Zebra', 'Album', 'Live', 'Été', 'ete', '']
const J_DATES = ['1994', '1994-08-22', '2001-02', '1997', '19xx', '', undefined, '2008-04-28', '1999']
const J_KINDS = [['Album', []], ['Album', ['Live']], ['EP', []], ['Album', ['Compilation']], [undefined, undefined], ['Single', []]]

/** A seeded case: groups from a pool (a title shared, a group twice), releases each of one group, folders of some
 *  (with and without their group's id, yours or not, untagged by name), and albums of some releases, of none, or
 *  titled as a group. */
function randomJoined(at) {
  const groups = Array.from({ length: between(0, 9) }, (_, n) => {
    const [primary, secondary] = pick(J_KINDS)
    return group(100 * at + n, pick(J_TITLES), pick(J_DATES), primary, secondary)
  })
  if (groups.length && rand() < 0.25) groups.push(pick(groups))
  const releases = groups.flatMap((each, n) => Array.from({ length: between(0, 2) }, (_, k) => ({ id: rid(1000 * at + 10 * n + k), group: each.id })))
  const folders = rand() < 0.15 ? null : releases.filter(() => rand() < 0.6).map((release, n) => {
    const extra = { release_mbid: rand() < 0.1 ? release.id.toUpperCase() : release.id }
    if (rand() < 0.8) extra.release_group_mbid = release.group
    if (rand() < 0.5) extra.yours = rand() < 0.6
    if (rand() < 0.3) extra.edition = pick(['Deluxe', 'Standard', '2011 Remaster'])
    return shelf(`Artist/${n}`, 'Artist', pick(J_TITLES), extra)
  })
  if (folders && rand() < 0.4) folders.push(shelf('Artist/untagged', 'Artist', pick(J_TITLES)))
  const held = Array.from({ length: between(0, 7) }, (_, n) => {
    const album = { id: `r${at}-${n}`, name: pick(J_TITLES) }
    const year = pick([1994, 1997, 2001, 0, undefined, 2008])
    if (year !== undefined) album.year = year
    const roll = rand()
    if (roll < 0.5 && releases.length) album.musicBrainzId = pick(releases).id
    else if (roll < 0.6) album.musicBrainzId = rid(99999)
    return album
  })
  return joinedCase(`random ${at}`, held, groups, folders)
}

function joinedVectors() {
  const G = J_GROUPS
  const groupLists = [
    ['none', []],
    ['all', Object.values(G)],
    ['studio only', [G.dummy, G.third, G.self, G.plainA, G.plainB, G.undated, G.glory, G.ete, G.noTitle]],
    ['a group twice', [G.dummy, G.third, G.dummy, G.self, G.zebra]],
    ['the other way round', Object.values(G).reverse()],
  ]
  const heldLists = [['nothing held', []], ['every album', J_HELD], ['two', [J_HELD[0], J_HELD[3]]]]
  const folderLists = [
    ['no library answer', null],
    ['an empty library', []],
    ['the library', J_FOLDERS],
    ['no group ids', J_FOLDERS.map(({ release_group_mbid, ...rest }) => rest)],
  ]
  const out = []
  for (const [heldName, held] of heldLists) {
    for (const [groupsName, groups] of groupLists) {
      for (const [foldersName, folders] of folderLists) out.push(joinedCase(`${heldName}, ${groupsName}, ${foldersName}`, held, groups, folders))
    }
  }
  for (let at = 0; at < 30; at++) out.push(randomJoined(at))
  // one release under two groups (a folder's stale group id): the first group listed claims the album, and the other
  // is listed as theirs, held by the folder alone
  const regrouped = [
    shelf('Portishead/Dummy', 'Portishead', 'Dummy', { release_mbid: rid(1), release_group_mbid: gid(1), yours: true }),
    shelf('Portishead/Dummy (old tags)', 'Portishead', 'Dummy', { release_mbid: rid(1), release_group_mbid: gid(5) }),
  ]
  out.push(joinedCase('a release under two groups', [J_HELD[0]], [G.dummy, G.remixed], regrouped))
  out.push(joinedCase('a release under two groups, the other way round', [J_HELD[0]], [G.remixed, G.dummy], regrouped))
  //? (A2) their singles and EPs - after the cases above, so their seeded draws are as they were
  out.push(...singlesVectors())
  return out
}

/* ===== (A2, 9 Dec) their singles and EPs mixed in: artistRows(held, groups, index, more) ===== */

/** Their singles and EPs (a second browse's answer, `more`): a plain single, one titled as an album is (Dummy), a
 *  live EP and a live single, a remix single, one of yours by its folder (Sour Times), an untagged one's title twice
 *  (Numb, an EP and a single), and Thriller's single. */
const J_MORE = {
  realize: group(40, 'Realize', '2020-01-01', 'Single', []),
  dummy: group(41, 'Dummy', '1994-08', 'Single', []),
  liveEp: group(42, 'Roseland EP', '1998', 'EP', ['Live']),
  liveSingle: group(43, 'Sour Times (Live)', '1998-02', 'Single', ['Live']),
  remix: group(44, 'Glory Box (Remix)', '1995', 'Single', ['Remix']),
  sour: group(45, 'Sour Times', '1994', 'Single', []),
  numbEp: group(46, 'Numb', '1994-06', 'EP', []),
  numbSingle: group(47, 'Numb', '1994-06', 'Single', []),
  thriller: group(48, 'Thriller', '1983', 'Single', []),
  plainEp: group(49, 'Elysium', '1997', 'EP', []),
}
const THRILLER_ALBUM = group(50, 'Thriller', '1982-11-30', 'Album', [])
//? (A2) two album groups of one title (Numb, and its live album of the same name): neither claims by name - nor, the
//? albums holding the title, does the single
const NUMB_ALBUMS = [group(51, 'Numb', '1994-05', 'Album', []), group(52, 'Numb', '1995', 'Album', ['Live'])]

/** Albums of yours the singles meet: one tied to its group by its folder (Sour Times), untagged ones the name rule
 *  decides (Numb, Thriller, Elysium, a rip of Dummy). */
const J_SINGLES_HELD = [
  { id: 'a-sour', name: 'Sour Times', year: 1994, musicBrainzId: rid(45) },
  { id: 'a-numb', name: 'Numb', year: 1994 },
  { id: 'a-thriller', name: 'Thriller', year: 1983 },
  { id: 'a-elysium', name: 'Elysium', year: 1997 },
  { id: 'a-dummy-rip', name: 'Dummy', year: 1994 },
]
const J_SINGLES_FOLDERS = [
  ...J_FOLDERS,
  shelf('Portishead/Sour Times', 'Portishead', 'Sour Times', { release_mbid: rid(45), release_group_mbid: gid(45), yours: true }),
]

const J_MORE_KINDS = [['Single', []], ['EP', []], ['Single', ['Live']], ['EP', ['Live']], ['Single', ['Remix']], ['Single', []]]

/** A seeded case with both answers: album groups as randomJoined draws them (or none in - null), singles and EPs from
 *  the same titles, releases of each, folders of some (with and without their group's id), and albums of some
 *  releases, of none, or titled as a group of either list. */
function randomSingles(at) {
  const groups = rand() < 0.25 ? null : Array.from({ length: between(0, 6) }, (_, n) => {
    const [primary, secondary] = pick(J_KINDS)
    return group(5000 + 100 * at + n, pick(J_TITLES), pick(J_DATES), primary, secondary)
  })
  const more = Array.from({ length: between(0, 6) }, (_, n) => {
    const [primary, secondary] = pick(J_MORE_KINDS)
    return group(5050 + 100 * at + n, pick(J_TITLES), pick(J_DATES), primary, secondary)
  })
  if (more.length && rand() < 0.2) more.push(pick(more))
  if (groups && groups.length && rand() < 0.15) more.push(pick(groups))
  const all = [...(groups ?? []), ...more]
  const releases = all.flatMap((each, n) => Array.from({ length: between(0, 2) }, (_, k) => ({ id: rid(50000 + 1000 * at + 10 * n + k), group: each.id })))
  const folders = rand() < 0.15 ? null : releases.filter(() => rand() < 0.6).map((release, n) => {
    const extra = { release_mbid: release.id }
    if (rand() < 0.8) extra.release_group_mbid = release.group
    if (rand() < 0.5) extra.yours = rand() < 0.6
    return shelf(`Artist/s${n}`, 'Artist', pick(J_TITLES), extra)
  })
  const held = Array.from({ length: between(0, 7) }, (_, n) => {
    const album = { id: `s${at}-${n}`, name: pick(J_TITLES) }
    const year = pick([1994, 1997, 2001, 0, undefined, 2008])
    if (year !== undefined) album.year = year
    const roll = rand()
    if (roll < 0.45 && releases.length) album.musicBrainzId = pick(releases).id
    else if (roll < 0.55) album.musicBrainzId = rid(99998)
    return album
  })
  return joinedCase(`singles, random ${at}`, held, groups, folders, more)
}

function singlesVectors() {
  const G = J_GROUPS
  const M = J_MORE
  const heldLists = [['nothing held', []], ['the singles held', J_SINGLES_HELD], ['every album and the singles', [...J_HELD, ...J_SINGLES_HELD]]]
  const groupLists = [['the albums not in', null], ['no albums', []], ['all albums', [...Object.values(G), THRILLER_ALBUM]]]
  const moreLists = [
    ['the singles', Object.values(M)],
    ['a title twice', [M.numbEp, M.numbSingle, M.dummy, M.sour]],
    ['a group in both answers', [G.dummy, M.realize, M.sour]],
  ]
  const out = []
  for (const [heldName, held] of heldLists) {
    for (const [groupsName, groups] of groupLists) {
      for (const [moreName, more] of moreLists) {
        out.push(joinedCase(`singles: ${heldName}, ${groupsName}, ${moreName}, the library`, held, groups, J_SINGLES_FOLDERS, more))
        //? the library not answered yet: only the untagged ones, and the held rows' word
        if (held === J_SINGLES_HELD) out.push(joinedCase(`singles: ${heldName}, ${groupsName}, ${moreName}, no library answer`, held, groups, null, more))
      }
    }
  }
  //? 2.1.79's review, its two cases: an untagged rip of Dummy stays the album's row when a single called Dummy joins
  //? the list; and with the albums' answer out, a single's name claims nothing (it took an untagged Thriller, which
  //? jumped rows when the albums landed) - and once they are in, with no album of that title, it does
  const rip = [J_SINGLES_HELD[4]]
  out.push(joinedCase('review: an untagged Dummy stays the album\'s', rip, [G.dummy], [], [M.dummy]))
  out.push(joinedCase('review: a single\'s name claims nothing while the albums are out', [J_SINGLES_HELD[2]], null, [], [M.thriller]))
  out.push(joinedCase('review: ...and once they are in, with no album of its title, it does', [J_SINGLES_HELD[2]], [G.dummy], [], [M.thriller]))
  out.push(joinedCase('review: ...but not where an album has the title', [J_SINGLES_HELD[2]], [THRILLER_ALBUM], [], [M.thriller]))
  //? (A2) nor where two albums share it, so that neither claims it by name
  out.push(joinedCase('a title two albums share: no claim by name, the single\'s none either', [J_SINGLES_HELD[1]], NUMB_ALBUMS, [], [M.numbSingle]))
  //? the switch off: a held single stays a row of its own, as it always was
  out.push(joinedCase('a held single, the switch off', [J_SINGLES_HELD[0]], [G.dummy], J_SINGLES_FOLDERS, null))
  out.push(joinedCase('a held single, the switch on', [J_SINGLES_HELD[0]], [G.dummy], J_SINGLES_FOLDERS, [M.sour, M.realize]))
  for (let at = 0; at < 12; at++) out.push(randomSingles(at))
  return out
}

/** artistMbid: Navidrome's own id for them (trimmed, any case), else the folders of their albums' releases agreeing
 *  on one artist - or, with none of their albums carrying a release, the folders filed under their name. */
function mbidVectors() {
  const artist = (extra, albums) => ({ id: 'ar-1', name: 'Portishead', ...extra, album: albums })
  const withRelease = [{ id: 'a1', name: 'Dummy', musicBrainzId: rid(1) }, { id: 'a2', name: 'Third', musicBrainzId: ` ${rid(4)}` }]
  const plain = [{ id: 'a1', name: 'Dummy' }, { id: 'a2', name: 'Third' }]
  const sole = (path, release, ids, name = 'Portishead') => shelf(path, name, path, release ? { release_mbid: release, albumartist_mbids: ids } : { albumartist_mbids: ids })
  const cases = [
    ['no artist', null, J_FOLDERS],
    ['their own id', artist({ musicBrainzId: ART.portishead }, plain), null],
    ['their own id, any case and spaced', artist({ musicBrainzId: `  ${ART.portishead.toUpperCase()} ` }, plain), null],
    ['not an id of their own: the folders say', artist({ musicBrainzId: 'not-an-id' }, withRelease), [sole('f1', rid(1), [ART.portishead]), sole('f2', rid(4), [` ${ART.portishead.toUpperCase()}`])]],
    ['the folders disagree', artist({}, withRelease), [sole('f1', rid(1), [ART.portishead]), sole('f2', rid(4), [ART.tricky])]],
    ['a collaboration says nothing', artist({}, withRelease), [sole('f1', rid(1), [ART.portishead, ART.tricky]), sole('f2', rid(4), [ART.portishead])]],
    ['only a collaboration', artist({}, withRelease), [sole('f1', rid(1), [ART.portishead, ART.beth])]],
    ['a folder of another release', artist({}, withRelease), [sole('f1', rid(9), [ART.tricky])]],
    ['a folder release in capitals', artist({}, withRelease), [sole('f1', rid(1).toUpperCase(), [ART.portishead])]],
    ['a folder release with spaces', artist({}, withRelease), [sole('f1', ` ${rid(1)}`, [ART.portishead])]],
    ['by their name, with no release', artist({}, plain), [sole('f1', null, [ART.portishead], 'The Portishead'), sole('f2', null, [ART.portishead], 'PORTISHEAD')]],
    ['by their name, two say others', artist({}, plain), [sole('f1', null, [ART.portishead]), sole('f2', null, [ART.beth])]],
    ['not by name once a release is known', artist({}, withRelease), [sole('f1', null, [ART.portishead]), sole('f2', rid(7), [ART.tricky])]],
    ['nameless', artist({ name: '' }, plain), [sole('f1', null, [ART.portishead], '')]],
    ['no library answer', artist({}, withRelease), null],
    ['no albums', artist({}, []), [sole('f1', null, [ART.portishead])]],
    ['the library', artist({}, J_HELD), J_FOLDERS],
  ]
  return cases.map(([name, given, folders]) => ({
    name,
    artist: given,
    folders,
    mbid: A.artistMbid(given, given?.album ?? [], folders ? owned.buildOwnedIndex(folders) : null),
  }))
}

/* ===== (A4a) the artist page's own search ===== */

const FIND_TITLES = ['Dummy', 'Glory Box', 'Roseland NYC Live (Deluxe)', 'Sour Times', "It's a Fire", 'It’s a Fire',
  'Mysterons', 'Hoppípolla', 'Ágætis byrjun', 'Simon & Garfunkel', 'Rock & Roll', 'AC/DC: Back in Black', 'Back',
  'back in black', 'BACK IN BLACK', 'Ｆｕｌｌ Moon', cp(0xfb01) + 'nale', 'Ⅳ', 'カネコアヤノ', 'Кино', '坂本龍一 Live', '',
  '  ', 'Third', 'The Third', '1979', '99 Problems', "Don't Stop", 'Do´nt `Stop`', 'Ἀφροδίτη', 'É.P.', 'Live!',
  'Snow (Hey Oh) - Single', 'Realize EP', null]
const FIND_TYPED = ['', '  ', 'd', 'du', 'dummy', 'DUMMY', 'glory', 'glory b', 'box glory', 'glory  box', 'sour t', 't s',
  'its', 'it s', "it's", 'it’s a', 'hopp', 'hoppi', 'agaet', 'ágæ', 'simon and', 'simon &', '&', 'and', 'rock & r',
  'ac dc', 'ac/dc back', 'back', 'black in', 'full', 'fin', 'iv', 'カネコ', 'кин', '坂本', 'third', 'the', '1', '19',
  '99 p', 'dont', 'don', 'do nt', 'afro', 'αφρο', 'e p', 'ep', 'live', 'single', 'hey oh', 'snow hey', '(hey']
const MBID_A = 'b1a9c0e9-d987-4042-ae91-78d6a3267d69'

function randomTitle() {
  const words = Array.from({ length: between(1, 4) }, () => pick(WORDS.concat(SCRIPTS, ['&', "'", 'Live', '(Remix)', 'Ö'])))
  return words.join(pick([' ', '  ', '-', ' / ', "'"]))
}

function randomTyped(title) {
  const words = A.titleWords(title)
  if (!words.length || rand() < 0.2) return pick(FIND_TYPED)
  const from = between(0, words.length - 1)
  const typed = words.slice(from, from + between(1, 2))
  const last = typed[typed.length - 1]
  typed[typed.length - 1] = last.slice(0, between(1, last.length))
  return (rand() < 0.3 ? typed.reverse() : typed).join(pick([' ', '  ', ' & '])).toUpperCase()
}

function findVectors() {
  seed = 8080
  const titles = [...FIND_TITLES, ...Array.from({ length: 24 }, randomTitle)]
  const typed = [...FIND_TYPED, ...titles.slice(FIND_TITLES.length).map(randomTyped)]
  //? the rows the page holds: an album of yours (an albumId), one of theirs (a group's key), each titled
  const rows = titles.map((title, at) => (at % 3 === 0
    ? { key: `album:al-${at}`, albumId: `al-${at}`, title: title ?? '' }
    : { key: `group:gr-${at}`, albumId: at % 5 === 1 ? `al-${at}` : null, title: title ?? '' }))
  const holds = []
  for (const title of titles) {
    for (const text of [...FIND_TYPED.slice(2, 8), ...typed.filter((_, at) => at % 13 === 6)]) {
      holds.push({ title, typed: A.titleWords(text), holds: A.titleHolds(title, A.titleWords(text)) })
    }
    //? and words typed from the title itself, so most of these hold
    const own = A.titleWords(randomTyped(title))
    holds.push({ title, typed: own, holds: A.titleHolds(title, own) })
  }
  const called = typed.map((text) => ({ text, keys: A.rowsCalled(rows, text).map((row) => row.key) }))
  const places = rows.map((row) => ({ key: row.key, albumId: row.albumId, place: A.rowPlace(row) }))
  const drawnLists = [[], ['album:al-0'], ['group:gr-1', 'album:al-0'], ['nowhere', 'album:al-3', 'group:gr-2'],
    ['album:al-0', 'group:gr-2', 'album:al-0'], rows.map(A.rowPlace).reverse()]
  for (let at = 0; at < 10; at++) {
    drawnLists.push(Array.from({ length: between(0, 8) }, () => A.rowPlace(pick(rows))))
  }
  const inPlace = []
  for (const drawn of drawnLists) {
    for (const text of ['', 'back', 'd', 'live', ...typed.filter((_, at) => at % 16 === 4)]) {
      const found = A.rowsCalled(rows, text)
      inPlace.push({ text, drawn, keys: A.rowsInPlace(found, drawn).map((row) => row.key) })
    }
    inPlace.push({ text: null, drawn, keys: A.rowsInPlace(rows, drawn).map((row) => row.key) })
  }
  const songs = [
    { id: 's1', artistId: 'ar-1', artist: 'Portishead' },
    { id: 's2', artistId: 'ar-2', artist: 'Portishead' },
    { id: 's3', artist: 'Portishead' },
    { id: 's4', artist: 'portishead' },
    { id: 's5', artist: 'The Portishead' },
    { id: 's6', artist: 'Portishead (Live)' },
    { id: 's7', artist: 'Beth Gibbons' },
    { id: 's8', artistId: '', artist: 'Portishead' },
    { id: 's9' },
    { id: 's10', artistId: 'ar-1' },
    { id: 's11', artist: 'Sigur Rós' },
    { id: 's12', artist: 'sigur ros' },
    { id: 's13', artistId: 'AR-1', artist: 'Portishead' },
  ]
  const artists = [{ id: 'ar-1', name: 'Portishead' }, { id: null, name: 'Portishead' }, { id: 'ar-1', name: null },
    { id: 'ar-3', name: '' }, { id: 'ar-9', name: 'Sigur Rós' }, { id: null, name: null }, { id: 'ar-2', name: 'PORTISHEAD' }]
  const by = artists.map((artist) => ({ artist, ids: A.songsBy(songs, artist).map((song) => song.id) }))
  const mbids = [MBID_A, MBID_A.toUpperCase(), `  ${MBID_A} `, 'not-an-id', '', null, MBID_A.slice(1)]
  const texts = ['', '  ', 'glory', 'glory ', 'glory b', 'glory box', 'sour tim', 'Sour Tim', 'hoppíp', 'HOPPÍ', 'bjö',
    'ágæ', 'カネコ', 'кин', 'Ἀφρ', "it's", 'it’s', 'roseland (live', 'rock-n', 'say "hi', 'back\\slash', 'a AND b',
    'NOT or', 'x*', '99', 'a\tb', 'ﬁn', 'Ｆｕｌ', 'é', '.', ...typed.slice(FIND_TYPED.length, FIND_TYPED.length + 12)]
  const queries = []
  for (const mbid of mbids) {
    for (const text of texts) {
      if (mbid !== MBID_A && texts.indexOf(text) > 4) continue
      for (const entered of [false, true]) queries.push({ mbid, text, entered, query: Q.artistSongQuery(mbid, text, entered) })
    }
  }
  const named = ['Portishead', 'Sigur Rós', '', null, "Guns N' Roses"]
  return {
    titleWords: titles.concat(typed.slice(0, 30)).map((text) => ({ text, words: A.titleWords(text) })),
    holds,
    called,
    places,
    inPlace,
    songs,
    by,
    queries,
    words: {
      placeholder: A.FIND_PLACEHOLDER,
      labels: named.map((name) => ({ name, label: A.findLabel(name) })),
      onlyHeld: [false, true].map((personal) => ({ personal, text: A.findOnlyHeld(personal) })),
      noAlbums: [[false, false], [false, true], [true, false], [true, true]].map(([known, personal]) => ({
        known, personal, text: A.noAlbumsFor('back “in”', known, personal) })),
      noSongs: [[false, false], [false, true], [true, false], [true, true]].map(([known, personal]) => ({
        known, personal, text: A.noSongsFor('back “in”', known, personal) })),
      onNoAlbum: A.songsOnNoAlbum('glory'),
      typeMore: A.FIND_TYPE_MORE,
      albumsAway: A.FIND_ALBUMS_AWAY,
      singlesAway: A.FIND_SINGLES_AWAY,
      songsAway: A.FIND_SONGS_AWAY,
      moreSongs: A.FIND_MORE_SONGS,
      cuts: [[false, false], [false, true], [true, false], [true, true]].map(([albums, singles]) => ({
        albums, singles, text: A.findCut(albums, singles) })),
    },
  }
}

/* ===== the words ===== */

function wordVectors() {
  return {
    orders: A.ARTIST_ORDERS.map((order) => ({ id: order.id, label: order.label })),
    saved: [null, '', 'name', 'albums', 'Albums', 'albums ', 'newest', 'most', 'Name'].map((saved) => ({ saved, order: S.artistOrderFrom(saved) })),
    storageKey: (() => {
      const text = fs.readFileSync(path.join(UI, 'src/state/persisted.ts'), 'utf8')
      const found = text.match(/playerArtistOrder: '([^']+)'/)
      if (!found) throw new Error('persisted.ts has no playerArtistOrder any more')
      return found[1]
    })(),
    titles: {
      artists: F.libraryTitle('artists', false),
      yourArtists: F.libraryTitle('artists', true),
      allArtists: F.libraryTitle('storeArtists', true),
      allMusic: F.ALL_MUSIC,
    },
    find: sourceText('src/app/LibrarySection.tsx', 'function ArtistSection', 'placeholder'),
    sortLabel: sourceText('src/app/LibrarySection.tsx', 'function ArtistSection', 'label'),
    noArtists: Y.NO_ARTISTS,
    noArtistsOfYours: Y.NO_ARTISTS_OF_YOURS,
    emptyLibraryHow: Y.EMPTY_LIBRARY_HOW,
    noMatch: ['dumy', '  the  ', '“quoted”'].map((typed) => ({ typed, text: S.noMatchText('artists', typed) })),
    counts: [null, 0, 1, 2, 3012].map((count) => ({ count, text: A.countText(count, 'artist', 'artists') })),
    albumCountLine: [null, 0, 1, 2, 12, -1].flatMap((count) => [
      { count, place: null, text: A.albumCountLine(count) },
      { count, place: W.IN_THE_STORE, text: A.albumCountLine(count, W.IN_THE_STORE) },
      { count, place: '', text: A.albumCountLine(count, '') },
    ]),
    inYourLibrary: W.IN_YOUR_LIBRARY,
    inTheCollection: W.IN_THE_STORE,
    artistGone: sourceConst('src/app/ArtistPage.tsx', 'ARTIST_GONE'),
    prefetchAtOnce: sourceConst('src/app/ArtistPage.tsx', 'PREFETCH_AT_ONCE'),
    artistsKept: sourceConst('src/app/ArtistPage.tsx', 'ARTISTS_KEPT'),
    indexMin: S.INDEX_MIN,
  }
}

/* ===== writing ===== */

async function vectors() {
  return {
    made_from: 'ui/src/lib/shelves.ts, lib/artistPage.ts, lib/yourLibrary.ts, lib/appFrame.ts, lib/whose.ts and lib/searchQuery.ts (compiled); LibrarySection.tsx, ArtistPage.tsx and persisted.ts (read)',
    words: wordVectors(),
    lists: listVectors(),
    yours: yourVectors(),
    rows: rowVectors(),
    playOrders: playOrderVectors(),
    playsLine: playsVectors(),
    turns: await turnVectors(),
    //? last, so the seeded draws before them are as they were
    joined: joinedVectors(),
    mbids: mbidVectors(),
    //? (A4a) last again, on a seed of its own
    find: findVectors(),
  }
}

/** JSON with every character outside ASCII as an escape, so the file holds none raw. */
const say = (value) => JSON.stringify(value, null, 1).replace(/[\u0080-￿]/g, (c) => `\\u${c.charCodeAt(0).toString(16).padStart(4, '0')}`) + '\n'

vectors().then((value) => {
  const made = say(value)
  if (CHECK) {
    const committed = fs.existsSync(FIXTURE) ? fs.readFileSync(FIXTURE, 'utf8') : null
    if (committed !== made) {
      console.error(`  FAIL  ${path.relative(REPO, FIXTURE)} isn't what the web's TypeScript answers today - run node ios/scripts/export-artist-vectors.cjs, then port the change to DeadwaxCore's Artists.swift and see ArtistVectorTests pass`)
      process.exit(1)
    }
    console.log(`${path.relative(REPO, FIXTURE)} is what the web's TypeScript answers today`)
  } else {
    fs.mkdirSync(path.dirname(FIXTURE), { recursive: true })
    fs.writeFileSync(FIXTURE, made)
    console.log(`wrote ${path.relative(REPO, FIXTURE)}`)
  }
}, (error) => {
  console.error(error)
  process.exit(1)
})

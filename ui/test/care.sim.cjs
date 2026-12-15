/**
 * Looking after the library in the app (2.0.0-player.42): the pure rules - lib/bulkTargets.ts (which
 * albums each bulk run takes, how a run goes, what a finished one says - shared with the main page's
 * Library tab until it retired in 2.0.0-player.66), lib/libraryCare.ts (the Library care page's words and its narrowing) and
 * lib/typedMatch.ts (typing to narrow a list of folders) - and the parts themselves, compiled with the
 * repo's TypeScript and rendered by the small stand-in for Preact the other page sims use: the runs'
 * store (app/useLibraryCare.ts, the REAL module against a faked deadwax), the page
 * (app/LibraryCare.tsx), Re-time saved lyrics (components/RetimeLyrics.tsx) and the Edit panel's
 * "Choose the folder" list (app/FolderPicker.tsx).
 *
 * What it pins:
 *
 *  - THE TARGETS: covers - a release and no cover; CD art - a release and none of deadwax's own disc*
 *    images (a download's cd.jpg doesn't count); lyrics - no lyrics at all. Held to the main page's own
 *    inline rules as they were before the move (kept here word for word, literals since the page
 *    retired), over a library of every combination: the same albums, in the same order.
 *  - A RUN: one album at a time - the next asked only once the last has answered; Stop asked before
 *    each, landing after the album being fetched; what each came to counted apart (a 404 none to find,
 *    anything else failed; lyrics in tracks, a lookup that failed outright its album's tracks); and the
 *    main page's words for it, held to its status bar's template.
 *  - THE PAGE'S WORDS: the scan as the main page's status bar says it (albums grouped, tracks, size;
 *    "Saved scan from…", "Scanned … in …s", rescanning), the narrowing (every word, accents and case
 *    aside, in the artist, album, edition or folder), what each run will act on before it starts.
 *  - THE STORE: a run kept in the module (it outlives the page), one of a kind at a time, the library
 *    told once at its end and only when something was written - its kind then `behind` the disk -
 *    Stop's state, the narrowing kept.
 *  - THE PAGE: for anyone deadwax says isn't its admin a note, nothing asked (2.0.0-player.47: told
 *    `admin`, never the frame - a phone draws the page as a desktop does, where it drew a note pointing at
 *    the main page until then); the library read only once it shows and read again as it shows again; its states; Rescan the scan that ignores the cache, refused while one
 *    is out, the library told once it has answered; the runs offered only from a REAL scan, each saying
 *    what it acts on (in album folders), started over the targets in view, its Stop and its result kept
 *    until the next; a run that wrote holding its button back until a read of the library begun after
 *    it ended has landed (never drawn again over the albums it just did), a page drawn fresh holding
 *    nothing; told to draw again as a run moves and the narrowing changes (the store's listeners - the
 *    stand-in's draws are by hand, so the page's redraw counter is what says it), a page gone told
 *    nothing more; focus handed to a run's words when its button goes - also when the button is blurred
 *    AS it is removed, as Chromium does.
 *  - RE-TIME: refused while the lead is a draft; reading a REAL scan (never the saved one) of the albums
 *    with lyrics, one at a time through the re-time route; Stop; its words; a read that failed said;
 *    its run kept in its module, so a page gone and drawn again still shows it, Stop and all - and told
 *    to draw again as it moves; how a run ended said once (where it ended, or on coming back to it) and
 *    let go as the last thing drawing it goes, and as a new lead is typed - the prompt again after.
 *  - CHOOSE THE FOLDER: the scan's folders, narrowed by typing, what it says over them, each folder's
 *    path and tags, a click handing the folder on.
 *  - THE FAKE FLAC CHECK (3.0.10, lib/audioCheck.ts): the targets (album folders with a FLAC not checked
 *    yet); what an album's answer comes to (flagged; borderline or an odd song only when not flagged;
 *    couldn't be read; couldn't be checked) and its one line of evidence - the server's words where it
 *    has them, a cut-off rounded as the server rounds it; the tally in albums and the sentence a run
 *    ends on (singular and plural, "nothing found", stopped, couldn't be checked, a server that can check
 *    nothing); the words before it starts, which never promise the count reaches zero. THE RUN: the list
 *    it was handed walked ONCE, Stop after the album being checked, a 503 ending it at once. ITS STORE:
 *    one a call through the check's own route, a failed call said through lib/errorWords.ts, the library
 *    told once and only when a song was measured, its own `behind`, forgotten with the rest. ITS PAGE:
 *    drawn by Look after the library (the Get runs by Edit albums), the heading and the page's line by
 *    the parts drawn; offered only from a REAL scan, narrowed as the Get runs are; no button and a line
 *    saying so when the scan says the server can't check; held back after a run that measured until a
 *    read begun after it has landed; the albums it found under small headings, each row opening its
 *    FOLDER in the Edit panel - the open one aria-current, pressed again closing it, a rename followed,
 *    a delete marked and opening nothing; all of it still there on a page drawn again.
 *
 * Run it with:  node ui/test/care.sim.cjs   (TMPDIR somewhere writable inside a sandbox)
 */

const { execFileSync } = require('child_process')
const fs = require('fs'), os = require('os'), path = require('path')

const UI = path.resolve(__dirname, '..')

let failures = 0
function check(label, actual, expected) {
  const ok = JSON.stringify(actual) === JSON.stringify(expected)
  if (!ok) failures++
  console.log(`  ${ok ? 'PASS' : 'FAIL'}  ${label}: ${JSON.stringify(actual)}` +
              (ok ? '' : `  (expected ${JSON.stringify(expected)})`))
}
const settle = () => new Promise((resolve) => setImmediate(() => setImmediate(resolve)))

const OUT = fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-care-'))
execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
  'src/lib/bulkTargets.ts', 'src/lib/libraryCare.ts', 'src/lib/audioCheck.ts', 'src/lib/typedMatch.ts', 'src/app/useLibraryCare.ts', 'src/app/LibraryCare.tsx',
  'src/components/RetimeLyrics.tsx', 'src/app/FolderPicker.tsx',
  '--rootDir', 'src', '--outDir', OUT, '--module', 'commonjs', '--target', 'es2022', '--skipLibCheck', '--moduleResolution', 'node',
  '--lib', 'es2022,dom,dom.iterable', '--jsx', 'react-jsx', '--jsxImportSource', 'preact',
], { cwd: UI, stdio: 'inherit' })

//? JSX as plain objects, and hooks with a cursor whose effects run on commit - needslook.sim's stand-in
fs.mkdirSync(path.join(OUT, 'node_modules/preact'), { recursive: true })
fs.writeFileSync(path.join(OUT, 'node_modules/preact/index.js'), `exports.Fragment = 'fragment'\n`)
fs.writeFileSync(path.join(OUT, 'node_modules/preact/jsx-runtime.js'), `
exports.jsx = exports.jsxs = (type, props, key) => ({ type, props: props || {}, key })
exports.Fragment = 'fragment'
`)
fs.writeFileSync(path.join(OUT, 'node_modules/preact/hooks.js'), `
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
  render.unmount = () => { for (const s of root.slots) if (s && typeof s.cleanup === 'function') s.cleanup() }
  render.slots = root.slots
  return render
}
`)

const write = (file, body) => fs.writeFileSync(path.join(OUT, file), body)
//? deadwax, as the test says it answers: each call kept with its route and album, answered by hand
write('api/library.js', `
const C = () => globalThis.__care
const ask = (route, path, more) => new Promise((resolve, reject) => C().calls.push({ route, path, resolve, reject, ...more }))
exports.fetchCoverArt = (path, options) => ask('art', path, { options })
exports.fetchDiscArt = (path) => ask('disc', path)
exports.fetchLyrics = (path, options) => ask(options && options.retime ? 'retime' : 'lyrics', path, { options })
exports.checkAudio = (path) => ask('audio', path)
exports.listAlbums = () => new Promise((resolve, reject) => C().lists.push({ resolve, reject }))
exports.loadScan = (mode) => { C().snapshots.push(mode); return Promise.reject(new Error('not this way')) }
`)
write('hooks/useLibrary.js', `exports.useLibrary = (enabled) => { globalThis.__care.enabled.push(enabled); return globalThis.__care.library }\n`)
write('lib/libraryEvents.js', `exports.announceAlbumsFiled = () => { globalThis.__care.announced++ }\n`)
write('player/icons.js', `exports.ChevronLeftIcon = function Icon() { return null }\n`)
//? (3.0.10) what a found album's row hands the Edit panel to send focus back to: the element pressed, as needslook.sim has it
write('app/useSheet.js', `exports.takeOpener = (event) => event?.currentTarget ?? null\n`)
write('components/Loading.js', `exports.Loading = ({ label }) => ({ type: 'span', props: { class: 'loading-blocks', role: 'status', children: label } })\n`)

const C = globalThis.__care = { calls: [], lists: [], snapshots: [], enabled: [], announced: 0, library: null, reloads: [] }
function reset() {
  C.calls.length = 0; C.lists.length = 0; C.snapshots.length = 0; C.enabled.length = 0; C.announced = 0; C.reloads.length = 0
}

const B = require(path.join(OUT, 'lib/bulkTargets.js'))
const L = require(path.join(OUT, 'lib/libraryCare.js'))
const A = require(path.join(OUT, 'lib/audioCheck.js'))
const T = require(path.join(OUT, 'lib/typedMatch.js'))
const { ApiError } = require(path.join(OUT, 'api/http.js'))
const S = require(path.join(OUT, 'app/useLibraryCare.js'))
const { LibraryCare } = require(path.join(OUT, 'app/LibraryCare.js'))
const R = require(path.join(OUT, 'lib/appRoutes.js'))
const RT = require(path.join(OUT, 'components/RetimeLyrics.js'))
const { FolderPicker } = require(path.join(OUT, 'app/FolderPicker.js'))
const hooks = require(path.join(OUT, 'node_modules/preact/hooks.js'))

/* ===== the tree ===== */

let tree = null
//? function components drawn through (Loading, the icon) - none of them holds state of its own
function expand(node) {
  if (node === null || node === undefined || typeof node !== 'object') return node
  if (Array.isArray(node)) return node.map(expand)
  if (typeof node.type === 'function') return expand(node.type(node.props))
  return { ...node, props: { ...node.props, children: expand(node.props?.children) } }
}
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
const classed = (name, within) => find(byClass(name), within)
const buttons = (within) => find((node) => node.type === 'button', within)
const button = (label, within) => buttons(within).find((node) => words(node).trim() === label)

//? (2.0.0-player.61) Library care is handed its parts by permission: `admin` here stands for an admin's - all of them -
//? or anyone else's, none
const PARTS = (admin) => ({ shown: admin, rescan: admin, held: admin, bulk: admin })
function mount(component, props) {
  const render = hooks.root(component)
  const all = { ...props }
  const draw = (more = {}) => {
    Object.assign(all, more)
    if ('admin' in all) all.parts = PARTS(!!all.admin)
    tree = expand(render(all))
    render.commit()
    tree = expand(render(all))
    render.commit()
    return tree
  }
  //? how many times the page has been told to draw again - its first hook, the `redraw` counter the
  //? store's listener moves (the page's state is its module's: nothing else would draw it again)
  const redraws = () => render.slots[0]?.v ?? 0
  return { draw, all, redraws, unmount: () => render.unmount() }
}

/* ===== the albums ===== */

const album = (folder, more = {}) => ({
  path: folder, artist: folder.split('/')[0], album: folder.split('/')[1].replace(/ \(\d{4}\)$/, ''), edition: '', year: '2000',
  art: 'file', art_mtime: 1, release_mbid: 'mb', disc_art: [], lyrics_count: 1, track_count: 10, total_size: 100 * 1024 * 1024,
  duration: 2400, mixed_tags: false, needs_attention: false, severity: 0, formats: ['FLAC'], issues: [], ignored_issues: [], ...more,
})
const paths = (albums) => albums.map((one) => one.path)

console.log('\nwhich albums each run takes')
{
  const NOTHING = album('Bare/Rip (2001)', { art: '', release_mbid: '', disc_art: [], lyrics_count: 0 })
  const COVERLESS = album('Portishead/Dummy (1994)', { art: '', release_mbid: 'r-dummy' })
  const SCAN_ONLY = album('Portishead/Third (2008)', { disc_art: ['cd.jpg'] })
  const OWN_DISC = album('Radiohead/In Rainbows (2007)', { disc_art: ['Disc1.JPG', 'disc2.jpg'] })
  const EMBEDDED = album('Air/Moon Safari (1998)', { art: 'embedded', disc_art: ['disc.png'] })
  const LIBRARY = [NOTHING, COVERLESS, SCAN_ONLY, OWN_DISC, EMBEDDED]
  check('covers: a release and no cover (an embedded one is a cover; no release, nothing to ask)', paths(B.bulkTargets('covers', LIBRARY)), ['Portishead/Dummy (1994)'])
  check('CD art: a release and none of deadwax\'s own disc* images - a download\'s cd.jpg doesn\'t count, case aside',
    paths(B.bulkTargets('disc', LIBRARY)), ['Portishead/Dummy (1994)', 'Portishead/Third (2008)'])
  check('lyrics: no lyrics at all - one track with some keeps it out', paths(B.bulkTargets('lyrics', LIBRARY)), ['Bare/Rip (2001)'])
  check('bulkTargets by kind, in the order the page draws them', [B.BULK_KINDS, ...B.BULK_KINDS.map((kind) => paths(B.bulkTargets(kind, LIBRARY)))],
    [['covers', 'disc', 'lyrics'], ['Portishead/Dummy (1994)'], ['Portishead/Dummy (1994)', 'Portishead/Third (2008)'], ['Bare/Rip (2001)']])
  check('hasOwnDiscArt: disc*, any case - never cd*', [B.hasOwnDiscArt({ disc_art: ['DISC.jpg'] }), B.hasOwnDiscArt({ disc_art: ['cd1.jpg'] }), B.hasOwnDiscArt({}), B.hasOwnDiscArt({ disc_art: [] })],
    [true, false, false, false])

  //? the main page's own rules as they stood in LibraryView.tsx before the move, word for word (a
  //? literal since that page retired): the lib's targets are those, in the same order, over every combination
  const BEFORE = {
    covers: (albums) => albums.filter((one) => !one.art && one.release_mbid),
    lyrics: (albums) => albums.filter((one) => !one.lyrics_count),
    disc: (albums) => albums.filter((one) => one.release_mbid
      && !(one.disc_art ?? []).some((name) => name.toLowerCase().startsWith('disc'))),
  }
  const every = []
  for (const art of ['', 'file', 'embedded']) {
    for (const release of ['', 'r1']) {
      for (const disc of [undefined, [], ['cd.jpg'], ['disc.jpg'], ['Disc2.PNG', 'cd.jpg'], ['discography.txt']]) {
        for (const lyrics of [0, 1, 12]) every.push(album(`A/${every.length}`, { art, release_mbid: release, disc_art: disc, lyrics_count: lyrics }))
      }
    }
  }
  check(`the main page's targets as they were, over all ${every.length} combinations: the same albums, in the same order`,
    B.BULK_KINDS.map((kind) => JSON.stringify(paths(B.bulkTargets(kind, every))) === JSON.stringify(paths(BEFORE[kind](every)))), [true, true, true])
  check('...and each takes some and leaves some (the comparison means something)', B.BULK_KINDS.map((kind) => [B.bulkTargets(kind, every).length > 0, B.bulkTargets(kind, every).length < every.length]),
    [[true, true], [true, true], [true, true]])
}

console.log('\na run: one album at a time, Stop, what each came to')
async function runs() {
  const answers = []
  let inFlight = 0, most = 0
  const step = (album) => new Promise((resolve, reject) => {
    inFlight++; most = Math.max(most, inFlight)
    answers.push({ album, resolve: (value) => { inFlight--; resolve(value) }, reject: (error) => { inFlight--; reject(error) } })
  })
  const seen = []
  let stop = false
  const done = B.runBulk(['a', 'b', 'c', 'd'], step, (run) => seen.push({ ...run }), () => stop, (album) => (album === 'c' ? 7 : 1))
  await settle()
  check('it starts: the run said, the first album asked - and only the first', [seen[0], answers.map((one) => one.album)], [{ total: 4, done: 0, written: 0, missing: 0, failed: 0, running: true }, ['a']])
  answers[0].resolve({ written: 1 })
  await settle()
  check('...the next asked only once the last has answered', [answers.map((one) => one.album), seen.at(-1).done, seen.at(-1).written], [['a', 'b'], 1, 1])
  answers[1].resolve({ missing: 1 })
  await settle()
  answers[2].reject(new Error('the step threw anyway'))
  await settle()
  check('a step that throws counts its album failed - as many as failedAs says (a lyrics album\'s tracks)', seen.at(-1), { total: 4, done: 3, written: 1, missing: 1, failed: 7, running: true })
  stop = true
  answers[3].resolve({ written: 2, failed: 1 })
  const run = await done
  check('Stop pressed during the last album: it lands after that album, the run ended and said', [run, seen.at(-1)], [{ total: 4, done: 4, written: 3, missing: 1, failed: 8, running: false }, run])
  check('...never two albums at once', most, 1)

  const asked = []
  const stopped = await B.runBulk(['a', 'b', 'c'], async (album) => { asked.push(album); return { written: 1 } }, () => {}, () => asked.length >= 1)
  check('Stop asked before each album: pressed during the first, nothing more asked', [asked, stopped.done, stopped.total, stopped.running], [['a'], 1, 3, false])
  const empty = await B.runBulk([], async () => ({ written: 1 }), () => {}, () => false)
  check('nothing to do: a run of none, ended at once', empty, { total: 0, done: 0, written: 0, missing: 0, failed: 0, running: false })
  check('addOutcome: one more done, each count added, a count left out none', B.addOutcome(B.startRun(2), { missing: 3 }), { total: 2, done: 1, written: 0, missing: 3, failed: 0, running: true })

  //? (2.0.8, UX batch 5) each run's result in sentences - it was the main page's status bar's lower-case run-on line. A
  //? template of its own here, so a change to bulkSummary is a change to this too: a failed cover or CD art is taken by
  //? the next run, a failed track's lyrics are sent to the album's own Get lyrics (lyricsTargets never takes an album
  //? with some)
  const each = (count, one, many) => `${count} ${count === 1 ? one : many}`
  const sentences = {
    covers: (r) => [`Got ${each(r.written, 'cover', 'covers')}.`, r.missing ? `${r.missing} ${r.missing === 1 ? 'has' : 'have'} none in the Cover Art Archive.` : '',
      r.failed ? `${r.failed} failed - run it again to try ${r.failed === 1 ? 'it' : 'them'} again.` : '', r.done < r.total ? `Stopped at ${r.done} of ${r.total}.` : ''].filter(Boolean).join(' '),
    disc: (r) => [`Got CD art for ${each(r.written, 'album', 'albums')}.`, r.missing ? `${r.missing} ${r.missing === 1 ? 'has' : 'have'} none to find.` : '',
      r.failed ? `${r.failed} failed - run it again to try ${r.failed === 1 ? 'it' : 'them'} again.` : '', r.done < r.total ? `Stopped at ${r.done} of ${r.total}.` : ''].filter(Boolean).join(' '),
    lyrics: (r) => [`Saved lyrics for ${each(r.written, 'track', 'tracks')}.`, r.missing ? `${r.missing} ${r.missing === 1 ? "isn't on LRCLIB or is" : "aren't on LRCLIB or are"} instrumental.` : '',
      r.failed ? `${r.failed} failed - try ${r.failed === 1 ? 'it' : 'them'} again from the album's own Get lyrics, in Edit album.` : '', r.done < r.total ? `Stopped at ${r.done} of ${r.total} albums.` : ''].filter(Boolean).join(' '),
  }
  const cases = [
    { total: 10, done: 10, written: 1, missing: 0, failed: 0, running: false },
    { total: 10, done: 10, written: 7, missing: 2, failed: 1, running: false },
    { total: 12, done: 4, written: 0, missing: 1, failed: 3, running: false },
    { total: 3, done: 3, written: 0, missing: 0, failed: 0, running: false },
  ]
  check('the words for a finished run are sentences, for every run and outcome (2.0.8)',
    B.BULK_KINDS.flatMap((kind) => cases.map((one) => B.bulkSummary(kind, one) === sentences[kind](one))), Array(12).fill(true))
  check('...for instance', [B.bulkSummary('covers', cases[1]), B.bulkSummary('disc', cases[2]), B.bulkSummary('lyrics', cases[2])],
    ['Got 7 covers. 2 have none in the Cover Art Archive. 1 failed - run it again to try it again.',
      'Got CD art for 0 albums. 1 has none to find. 3 failed - run it again to try them again. Stopped at 4 of 12.',
      "Saved lyrics for 0 tracks. 1 isn't on LRCLIB or is instrumental. 3 failed - try them again from the album's own Get lyrics, in Edit album. Stopped at 4 of 12 albums."])
  check('...none of it lower-case, run on, or the Archive by a nickname', B.BULK_KINDS.flatMap((kind) => cases.map((one) => B.bulkSummary(kind, one)))
    .filter((said) => /^[a-z]|\(stopped|try those|on the Archive/.test(said)), [])
}

function pageWords() {
  console.log('\nthe page\'s words, and typing to narrow')
  check('typing: every word somewhere, accents and case aside; nothing typed matches everything',
    [T.matchesTyped('Sigur Rós/( ) (2002)', 'sigur ros 2002'), T.matchesTyped('Björk/Homogenic', 'BJORK homo'), T.matchesTyped('Portishead/Dummy', 'portishead third'), T.matchesTyped('x', '   '), T.searchFold('Ÿ É ñ')],
    [true, true, false, true, 'y e n'])
  const LIB = [
    album('Portishead/Dummy (1994)'), album('Portishead/Third (2008)', { edition: 'Made in Germany' }),
    album('Sigur Rós/Takk (2005)'), album('Old Rips/Third rip', { artist: 'Portishead', album: 'Third' }),
  ]
  check('narrowAlbums: the artist, album, edition or folder holding every word',
    [paths(L.narrowAlbums(LIB, 'portishead third')), paths(L.narrowAlbums(LIB, 'germany')), paths(L.narrowAlbums(LIB, 'sigur ros')), paths(L.narrowAlbums(LIB, 'rips')), L.narrowAlbums(LIB, '').length, L.narrowAlbums(LIB, 'nothing like it').length],
    [['Portishead/Third (2008)', 'Old Rips/Third rip'], ['Portishead/Third (2008)'], ['Sigur Rós/Takk (2005)'], ['Old Rips/Third rip'], 4, 0])
  check('what the runs act on, said under the field',
    [L.scopeLine(4, 4, ''), L.scopeLine(2, 4, ' third '), L.scopeLine(0, 4, 'zz'), L.scopeLine(1, 1, '')],
    ['The runs act on the whole library: 4 album folders.', 'The runs act on 2 of 4 album folders: those matching “third”.', 'No album folder matches “zz”.', 'The runs act on the whole library: 1 album folder.'])
  check('what a run will do, said before it starts: how many, which, where, and what it writes',
    [L.planWords('covers', 12, ''), L.planWords('disc', 1, 'portishead'), L.planWords('lyrics', 3, '')],
    ["12 album folders matched to a release with no cover in the whole library. Each cover comes from the Cover Art Archive, for the release the album is matched to, and is saved beside its tracks - nothing else about the album changes.",
      "1 album folder matched to a release with no disc picture from deadwax yet among the folders matching “portishead”. A picture of each disc comes from the Cover Art Archive (or fanart.tv, with a key in Server settings) and is saved beside the tracks - nothing else changes.",
      "3 album folders with no lyrics at all in the whole library. Each track's lyrics come from LRCLIB and are saved beside it - nothing else changes. An album with some lyrics is finished from its own Get lyrics, in Edit album."])
  check('...and with nothing to do, that', [L.planWords('covers', 0, ''), L.planWords('disc', 0, 'x'), L.planWords('lyrics', 0, '')],
    ['No album matched to a release is missing its cover in the whole library.', 'Every album matched to a release has a disc picture from deadwax among the folders matching “x”.', 'Every album has some lyrics in the whole library.'])
  check('the buttons are the main page\'s words', B.BULK_KINDS.map((kind) => L.BULK_LABELS[kind]), ['Get covers', 'Get CD art', 'Get lyrics'])
  //? (2.0.0-player.65, the 2.0.0 release review) the page's line names only the parts drawn for this person
  check('what the page is for names only what it draws: both, the runs alone (Edit albums), Rescan alone (Look after the library)',
    [L.careLine({ rescan: true, bulk: true }) === L.CARE_LINE, /Rescan/.test(L.careLine({ rescan: false, bulk: true })),
      /runs|covers|lyrics/.test(L.careLine({ rescan: true, bulk: false })), /^Rescan/.test(L.careLine({ rescan: true, bulk: false }))],
    [true, false, false, true])
  //? (2.0.8, UX batch 5) what the page is FOR - it said how it works ("through the same steps as an album's own Get
  //? buttons, each with Stop") - and when to Rescan, first
  check('...said as what it is for, and when to use Rescan (2.0.8)', [L.CARE_LINE, L.careLine({ rescan: false, bulk: true }), L.careLine({ rescan: true, bulk: false }), L.RESCAN_WORDS],
    ["Rescan the library after changing tags in another program, and fill in missing covers, CD art and lyrics across many albums at once - one album at a time, and Stop ends a run after the album it's on.",
      "Fill in missing covers, CD art and lyrics across many albums at once - one album at a time, and Stop ends a run after the album it's on.",
      'Rescan reads every file of the library again - use it after changing tags in another program.',
      "Use Rescan after editing tags in another program: deadwax spots a changed album by its folder's date, and editing tags in place doesn't change it. Albums added from a download show up without it."])
  const editions = [album('Portishead/Third (2008)'), album('Portishead/Third (2008) [Deluxe]', { album: 'Third' }), album('Air/Moon Safari (1998)', { total_size: 0, track_count: 1 })]
  check('the scan as the main page\'s status bar counts it: an album held in two pressings once, tracks, size',
    [L.scanTotals(editions), L.scanTotals([album('A/B (2000)', { total_size: 0, track_count: 1 })]), L.scanTotals([])], ['2 albums · 21 tracks · 200 MB', '1 album · 1 track', '0 albums · 0 tracks'])
  //? (review: "7 albums" in the scan line, then "8 albums with no lyrics" - a run takes FOLDERS, and the
  //? two pressings are two of them)
  const bare = editions.map((one) => ({ ...one, lyrics_count: 0 }))
  check('...while a run counts what it takes - album folders - so the two never read as two counts of albums',
    [L.scanTotals(bare).split(' · ')[0], L.planWords('lyrics', B.bulkTargets('lyrics', bare).length, '').split(' with ')[0], L.scopeLine(3, 3, '')],
    ['2 albums', '3 album folders', 'The runs act on the whole library: 3 album folders.'])
  const now = 1_700_000_000_000
  const scan = (more) => ({ loaded: true, stale: false, loading: false, scannedAt: now / 1000 - 180, scanSeconds: 4, ...more })
  check('how old it is, as the main page\'s status bar says it - or what is under way',
    [L.scanAge(scan({}), false, now), L.scanAge(scan({ scanSeconds: 0 }), false, now), L.scanAge(scan({ stale: true }), false, now), L.scanAge(scan({ stale: true, loading: true, scannedAt: now / 1000 - 7200 }), false, now),
      L.scanAge(scan({ stale: true, scannedAt: null }), false, now), L.scanAge(scan({ loaded: false }), false, now), L.scanAge(scan({ loading: true }), true, now), L.scanAge(scan({ scannedAt: null }), false, now)],
    ['Scanned 3 min ago in 4s', 'Scanned 3 min ago', 'Saved scan from 3 min ago', 'Saved scan from 2 h ago · checking for changes', 'Saved scan from an earlier visit', 'Reading the library…', 'Rescanning - reading every file again…', ''])
}

/* ===== the store: app/useLibraryCare.ts, the real module ===== */

const call = (route) => C.calls.find((one) => one.route === route && !one.answered)
const answer = async (route, reply) => {
  const one = call(route)
  one.answered = true
  if (reply instanceof Error) one.reject(reply)
  else one.resolve(reply)
  await settle()
}
const lyricsSummary = (more) => ({ written: 0, replaced: 0, kept: 0, missing: 0, instrumental: 0, untagged: 0, failed: 0, synced: 0, retimed: 0, unchanged: 0, custom: 0, problem: null, ...more })

async function store() {
  console.log('\nthe runs\' store (the real useLibraryCare.ts, against a faked deadwax)')
  reset()
  S.forgetLibraryCare()
  const one = album('A/One (2000)', { art: '' }), two = album('A/Two (2000)', { art: '' }), three = album('A/Three (2000)', { art: '' })
  check('nothing yet: no run of any kind, nothing typed', [S.libraryCareNow().runs, S.libraryCareNow().narrow], [{ covers: null, disc: null, lyrics: null }, ''])
  const started = S.startBulk('covers', [one, two, three])
  await settle()
  check('a cover run started: the first album asked through Get cover\'s own call, nothing else', C.calls.map((c) => [c.route, c.path]), [['art', 'A/One (2000)']])
  check('...the run kept in the module, running', S.libraryCareNow().runs.covers, { total: 3, done: 0, written: 0, missing: 0, failed: 0, running: true })
  void S.startBulk('covers', [three])
  await settle()
  check('...a second of the same kind while it runs: nothing', C.calls.length, 1)
  await answer('art', { written: 'cover.jpg', replaced: null })
  check('one answered: counted written, the next asked', [S.libraryCareNow().runs.covers.written, C.calls.map((c) => c.path)], [1, ['A/One (2000)', 'A/Two (2000)']])
  await answer('art', new ApiError(404, 'the Cover Art Archive has no front cover for that release', 'x'))
  check('a 404: none on the Archive, apart from a failure', [S.libraryCareNow().runs.covers.missing, S.libraryCareNow().runs.covers.failed], [1, 0])
  S.stopBulk('covers')
  check('Stop: said at once, the album being fetched still fetched', [S.libraryCareNow().stopping.covers, C.calls.length], [true, 3])
  await answer('art', new ApiError(502, 'the Archive could not be reached', 'x'))
  await started
  check('...anything else failed; the run ended there - nothing more asked', [S.libraryCareNow().runs.covers, S.libraryCareNow().stopping.covers, C.calls.length],
    [{ total: 3, done: 3, written: 1, missing: 1, failed: 1, running: false }, false, 3])
  check('...and the library told once, at its end, since a cover was written', C.announced, 1)
  check('...its kind behind the disk as it ended (the page holds its button back until the library is read again) - only its kind',
    S.libraryCareNow().behind, { covers: true, disc: false, lyrics: false })
  const before = S.libraryCareNow()
  S.caughtUp(['disc', 'lyrics'])
  check('caughtUp of kinds not behind: nothing moves, nobody told', S.libraryCareNow() === before, true)
  S.caughtUp(['covers'])
  check('caughtUp once the library has been read again: behind no more', S.libraryCareNow().behind.covers, false)

  reset()
  const stopped = S.startBulk('disc', [one, two, three])
  await settle()
  S.stopBulk('disc')
  await answer('disc', { written: ['disc.jpg'], source: 'caa' })
  const asked = C.calls.map((c) => c.path)
  //? (were Stop ignored, the next album would be out: answered here so the sim goes on to say so)
  while (call('disc')) await answer('disc', new ApiError(404, 'no CD art', 'x'))
  await stopped
  check('Stop during the first of three: that album finished, nothing more asked, "stopped at 1 of 3"',
    [asked, S.libraryCareNow().runs.disc, B.bulkSummary('disc', S.libraryCareNow().runs.disc)],
    [['A/One (2000)'], { total: 3, done: 1, written: 1, missing: 0, failed: 0, running: false }, 'Got CD art for 1 album. Stopped at 1 of 3.'])
  check('...a stopped run that wrote is behind the disk too', S.libraryCareNow().behind.disc, true)
  S.caughtUp(['disc'])

  reset()
  const lyricsRun = S.startBulk('lyrics', [one, two])
  await settle()
  check('a lyrics run: the album asked through Get lyrics\' own call, not re-timing', [call('lyrics')?.path, call('lyrics')?.options], ['A/One (2000)', undefined])
  await answer('lyrics', lyricsSummary({ written: 6, replaced: 1, missing: 2, instrumental: 1, failed: 0 }))
  await answer('lyrics', new Error('LRCLIB went away'))
  await lyricsRun
  check('...counted in TRACKS: saved, not on LRCLIB or instrumental, failed - a lookup that failed outright, every track of its album',
    S.libraryCareNow().runs.lyrics, { total: 2, done: 2, written: 7, missing: 3, failed: 10, running: false })
  check('...the cover run\'s result kept beside it, untouched', S.libraryCareNow().runs.covers.done, 3)

  reset()
  const nothing = S.startBulk('disc', [one])
  await settle()
  await answer('disc', new ApiError(404, 'no CD art', 'x'))
  await nothing
  check('a run that wrote nothing: the library not told, its kind not behind', [S.libraryCareNow().runs.disc.missing, C.announced, S.libraryCareNow().behind.disc], [1, 0, false])
  check('a run of nothing is no run', [await S.startBulk('disc', []), C.calls.length, S.libraryCareNow().runs.disc.missing], [undefined, 1, 1])
  S.stopBulk('disc')
  check('Stop with nothing running: nothing', S.libraryCareNow().stopping.disc, false)

  S.setCareNarrow('portishead')
  check('the narrowing kept in the module too', S.libraryCareNow().narrow, 'portishead')
  reset()
  const late = S.startBulk('covers', [one])
  await settle()
  S.forgetLibraryCare()
  await answer('art', { written: 'cover.jpg' })
  await late
  check('a run from before a forget (a fresh page) draws nothing over it - its own latestOnly', S.libraryCareNow().runs.covers, null)
}

/* ===== the page: app/LibraryCare.tsx ===== */

function libraryOf(albums, more = {}) {
  C.library = {
    albums, problem: null, error: null, loading: false, loaded: true, stale: false, scannedAt: Date.now() / 1000 - 120, scanSeconds: 3,
    reload: (force) => new Promise((resolve) => C.reloads.push({ force, resolve })), ...more,
  }
}

async function page() {
  console.log('\nthe page: not the admin, a note - and nothing asked')
  {
    reset()
    S.forgetLibraryCare()
    libraryOf([album('A/B (2000)')])
    const refused = mount(LibraryCare, { admin: false, live: true, backLabel: 'You', onBack() {} })
    refused.draw()
    check('the note, and no link out (the phone\'s pointer at the main page went in 2.0.0-player.47)',
      [words(classed('app-placeholder-text')[0]), find((node) => node.type === 'a').length], [R.MANAGING_ADMINS_ONLY, 0])
    check('...the library never read, no Rescan, no run', [C.enabled.every((on) => on === false), !!button('Rescan'), classed('app-care-run').length], [true, false, 0])
    //? the page knows no frame: what was a desktop's is drawn for the admin, whatever App might hand it
    refused.draw({ admin: true, desktop: false })
    check('...the admin, told nothing of the frame: the library read, Rescan drawn', [C.enabled.at(-1), !!button('Rescan')], [true, true])
  }

  console.log('\nthe page: its line names only what it draws (2.0.0-player.65)')
  {
    reset()
    S.forgetLibraryCare()
    libraryOf([album('A/B (2000)')])
    const editOnly = mount(LibraryCare, { parts: { shown: true, rescan: false, held: false, bulk: true }, live: true, backLabel: 'You', onBack() {} })
    editOnly.draw()
    check('Edit albums alone: the runs, no Rescan - and the line says only the runs',
      [!!button('Rescan'), classed('app-care-run').length > 0, words(classed('app-care-line')[0]), /Rescan/.test(words(classed('app-care-line')[0]))],
      [false, true, L.careLine({ rescan: false, bulk: true }), false])
    const libraryOnly = mount(LibraryCare, { parts: { shown: true, rescan: true, held: true, bulk: false }, live: true, backLabel: 'You', onBack() {} })
    libraryOnly.draw()
    check('...Look after the library alone: Rescan, and the line names it alone',
      [!!button('Rescan'), words(classed('app-care-line')[0])], [true, L.careLine({ rescan: true, bulk: false })])
  }

  console.log('\nthe page: its states')
  {
    reset()
    libraryOf([], { loaded: false })
    const one = mount(LibraryCare, { admin: true, live: false, backLabel: 'You', onBack() {} })
    one.draw()
    check('not showing: the library not read', C.enabled.at(-1), false)
    one.draw({ live: true })
    check('showing: read; the spinner until the first answer', [C.enabled.at(-1), classed('pl-spinner').length, !!button('Rescan')], [true, 1, false])
    libraryOf([], { problem: 'LIBRARY_PATH is not set' })
    one.draw()
    check('LIBRARY_PATH not set: said plainly, nothing to press', [words(classed('app-care-state')[0]), !!button('Rescan'), classed('app-care-run').length], ['LIBRARY_PATH is not set', false, 0])
    libraryOf([], { error: 'HTTP 502' })
    one.draw()
    check('a failed read with nothing to show: said, with Try again', [words(classed('app-care-state')[0]).includes('HTTP 502'), !!button('Try again')], [true, true])
    button('Try again').props.onClick()
    check('...which reads the library again', C.reloads.map((r) => r.force), [false])
    //? (review: pinned) a read still out - this Try again's, or a Rescan's - is not read over: useLibrary
    //? draws only the newest answer, so a second plain read would drop the first one's
    libraryOf([], { error: 'HTTP 502', loading: true })
    one.draw()
    C.reloads.length = 0
    button('Try again').props.onClick()
    check('...but not while a read is still out: aria-disabled, and a press asks nothing over it', [button('Try again').props['aria-disabled'], C.reloads.length], ['true', 0])
  }

  console.log('\nthe page: Rescan')
  {
    reset()
    S.forgetLibraryCare()
    const LIB = [album('Portishead/Dummy (1994)', { art: '', release_mbid: 'r1' }), album('Portishead/Third (2008)', { lyrics_count: 0 })]
    libraryOf(LIB)
    const one = mount(LibraryCare, { admin: true, live: true, backLabel: 'You', onBack() {} })
    one.draw()
    check('what the scan holds and how old it is, as the main page says them - a status the screen reader hears',
      [words(classed('app-care-facts')[0]), classed('app-care-facts')[0].props.role], ['2 albums · 20 tracks · 200 MB · Scanned 2 min ago in 3s', 'status'])
    check('...and what Rescan is for: another program\'s retag doesn\'t move a folder\'s date', /another program/.test(words(classed('app-care-note')[0])), true)
    button('Rescan').props.onClick()
    one.draw()
    check('Rescan: the scan that ignores the cache (reload(true)), said while it runs', [C.reloads.map((r) => r.force), words(button('Rescanning…')), words(classed('app-care-facts')[0]).endsWith('Rescanning - reading every file again…')],
      [[true], 'Rescanning…', true])
    check('...refused while it is out: aria-disabled, and a second press asks nothing', [button('Rescanning…').props['aria-disabled'], (button('Rescanning…').props.onClick(), C.reloads.length)], ['true', 1])
    C.reloads[0].resolve(LIB)
    await settle()
    one.draw()
    check('...answered: Rescan again, and the library\'s listeners told once', [!!button('Rescan'), button('Rescan').props['aria-disabled'], C.announced], [true, undefined, 1])
    libraryOf(LIB, { stale: false, loading: true })
    one.draw()
    check('a plain scan under way is not a rescan - but Rescan waits for it', [words(classed('app-care-facts')[0]).includes('Rescanning'), button('Rescan').props['aria-disabled']], [false, 'true'])
    libraryOf(LIB, { stale: true, loading: true })
    one.draw()
    check('the saved scan in hand, the real one under way: said, and Rescan offered (as the main page offers it)', [words(classed('app-care-facts')[0]).includes('Saved scan from 2 min ago · checking for changes'), button('Rescan').props['aria-disabled']],
      [true, undefined])
    C.reloads.length = 0
    libraryOf(LIB, { stale: false })
    one.draw({ live: false })
    one.draw({ live: true })
    check('shown again later with nothing under way: the library read again underneath, once', C.reloads.map((r) => r.force), [false])
    //? (review: pinned) with a read still out - a Rescan pressed, the page left and come back to before it
    //? answered - nothing is read over it: useLibrary would draw the plain read, never the rescan's answer
    C.reloads.length = 0
    libraryOf(LIB, { stale: false, loading: true })
    one.draw({ live: false })
    one.draw({ live: true })
    check('...but not with a read still out (a Rescan\'s, say): nothing asked over it', C.reloads.length, 0)
    libraryOf(LIB, { error: 'HTTP 504' })
    one.draw()
    check('a refresh that failed with albums on screen: said with Try again beside the scan, the page kept',
      [words(classed('app-care-problem')[0]).startsWith("Couldn't read the library just now. (HTTP 504)"), !!button('Try again', classed('app-care-problem')[0]), !!button('Rescan')], [true, true, true])
    libraryOf(LIB, { error: 'HTTP 504', loading: true })
    one.draw()
    C.reloads.length = 0
    button('Try again', classed('app-care-problem')[0]).props.onClick()
    check('...its Try again refused while a read is out too: nothing asked over it', [button('Try again', classed('app-care-problem')[0]).props['aria-disabled'], C.reloads.length], ['true', 0])
  }

  console.log('\nthe page: the runs')
  {
    reset()
    S.forgetLibraryCare()
    const DUMMY = album('Portishead/Dummy (1994)', { art: '', release_mbid: 'r1', lyrics_count: 0 })
    const THIRD = album('Portishead/Third (2008)', { disc_art: ['cd.jpg'] })
    const TAKK = album('Sigur Rós/Takk (2005)', { art: '', release_mbid: 'r3', disc_art: ['disc.jpg'], lyrics_count: 0 })
    const LIB = [DUMMY, THIRD, TAKK]
    libraryOf(LIB, { stale: true })
    const one = mount(LibraryCare, { admin: true, live: true, backLabel: 'You', onBack() {} })
    one.draw()
    check('the saved scan in hand: no run offered yet - it can be behind what is on disk', [classed('app-care-run').length, buttons(classed('app-care-run')[0]).length, words(classed('app-care-note', classed('app-care-run')[0])[0])],
      [3, 0, 'Checking the library…'])
    libraryOf(LIB)
    one.draw()
    const runRow = (kind) => classed('app-care-run').find((row) => row.props['aria-labelledby'] === `app-care-${kind}`)
    check('the real scan in: each run with how many it takes, the main page\'s words',
      ['covers', 'disc', 'lyrics'].map((kind) => [words(classed('app-care-heading', runRow(kind))[0]), words(buttons(runRow(kind))[0])]),
      [['Covers', 'Get covers · 2'], ['CD art', 'Get CD art · 2'], ['Lyrics', 'Get lyrics · 2']])
    check('...each saying what it will act on before it starts, in album folders', words(classed('app-care-note', runRow('disc'))[0]).startsWith('2 album folders matched to a release with no disc picture from deadwax yet in the whole library.'), true)
    check('...and the whole library said under the field', words(classed('app-care-note')[1]), 'The runs act on the whole library: 3 album folders.')
    //? (2.0.0-player.47, review: at 17px on a phone "- empty for the whole library" was cut off mid-sentence -
    //? the line under the field says what an empty one means)
    check('...the field\'s placeholder short enough for a phone at 17px: what to type, nothing more',
      find((node) => node.type === 'input' && byClass('app-care-input')(node))[0].props.placeholder, 'Artist, album or folder')
    let told = one.redraws()
    find((node) => node.type === 'input' && byClass('app-care-input')(node))[0].props.onInput({ currentTarget: { value: 'portishead' } })
    check('words typed: the page told to draw again (the narrowing is the store\'s - nothing else would draw it)', one.redraws() > told, true)
    one.draw()
    check('words typed: kept, and every run narrowed to the albums they match',
      [S.libraryCareNow().narrow, words(classed('app-care-note')[1]), ['covers', 'disc', 'lyrics'].map((kind) => words(buttons(runRow(kind))[0]))],
      ['portishead', 'The runs act on 2 of 3 album folders: those matching “portishead”.', ['Get covers · 1', 'Get CD art · 2', 'Get lyrics · 1']])
    check('...said in each run too', words(classed('app-care-note', runRow('covers'))[0]).startsWith('1 album folder matched to a release with no cover among the folders matching “portishead”.'), true)

    told = one.redraws()
    buttons(runRow('disc'))[0].props.onClick()
    await settle()
    check('Get CD art pressed: the page told to draw again as the run starts', one.redraws() > told, true)
    one.draw()
    check('Get CD art pressed: the targets in view asked, one at a time, through Get CD art\'s call', C.calls.map((c) => [c.route, c.path]), [['disc', 'Portishead/Dummy (1994)']])
    check('...its button now Stop, with how far it has got; the run\'s words empty while it runs',
      [words(buttons(runRow('disc'))[0]), buttons(runRow('disc'))[0].props.class.includes('is-running'), classed('app-care-spin', runRow('disc')).length, words(classed('app-care-result', runRow('disc'))[0])],
      ['Stop after this album · 1 of 2', true, 1, ''])
    check('...the other runs still offered - each kind runs on its own, as on the main page', words(buttons(runRow('covers'))[0]), 'Get covers · 1')
    told = one.redraws()
    await answer('disc', { written: ['disc.jpg'], source: 'caa' })
    check('...told again as each album answers', one.redraws() > told, true)
    one.draw()
    check('one done: Stop says so - the album being fetched, the second', words(buttons(runRow('disc'))[0]), 'Stop after this album · 2 of 2')
    told = one.redraws()
    buttons(runRow('disc'))[0].props.onClick()
    check('...told again as Stop is pressed', one.redraws() > told, true)
    one.draw()
    check('Stop pressed: "Stopping after" the album being fetched, aria-disabled', [words(buttons(runRow('disc'))[0]), buttons(runRow('disc'))[0].props['aria-disabled']], ['Stopping after 2 of 2', 'true'])
    told = one.redraws()
    await answer('disc', new ApiError(404, 'no CD art', 'x'))
    check('...and as it ends', one.redraws() > told, true)
    one.draw()
    check('ended: its words, the main page\'s, kept on screen - a status the screen reader hears',
      [words(classed('app-care-result', runRow('disc'))[0]), classed('app-care-result', runRow('disc'))[0].props.role], ['Got CD art for 1 album. 1 has none to find.', 'status'])
    check('...and the library told once', C.announced, 1)

    //? (review: the scan in hand still listed Dummy as without CD art, so "Get CD art · 2" came back at
    //? once, where Stop had been - pressed again, every album asked again and refused, "2 failed")
    check('a run that wrote, ended: its button held back - never drawn again over the albums it just did - its plan saying the library is being checked, the library read again at once',
      [buttons(runRow('disc')).length, words(classed('app-care-note', runRow('disc'))[0]), C.reloads.map((r) => r.force)], [0, 'Checking the library…', [false]])
    check('...only its kind: the others still offered over the scan in hand', [words(buttons(runRow('covers'))[0]), words(buttons(runRow('lyrics'))[0])], ['Get covers · 1', 'Get lyrics · 1'])
    one.draw()
    check('...read once for it, however often the page draws meanwhile', C.reloads.length, 1)
    const AFTER = [{ ...DUMMY, disc_art: ['disc.jpg'] }, THIRD, TAKK]
    libraryOf(AFTER, { loading: true })
    C.reloads[0].resolve(AFTER)
    await settle()
    one.draw()
    check('...that read answered while a newer one is still out (only the newest is drawn): still held', buttons(runRow('disc')).length, 0)
    libraryOf(AFTER)
    one.draw()
    check('...answered, nothing newer out: offered again over the albums as they are now - the one the Archive had none for',
      [words(buttons(runRow('disc'))[0]), S.libraryCareNow().behind.disc, C.reloads.length], ['Get CD art · 1', false, 1])

    //? the page gone (the sidebar's Log, Back) and drawn again: the result still there
    one.unmount()
    const gone = one.redraws()
    const again = mount(LibraryCare, { admin: true, live: true, backLabel: 'You', onBack() {} })
    again.draw()
    check('the page left and come back to: the run\'s words still there, the words typed too',
      [words(classed('app-care-result', runRow('disc'))[0]), find((node) => node.type === 'input' && byClass('app-care-input')(node))[0].props.value], ['Got CD art for 1 album. 1 has none to find.', 'portishead'])
    buttons(runRow('lyrics'))[0].props.onClick()
    await settle()
    check('a page gone is told nothing more (its listener let go)', one.redraws(), gone)
    again.unmount()
    const third = mount(LibraryCare, { admin: true, live: true, backLabel: 'You', onBack() {} })
    third.draw()
    check('a run going on while the page was away: drawn running again, its Stop live', [words(buttons(runRow('lyrics'))[0]), (buttons(runRow('lyrics'))[0].props.onClick(), S.libraryCareNow().stopping.lyrics)],
      ['Stop after this album · 1 of 1', true])
    await answer('lyrics', lyricsSummary({ written: 9, instrumental: 1 }))
    third.draw()
    check('...its result said there once it ends', words(classed('app-care-result', runRow('lyrics'))[0]), "Saved lyrics for 9 tracks. 1 isn't on LRCLIB or is instrumental.")

    //? a run that wrote while no page drew it: a page drawn after begins every read of its own after it
    buttons(runRow('covers'))[0].props.onClick()
    await settle()
    third.unmount()
    await answer('art', { written: 'cover.jpg' })
    check('a run that wrote, ended while the page was away: behind', S.libraryCareNow().behind.covers, true)
    C.reloads.length = 0
    libraryOf([{ ...DUMMY, art: 'file', disc_art: ['disc.jpg'], lyrics_count: 9 }, THIRD, TAKK])
    const fourth = mount(LibraryCare, { admin: true, live: true, backLabel: 'You', onBack() {} })
    fourth.draw()
    check('...a page drawn after it: nothing held (its reads all come after the run), no read asked for it - drawn from the scan it reads',
      [S.libraryCareNow().behind, C.reloads.length, words(classed('app-care-note', runRow('covers'))[0]).startsWith('No album matched to a release is missing its cover')],
      [{ covers: false, disc: false, lyrics: false }, 0, true])
    fourth.unmount()

    //? a run's button gone with focus on it (nothing left to fetch): focus to the run's words
    S.forgetLibraryCare()
    reset()
    libraryOf([DUMMY])
    const focus = mount(LibraryCare, { admin: true, live: true, backLabel: 'You', onBack() {} })
    focus.draw()
    const wordsElement = { focused: false, focus() { this.focused = true } }
    const buttonElement = { isConnected: true }
    let body = { tag: 'button' }
    globalThis.document = { get activeElement() { return body }, body: { tag: 'body' } }
    const startButton = buttons(runRow('covers'))[0]
    startButton.props.ref(buttonElement)
    classed('app-care-result', runRow('covers'))[0].props.ref(wordsElement)
    startButton.props.onFocus()
    startButton.props.onClick()
    await settle()
    focus.draw()
    body = globalThis.document.body
    focus.draw()
    check('focus fallen to the page while the run\'s button is still there (a click elsewhere): left where it went', wordsElement.focused, false)
    body = { tag: 'button' }
    await answer('art', { written: 'cover.jpg' })
    libraryOf([{ ...DUMMY, art: 'file' }])
    //? (review: Chromium blurs a focused button AS it removes it - still in the page as it does - and
    //? that blur was read as focus moving on, so focus fell to the page)
    buttons(runRow('covers'))[0].props.onBlur({ currentTarget: buttonElement })
    buttonElement.isConnected = false
    buttons(runRow('covers'))[0]?.props.ref(null)
    body = globalThis.document.body
    focus.draw()
    check('the run ended with nothing left: its button gone (blurred as it went, as Chromium does), focus handed to its words - never to the page', [buttons(runRow('covers')).length, wordsElement.focused], [0, true])
    await settle()
    //? its read of the library answered: nothing behind any more
    C.reloads.at(-1).resolve([{ ...DUMMY, art: 'file' }])
    await settle()
    focus.draw()

    //? focus moved on from the button while it was still there: nothing to hand on when it goes
    reset()
    libraryOf([DUMMY])
    focus.draw()
    const words2 = { focused: false, focus() { this.focused = true } }
    const button2 = { isConnected: true }
    body = { tag: 'button' }
    buttons(runRow('covers'))[0].props.ref(button2)
    classed('app-care-result', runRow('covers'))[0].props.ref(words2)
    buttons(runRow('covers'))[0].props.onFocus()
    buttons(runRow('covers'))[0].props.onBlur({ currentTarget: button2 })
    buttons(runRow('covers'))[0].props.onClick()
    await settle()
    focus.draw()
    await answer('art', { written: 'cover.jpg' })
    libraryOf([{ ...DUMMY, art: 'file' }])
    button2.isConnected = false
    buttons(runRow('covers'))[0]?.props.ref(null)
    body = globalThis.document.body
    focus.draw()
    check('...but not once focus had moved on from it before it went', words2.focused, false)
    delete globalThis.document
  }
}

/* ===== Re-time saved lyrics: components/RetimeLyrics.tsx ===== */

async function retime() {
  console.log('\nRe-time saved lyrics (the settings tab\'s, drawn by both settings pages)')
  reset()
  RT.forgetRetime()
  const one = mount(RT.RetimeLyrics, { unsaved: true })
  one.draw()
  const retimeButton = () => buttons()[0]
  check('the lead a draft: refused - disabled, and why', [retimeButton().props.disabled, words(classed('settings-retime-note')[0]), retimeButton().props.title.startsWith('Save the new lead first')],
    [true, 'Save the new lead first.', true])
  one.draw({ unsaved: false })
  check('the lead saved: offered, saying what it is for', [retimeButton().props.disabled, words(retimeButton()), words(classed('settings-retime-note')[0])],
    [false, 'Re-time saved lyrics', 'Lyrics saved before the lead changed keep their old timings until re-timed.'])
  let told = one.redraws()
  retimeButton().props.onClick()
  await settle()
  check('pressed: told to draw again (the run is the module\'s - nothing else would draw it, on either settings page)', one.redraws() > told, true)
  one.draw()
  check('pressed: a REAL scan read - never the saved one - and the button its Stop', [C.lists.length, C.snapshots, words(retimeButton())], [1, [], 'Reading the library…'])
  C.lists[0].resolve({ albums: [album('A/One (2000)', { lyrics_count: 4 }), album('A/None (2000)', { lyrics_count: 0 }), album('A/Two (2000)', { lyrics_count: 2 })] })
  await settle()
  one.draw()
  //? (its count shows from the first album done - "reading the library" until then, as on the main page before the move)
  check('...the albums with lyrics, one at a time, through the re-time route', [C.calls.map((c) => [c.route, c.path, c.options]), words(retimeButton())],
    [[['retime', 'A/One (2000)', { retime: true }]], 'Reading the library…'])
  told = one.redraws()
  await answer('retime', lyricsSummary({ retimed: 3, unchanged: 1 }))
  check('...told again as an album answers', one.redraws() > told, true)
  one.draw()
  check('...one done: the next asked, the count moved', [C.calls.map((c) => c.path), words(retimeButton())], [['A/One (2000)', 'A/Two (2000)'], 'Re-timing 2 of 2 albums · Stop after this album'])
  one.unmount()
  const gone = one.redraws()
  const back = mount(RT.RetimeLyrics, { unsaved: false })
  back.draw()
  check('the page gone and drawn again (its tab left, the app\'s page left): the run still drawn, Stop and all', words(buttons()[0]), 'Re-timing 2 of 2 albums · Stop after this album')
  buttons()[0].props.onClick()
  await answer('retime', lyricsSummary({ custom: 1, failed: 1 }))
  check('...the page gone told nothing more (its listener let go)', one.redraws(), gone)
  back.draw()
  const ended = "Re-timed 3 tracks, 1 already at this lead, 1 left alone - not LRCLIB's timings any more, so edited by hand or from somewhere else, 1 failed - try again."
  check('...its words once it ends: re-timed, already at this lead, left alone, failed', words(classed('settings-retime-note')[0]), ended)
  const PROMPT = 'Lyrics saved before the lead changed keep their old timings until re-timed.'

  //? (review: kept in the module, an ended run's words outlived every later visit - the main page's tab
  //? left and come back to, a new lead saved meanwhile, still said "re-timed 3 tracks.")
  back.unmount()
  const later = mount(RT.RetimeLyrics, { unsaved: false })
  later.draw()
  check('an ended run said, then the tab left and come back to: the prompt again - as when the run was the component\'s', words(classed('settings-retime-note')[0]), PROMPT)
  later.unmount()

  //? a run that ends while nothing draws it says how it ended on coming back - once
  RT.forgetRetime()
  reset()
  const going = mount(RT.RetimeLyrics, { unsaved: false })
  going.draw()
  buttons()[0].props.onClick()
  await settle()
  C.lists[0].resolve({ albums: [album('A/One (2000)', { lyrics_count: 4 })] })
  await settle()
  going.unmount()
  await answer('retime', lyricsSummary({ retimed: 4 }))
  const comeBack = mount(RT.RetimeLyrics, { unsaved: false })
  comeBack.draw()
  check('a run that ended while nothing drew it: said on coming back', words(classed('settings-retime-note')[0]), 'Re-timed 4 tracks.')
  comeBack.unmount()
  const after = mount(RT.RetimeLyrics, { unsaved: false })
  after.draw()
  check('...once: the visit after says the prompt', words(classed('settings-retime-note')[0]), PROMPT)

  //? a new lead typed after a run ended: its words were at the old lead
  RT.forgetRetime()
  reset()
  after.draw()
  buttons()[0].props.onClick()
  await settle()
  C.lists[0].resolve({ albums: [album('A/One (2000)', { lyrics_count: 2 })] })
  await settle()
  await answer('retime', lyricsSummary({ retimed: 2 }))
  after.draw()
  check('ended, on screen', words(classed('settings-retime-note')[0]), 'Re-timed 2 tracks.')
  after.draw({ unsaved: true })
  check('...a new lead typed: "Save the new lead first."', words(classed('settings-retime-note')[0]), 'Save the new lead first.')
  after.draw({ unsaved: false })
  check('...saved: the prompt - never the old run\'s words, which were at the old lead', words(classed('settings-retime-note')[0]), PROMPT)

  //? a new lead typed while a run goes on, the run ending meanwhile: the same once it is saved
  RT.forgetRetime()
  reset()
  after.draw()
  buttons()[0].props.onClick()
  await settle()
  C.lists[0].resolve({ albums: [album('A/One (2000)', { lyrics_count: 2 })] })
  await settle()
  after.draw({ unsaved: true })
  await answer('retime', lyricsSummary({ retimed: 2 }))
  after.draw()
  after.draw({ unsaved: false })
  check('a new lead typed while it ran, the run ending meanwhile: once saved, the prompt', words(classed('settings-retime-note')[0]), PROMPT)

  //? (review: a new lead typed AND saved while it ran - the server reads the lead as each album is asked
  //? for, so the albums before the save moved to the old lead; "re-timed 5 tracks." under the new one
  //? read as though the whole library had been)
  RT.forgetRetime()
  reset()
  after.draw()
  buttons()[0].props.onClick()
  await settle()
  C.lists[0].resolve({ albums: [album('A/One (2000)', { lyrics_count: 2 }), album('A/Two (2000)', { lyrics_count: 3 })] })
  await settle()
  await answer('retime', lyricsSummary({ retimed: 2 }))
  after.draw({ unsaved: true })
  after.draw({ unsaved: false })
  check('a new lead typed and saved while it ran: the run goes on, Stop and all', words(buttons()[0]), 'Re-timing 2 of 2 albums · Stop after this album')
  await answer('retime', lyricsSummary({ retimed: 3 }))
  after.draw()
  check('...and as it ends, the prompt - never "re-timed 5 tracks.", part of which was at the lead no longer saved', words(classed('settings-retime-note')[0]), PROMPT)
  //? the next run starts clean: what it says is its own again
  buttons()[0].props.onClick()
  await settle()
  C.lists[1].resolve({ albums: [album('A/One (2000)', { lyrics_count: 2 })] })
  await settle()
  await answer('retime', lyricsSummary({ unchanged: 2 }))
  after.draw()
  check('...a run after it, nothing typed: its words, as ever', words(classed('settings-retime-note')[0]), 'Re-timed 0 tracks, 2 already at this lead.')
  //? the same however it ends: a lead typed and saved while the library was read, the read failing
  buttons()[0].props.onClick()
  await settle()
  after.draw({ unsaved: true })
  after.draw({ unsaved: false })
  C.lists[2].reject(new Error('HTTP 504'))
  await settle()
  after.draw()
  check('...a lead typed and saved while the library was read, the read failing: let go the same, the prompt', words(classed('settings-retime-note')[0]), PROMPT)
  after.unmount()
  const back2 = mount(RT.RetimeLyrics, { unsaved: false })
  RT.forgetRetime()
  reset()
  back2.draw()
  buttons()[0].props.onClick()
  await settle()
  C.lists[0].resolve({ albums: [album('A/One (2000)', { lyrics_count: 4 }), album('A/Two (2000)', { lyrics_count: 2 })] })
  await settle()
  back2.draw()
  buttons()[0].props.onClick()
  back2.draw()
  await answer('retime', new Error('LRCLIB went away'))
  back2.draw()
  check('Stop during the first album: it ends after it, said "stopped at" - a failed album counting its lyrics failed',
    [C.calls.length, words(classed('settings-retime-note')[0])], [1, 'Re-timed 0 tracks, 4 failed - try again. Stopped at 1 of 2 albums.'])
  RT.forgetRetime()
  reset()
  back2.draw()
  buttons()[0].props.onClick()
  await settle()
  C.lists[0].reject(new Error('HTTP 504'))
  await settle()
  back2.draw()
  check('the library couldn\'t be read: said, nothing re-timed', [words(classed('settings-retime-note')[0]), C.calls.length], ["Couldn't read the library. (HTTP 504)", 0])
  back2.unmount()
  const back3 = mount(RT.RetimeLyrics, { unsaved: false })
  back3.draw()
  check('...said once too: the tab left and come back to, the prompt', words(classed('settings-retime-note')[0]), PROMPT)
  back3.unmount()
  RT.forgetRetime()
}

/* ===== Choose the folder: app/FolderPicker.tsx ===== */

function picker() {
  console.log('\nChoose the folder (the Edit panel\'s list over the scan)')
  const SCAN = [album('Portishead/Dummy (1994)'), album('Old Rips/Third rip', { artist: 'Portishead', album: 'Third', release_mbid: '' }), album('Björk/Homogenic (1997)', { artist: '', album: '' })]
  const typed = [], picked = []
  //? FolderPicker uses useMemo: drawn in a root
  const render = hooks.root(FolderPicker)
  const at = (text) => { tree = expand(render({ albums: SCAN, typed: text, onType: (value) => typed.push(value), onPick: (folder) => picked.push(folder) })); render.commit() }
  at('')
  check('every folder of the scan, by path, each with its tags under it - "no release" for an untagged one',
    classed('app-edit-pick-choice').map((choice) => [words(classed('app-edit-pick-path', choice)[0]), words(classed('app-edit-pick-sub', choice)[0])]),
    [['Björk/Homogenic (1997)', 'No artist or album tags'], ['Old Rips/Third rip', 'Portishead - Third · no release'], ['Portishead/Dummy (1994)', 'Portishead - Dummy']])
  check('...and how many, over them, as a status', [words(find((node) => node.props?.role === 'status')[0]), find((node) => node.type === 'input')[0].props['aria-controls']],
    ['3 folders - pick the one this album is.', 'app-edit-pick-list'])
  //? (2.0.0-player.47, review: the field is a phone's too now, in the Edit sheet - 262px for words at 17px at
  //? 320 wide, where "Type part of its name, artist or path" lost "path"; the status under it says the rest)
  check('...the field\'s placeholder short enough for a phone at 17px: what to type, nothing more',
    find((node) => node.type === 'input')[0].props.placeholder, 'Name, artist or path')
  find((node) => node.type === 'input')[0].props.onInput({ currentTarget: { value: 'portishead third' } })
  check('typing told to the panel', typed, ['portishead third'])
  at('portishead third')
  check('...the list narrowed to every word, and said', [classed('app-edit-pick-path').map(words), words(find((node) => node.props?.role === 'status')[0])],
    [['Old Rips/Third rip'], '1 folder matches - pick the one this album is.'])
  classed('app-edit-pick-choice')[0].props.onClick()
  check('a folder clicked: handed on, by its path', picked, ['Old Rips/Third rip'])
  at('nothing like it')
  check('nothing matching: said, no list (and the field points at none)', [classed('app-edit-pick-choice').length, words(find((node) => node.props?.role === 'status')[0]), find((node) => node.type === 'input')[0].props['aria-controls']],
    [0, "No folder in the library's scan matches that.", undefined])
}

/* ===== the fake FLAC check (3.0.10): lib/audioCheck.ts, the store's fourth run, the page's ===== */

//? one song of the route's answer, as src/audio_check_kept.py's song_answer writes it
const song = (file, more = {}) => ({
  file, state: 'checked', fresh: true, verdict: 'nothing', findings: [], borderline: false, khz: null, fall_db: null, over_db: null,
  rate: 44100, bits: 16, bits_used: 16, words: 'Nothing found.', why: null, ...more,
})
const lossySong = (file, khz = 16) => song(file, { verdict: 'lossy', findings: ['lossy'], khz, words: `Nothing above ${khz.toFixed(1)} kHz.` })
const paddedSong = (file) => song(file, { verdict: 'padded', findings: ['padded'], bits: 24, words: 'Uses only 16 of its 24 bits.' })
const upsampledSong = (file) => song(file, { verdict: 'padded', findings: ['padded', 'upsampled'], bits: 24, rate: 96000, khz: 22, words: 'Uses only 16 of its 24 bits.' })
const edgeSong = (file, khz) => song(file, { verdict: 'borderline', borderline: true, khz, words: `Cuts off at ${khz.toFixed(1)} kHz, as the best lossy files do - and plenty of real masters.` })
const unreadSong = (file) => song(file, { state: 'unreadable', verdict: 'unreadable', rate: null, bits: null, bits_used: null, words: "Couldn't be read: libsndfile can't read it (Format not recognised).", why: "libsndfile can't read it (Format not recognised)" })
const failedSong = (file) => song(file, { state: 'failed', fresh: false, verdict: null, rate: null, bits: null, bits_used: null, words: "Couldn't be checked: it couldn't be read just now.", why: "it couldn't be read just now" })
const keptSong = (file) => song(file, { fresh: false })
//? the album's summary, counted as src/audio_check.py's album_verdict counts it - the fixtures' own arithmetic
const ISSUE = { lossy: 'looks_lossy', padded: 'padded_24bit', upsampled: 'looks_upsampled' }
function summaryOf(songs, evidence = {}) {
  const judged = songs.filter((one) => one.state === 'checked')
  const unreadable = songs.filter((one) => one.state === 'unreadable').length
  const count = (kind) => judged.filter((one) => one.findings.includes(kind)).length
  const suspect = judged.filter((one) => one.findings.length > 0).length
  const flagged = judged.length > 0 && suspect * 2 >= judged.length
  const issues = flagged ? Object.keys(ISSUE).filter((kind) => count(kind) * 2 >= judged.length).map((kind) => ISSUE[kind]) : []
  return {
    flacs: songs.length, checked: judged.length + unreadable, unchecked: songs.length - judged.length - unreadable, judged: judged.length, unreadable,
    lossy: count('lossy'), padded: count('padded'), upsampled: count('upsampled'), suspect,
    borderline: judged.filter((one) => one.verdict === 'borderline').length, flagged, issues,
    evidence: Object.fromEntries(issues.map((code) => [code, evidence[code] ?? `evidence of ${code}`])),
  }
}
const answerOf = (folder, songs, evidence) => ({ album_path: folder, shape: 1, measured: songs.filter((one) => one.fresh).length, songs, album: summaryOf(songs, evidence) })
const LOSSY_WORDS = "2 of 3 songs have nothing above 16.0 kHz. An MP3 of about 128 kbps stops there; a CD rip doesn't."
const flacs = (unchecked, total = unchecked) => ({ audio_check: { flacs: total, checked: total - unchecked, unchecked } })

async function audioRules() {
  console.log('\nthe fake FLAC check (3.0.10): which albums, what each came to, the words')
  const NEW = album('A/New (2000)', flacs(3)), PART = album('A/Part (2000)', flacs(1, 12)), DONE = album('A/Done (2000)', flacs(0, 9))
  const MP3S = album('A/Mp3s (2000)', { audio_check: null }), OLD = album('A/Old server (2000)')
  check('the targets: album folders with a FLAC not checked yet - not one all checked, one with no FLAC, one the scan says nothing of - in the order given',
    paths(A.audioTargets([DONE, NEW, MP3S, PART, OLD])), ['A/New (2000)', 'A/Part (2000)'])

  const flagged = answerOf('A/New (2000)', [lossySong('1'), lossySong('2'), song('3')], { looks_lossy: LOSSY_WORDS })
  const both = answerOf('A/Both', [upsampledSong('1'), upsampledSong('2')], { padded_24bit: 'Every song uses only 16 of its 24 bits: a 16-bit file padded out.', looks_upsampled: 'Every song is 96 kHz with nothing above 22.0 kHz: a CD-rate file stretched.' })
  const edges = answerOf('A/Edges', [edgeSong('1', 20.25), edgeSong('2', 20.6), edgeSong('3', 20.2), ...[4, 5, 6, 7, 8, 9, 10, 11].map((n) => song(String(n)))])
  const oneEdge = answerOf('A/Edge', [edgeSong('1', 20.5), song('2'), failedSong('3')])
  const sameEdge = answerOf('A/Same', [edgeSong('1', 20.52), edgeSong('2', 20.54)])
  const odd = answerOf('A/Odd', [lossySong('1', 17), ...[2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12].map((n) => song(String(n)))])
  const oddEdge = answerOf('A/Odd edge', [paddedSong('1'), edgeSong('2', 20.4), song('3'), song('4')])
  const unread = answerOf('A/Unread', [unreadSong('1'), song('2')])
  const flaggedEdge = answerOf('A/Flagged edge', [lossySong('1'), edgeSong('2', 20.4), unreadSong('3')], { looks_lossy: 'x' })
  const clean = answerOf('A/Clean', [song('1'), song('2')])
  const broke = answerOf('A/Broke', [failedSong('1'), song('2')])
  check('what an album came to: flagged; borderline or an odd song only when NOT flagged (the server\'s own rule); couldn\'t be read; couldn\'t be checked; nothing',
    [flagged, both, edges, odd, oddEdge, unread, flaggedEdge, clean, broke].map(A.groupsOf),
    [['flagged'], ['flagged'], ['borderline'], ['odd'], ['borderline', 'odd'], ['unreadable'], ['flagged', 'unreadable'], [], ['failed']])
  check('the groups in the order the page draws them, flagged first, each with its heading',
    [A.FOUND_GROUPS, A.FOUND_GROUPS.map((group) => A.FOUND_TITLES[group])],
    [['flagged', 'borderline', 'odd', 'unreadable', 'failed'], ['Flagged', 'Borderline', 'An odd song', "Couldn't be read", "Couldn't be checked"]])

  check('a flagged album\'s line: the server\'s evidence, verbatim - for each issue it raises',
    [A.foundLine('flagged', flagged), A.foundLine('flagged', both)],
    [LOSSY_WORDS, 'Every song uses only 16 of its 24 bits: a 16-bit file padded out. Every song is 96 kHz with nothing above 22.0 kHz: a CD-rate file stretched.'])
  check('a borderline album\'s: how many songs, and the range they stop in - the app\'s en dash, one figure when they agree to a decimal',
    [A.foundLine('borderline', edges), A.foundLine('borderline', sameEdge)],
    ['3 of 11 songs cut off at 20.2–20.6 kHz, as the best lossy files do - and plenty of real masters.',
      'Every song cuts off at 20.5 kHz, as the best lossy files do - and plenty of real masters.'])
  //? the cut-offs sit on 250 Hz steps, so half of them end in 5: said as the server's own sentences round them (Python's
  //? half-to-even: "20.2", where toFixed would say "20.3" beside a song the server calls 20.2)
  check('...a figure ending in 5 rounded as the server\'s own words round it', [20.25, 19.75, 20.75, 16.25, 20.5, 20.26].map((khz) => A.foundLine('borderline', answerOf('A/x', [edgeSong('1', khz)])).match(/at (\S+) kHz/)[1]),
    ['20.2', '19.8', '20.8', '16.2', '20.5', '20.3'])
  check('...one song, singular; and never speaking for a song not judged ("of the 2 songs checked")',
    A.foundLine('borderline', oneEdge), '1 of the 2 songs checked cuts off at 20.5 kHz, as the best lossy files do - and plenty of real masters.')
  check('an odd song\'s: how many, and the first such song\'s own sentence', [A.foundLine('odd', odd), A.foundLine('odd', oddEdge)],
    ['1 of 12 songs: Nothing above 17.0 kHz.', '1 of 4 songs: Uses only 16 of its 24 bits.'])
  check('couldn\'t be read, couldn\'t be checked: the first such song\'s own sentence', [A.foundLine('unreadable', unread), A.foundLine('failed', broke)],
    ["Couldn't be read: libsndfile can't read it (Format not recognised).", "Couldn't be checked: it couldn't be read just now."])
  check('a row\'s name: "Artist - Album", its edition (or which discs) after it; the folder for an album with no tags',
    [A.foundName(album('Portishead/Dummy (1994)')), A.foundName(album('Portishead/Third (2008)', { edition: 'Deluxe edition' })),
      A.foundName(album('Radiohead/In Rainbows (Disc 2)', { edition: 'x', disc_label: 'Disc 2' })), A.foundName(album('Old/Rip', { artist: '', album: '' }))],
    ['Portishead - Dummy', 'Portishead - Third · Deluxe edition', 'Radiohead - In Rainbows (Disc 2) · Disc 2', 'Old/Rip'])

  let run = A.startCheck(9)
  for (const [one, reply] of [[NEW, flagged], [album('A/Both'), both], [album('A/Edges'), edges], [album('A/Odd'), odd], [album('A/Odd edge'), oddEdge],
    [album('A/Unread'), unread], [album('A/Flagged edge'), flaggedEdge], [album('A/Clean'), clean]]) run = A.addChecked(run, one, reply)
  run = A.addFailedCall(run, album('A/Gone'), "Couldn't check this album.")
  check('the tally, in ALBUMS: an album raising two issues under each; borderline and an odd song never a flagged album\'s; a failed call with the failed songs',
    [run.tally, run.done, run.answered, run.measured],
    [{ lossy: 2, padded: 1, upsampled: 1, borderline: 2, odd: 2, unreadable: 2, failed: 1 }, 9, 8, 3 + 2 + 11 + 12 + 4 + 2 + 3 + 2])
  check('...each album listed under what it came to - one under two groups twice, a clean one nowhere',
    A.FOUND_GROUPS.map((group) => run.found[group].map((row) => row.path)),
    [['A/New (2000)', 'A/Both', 'A/Flagged edge'], ['A/Edges', 'A/Odd edge'], ['A/Odd', 'A/Odd edge'], ['A/Unread', 'A/Flagged edge'], ['A/Gone']])
  check('...a failed call\'s row: the words it was handed', run.found.failed[0], { path: 'A/Gone', name: 'A - Gone', line: "Couldn't check this album." })
  run = { ...run, running: false }
  check('what a finished run found, in a sentence - a part with none left out',
    A.checkSummary(run), "Checked 8 albums: 2 look lossy, 1 is 24-bit in name only, 1 looks upsampled, 2 borderline, 2 have an odd song, 2 couldn't be read. 1 couldn't be checked - run it again to try it again.")
  const tally = (more) => ({ ...A.startCheck(212), running: false, done: 212, answered: 212, tally: { lossy: 0, padded: 0, upsampled: 0, borderline: 0, odd: 0, unreadable: 0, failed: 0, ...more } })
  check('...the spec\'s own, and each part\'s singular and plural',
    [A.checkSummary(tally({ lossy: 3, padded: 1, upsampled: 1, borderline: 5, odd: 2, unreadable: 2 })), A.checkSummary(tally({ lossy: 1, padded: 2, upsampled: 2, odd: 1, unreadable: 1 }))],
    ["Checked 212 albums: 3 look lossy, 1 is 24-bit in name only, 1 looks upsampled, 5 borderline, 2 have an odd song, 2 couldn't be read.",
      "Checked 212 albums: 1 looks lossy, 2 are 24-bit in name only, 2 look upsampled, 1 has an odd song, 1 couldn't be read."])
  check('...clean: "nothing found" - never that the files are genuine', [A.checkSummary(tally({})), /genuine|real|fine|passed/.test(A.checkSummary(tally({})))], ['Checked 212 albums: nothing found.', false])
  check('...stopped; albums that couldn\'t be checked, tried again by the next run; nothing answered at all',
    [A.checkSummary({ ...tally({ borderline: 1 }), done: 40, answered: 40 }), A.checkSummary({ ...tally({ failed: 3 }), answered: 210 }), A.checkSummary({ ...tally({ failed: 1 }), total: 1, done: 1, answered: 0 })],
    ['Checked 40 albums: 1 borderline. Stopped at 40 of 212.', "Checked 210 albums: nothing found in what could be read. 3 couldn't be checked - run it again to try them again.", "1 couldn't be checked - run it again to try it again."])
  check('...ended by a server that can check nothing: its words, and where it stopped',
    A.checkSummary({ ...tally({}), done: 1, answered: 1, cannot: "deadwax is running without soundfile, so it can't check what a file's sound holds." }),
    "Checked 1 album: nothing found. deadwax is running without soundfile, so it can't check what a file's sound holds. Stopped at 1 of 212.")

  check('what the run will do, said before it starts: how many folders, where, that it only reads, where suspects show',
    [A.checkPlanWords(212, ''), A.checkPlanWords(1, 'portishead').split('. ')[0], A.checkPlanWords(0, ''), A.checkPlanWords(0, 'x')],
    ["212 album folders with a FLAC not checked yet in the whole library. About a minute of each song is read, looking for a lossy copy saved as FLAC, 24-bit in name only, or hi-res stretched from a CD. It only reads the files - nothing is changed, moved or removed - and what it suspects is listed in Needs a look. A file that can't be read stays unchecked, and is tried again by the next run.",
      '1 album folder with a FLAC not checked yet among the folders matching “portishead”', 'Every album with FLACs has been checked in the whole library.', 'Every album with FLACs has been checked among the folders matching “x”.'])
  check('...and where no album folder holds a FLAC at all, nothing has "been checked"', [A.checkPlanWords(0, '', 0), A.checkPlanWords(0, 'x', 0), A.checkPlanWords(2, '', 0).split('. ')[0]],
    ['No album folder holds a FLAC in the whole library.', 'No album folder holds a FLAC among the folders matching “x”.', '2 album folders with a FLAC not checked yet in the whole library'])
  check('...never promising the count reaches zero (a file that fails stays unchecked)', [/every|all of them|until none/i.test(A.checkPlanWords(3, '')), /stays unchecked/.test(A.checkPlanWords(3, ''))], [false, true])
  check('a server that can check nothing: said, the libraries it lacks only for whoever runs deadwax',
    [A.cannotCheckWords('numpy, soundfile', true), A.cannotCheckWords('soundfile', true), A.cannotCheckWords('numpy, soundfile', false), A.cannotCheckWords(null, true)],
    ["This server can't check FLAC files. deadwax is running without numpy and soundfile - the image has both.", "This server can't check FLAC files. deadwax is running without soundfile - the image has it.",
      "This server can't check FLAC files. Tell whoever runs deadwax.", "This server can't check FLAC files."])
  check('the button and the heading, in the web app\'s sentence case', [A.CHECK_LABEL, A.CHECK_TITLE], ['Check for fake FLACs', 'Fake FLACs'])
  check('the page\'s line names the check only where it is drawn; the runs\' heading by the runs drawn',
    [L.careLine({ rescan: true, bulk: true, audio: true }), L.careLine({ rescan: true, bulk: false, audio: true }), L.careLine({ rescan: false, bulk: false, audio: true }),
      L.careLine({ rescan: true, bulk: true, audio: false }) === L.CARE_LINE, L.runsTitle({ bulk: true, audio: true }), L.runsTitle({ bulk: true, audio: false }), L.runsTitle({ bulk: false, audio: true })],
    ["Rescan the library after changing tags in another program, fill in missing covers, CD art and lyrics across many albums at once, and check FLAC files for lossy copies and fake hi-res - one album at a time, and Stop ends a run after the album it's on.",
      "Rescan the library after changing tags in another program, and check FLAC files for lossy copies and fake hi-res - one album at a time, and Stop ends a run after the album it's on.",
      "Check FLAC files for lossy copies and fake hi-res - one album at a time, and Stop ends a run after the album it's on.",
      true, 'Covers, CD art, lyrics and fake FLACs', 'Covers, CD art and lyrics', 'Fake FLACs'])

  //? the run: the list it was handed walked ONCE - an album that failed is never asked again, however many are left
  const asked = [], seen = []
  let stop = false
  const steps = { a: { answer: clean }, b: { failed: 'no' }, c: 'throw', d: { answer: broke }, e: { answer: flagged } }
  const done = await A.runCheck(['a', 'b', 'c', 'd', 'e'].map((name) => album(`A/${name}`)), async (one) => {
    asked.push(one.path)
    const reply = steps[one.path.slice(2)]
    if (reply === 'throw') throw new Error('the step threw anyway')
    if (one.path === 'A/d') stop = true
    return reply
  }, (now) => seen.push(now), () => stop)
  check('a run: each album asked once, in order; a call that failed and a step that threw counted as couldn\'t be checked; Stop landing after the album being checked',
    [asked, done.done, done.total, done.answered, done.tally.failed, done.running, seen[0].running, seen.at(-1) === done],
    [['A/a', 'A/b', 'A/c', 'A/d'], 4, 5, 2, 3, false, true, true])
  check('...and said - "nothing found" beside albums that couldn\'t be checked speaking only for what was read', A.checkSummary(done), "Checked 2 albums: nothing found in what could be read. 3 couldn't be checked - run it again to try them again. Stopped at 4 of 5.")
  //? deadwax gone mid-run (a restart, the network): a few albums in a row never answered, and the run ends by itself
  const gone = []
  const away = await A.runCheck(['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'].map((name) => album(`A/${name}`)), async (one) => {
    gone.push(one.path)
    //? one that never reached deadwax, then one it answered (the count starts again), then it is gone for good
    if (one.path === 'A/a') return { failed: "Can't connect to deadwax.", away: true }
    if (one.path === 'A/b') return { answer: clean }
    if (one.path === 'A/c') return { failed: 'That album is not inside the library.' }
    return { failed: "Can't connect to deadwax.", away: true }
  }, () => {}, () => false)
  check('deadwax not answering: AWAY_LIMIT albums in a row end the run by itself - an answer or a refusal between starts the count again, and nothing after is asked',
    [A.AWAY_LIMIT, gone, away.done, away.tally.failed, away.cannot, away.running],
    [3, ['A/a', 'A/b', 'A/c', 'A/d', 'A/e', 'A/f'], 6, 5, A.CHECK_AWAY, false])
  check('...and said: what was checked, what wasn\'t, why it ended and where',
    A.checkSummary(away), "Checked 1 album: nothing found in what could be read. 5 couldn't be checked - run it again to try them again. deadwax stopped answering, so the check ended here. Stopped at 6 of 8.")
  const lastOnes = await A.runCheck(['a', 'b', 'c'].map((name) => album(`A/${name}`)), async () => ({ failed: "Can't connect to deadwax.", away: true }), () => {}, () => false)
  check('...the last albums of a run: it simply ends, with nothing cut short to explain', [lastOnes.done, lastOnes.cannot, A.checkSummary(lastOnes)], [3, null, "3 couldn't be checked - run it again to try them again."])
  const never = []
  const cannot = await A.runCheck([album('A/a'), album('A/b'), album('A/c')], async (one) => {
    never.push(one.path)
    return one.path === 'A/a' ? { answer: clean } : { cannot: "This server can't." }
  }, () => {}, () => false)
  check('a server that says it can check nothing ends the run at once - that album not done, nothing after it asked',
    [never, cannot.done, cannot.cannot, cannot.tally.failed, A.checkSummary(cannot)], [['A/a', 'A/b'], 1, "This server can't.", 0, "Checked 1 album: nothing found. This server can't. Stopped at 1 of 3."])
  const none = await A.runCheck([], async () => ({ answer: clean }), () => {}, () => false)
  check('a run of none: ended at once, nothing to say', [none.running, none.done, A.checkSummary(none)], [false, 0, ''])

  const moved = A.foundMoved(run, 'A/Odd edge', 'A/Odd edge [fixed]')
  check('a rename the Edit panel made: every row of that folder followed; a delete: marked, its place kept; another folder: the run itself',
    [moved.found.borderline.map((row) => row.path), moved.found.odd.map((row) => row.path), A.foundMoved(run, 'A/Gone', null).found.failed[0].deleted, A.foundMoved(run, 'A/Elsewhere', null) === run],
    [['A/Edges', 'A/Odd edge [fixed]'], ['A/Odd', 'A/Odd edge [fixed]'], true, true])

  check('Needs a look\'s evidence: the album\'s own sentence for the check\'s three issues - nothing for another issue, an album with none',
    [A.AUDIO_ISSUES, A.audioEvidence({ audio_check: flagged.album }, 'looks_lossy'), A.audioEvidence({ audio_check: flagged.album }, 'no_art'),
      A.audioEvidence({ audio_check: { evidence: { no_art: 'x', looks_lossy: ' ' } } }, 'no_art'), A.audioEvidence({ audio_check: { evidence: { looks_lossy: ' ' } } }, 'looks_lossy'),
      A.audioEvidence({ audio_check: null }, 'looks_lossy'), A.audioEvidence({}, 'padded_24bit')],
    [['looks_lossy', 'padded_24bit', 'looks_upsampled'], LOSSY_WORDS, null, null, null, null, null])
}

async function audioStore() {
  console.log('\nthe fake FLAC check\'s store (the real useLibraryCare.ts, against a faked deadwax)')
  reset()
  S.forgetLibraryCare()
  const one = album('A/One (2000)', flacs(2)), two = album('A/Two (2000)', flacs(2)), three = album('A/Three (2000)', flacs(2))
  check('nothing yet: no check, not stopping, not behind', [S.libraryCareNow().check, S.libraryCareNow().checkStopping, S.libraryCareNow().checkBehind], [null, false, false])
  const started = S.startAudioCheck([one, two, three])
  await settle()
  check('started: the first album asked through the check\'s own route, one a call - and only the first', C.calls.map((c) => [c.route, c.path]), [['audio', 'A/One (2000)']])
  check('...kept in the module, running', [S.libraryCareNow().check.running, S.libraryCareNow().check.total, S.libraryCareNow().check.done], [true, 3, 0])
  void S.startAudioCheck([three])
  await settle()
  check('...a second while it runs: nothing', C.calls.length, 1)
  await answer('audio', answerOf('A/One (2000)', [song('1'), song('2')]))
  check('one answered: counted, the next asked', [S.libraryCareNow().check.done, S.libraryCareNow().check.measured, C.calls.map((c) => c.path)], [1, 2, ['A/One (2000)', 'A/Two (2000)']])
  S.stopAudioCheck()
  check('Stop: said at once, the album being read still read', [S.libraryCareNow().checkStopping, C.calls.length], [true, 2])
  await answer('audio', new ApiError(500, "KeyError: 'rate'", 'x'))
  while (call('audio')) await answer('audio', answerOf('A/Three (2000)', [song('1')]))
  await started
  check('...a call that failed is an album that couldn\'t be checked, said through lib/errorWords.ts (its own words only as the detail); the run ended there - the third never asked',
    [C.calls.length, S.libraryCareNow().check.found.failed, S.libraryCareNow().checkStopping, A.checkSummary(S.libraryCareNow().check)],
    [2, [{ path: 'A/Two (2000)', name: 'A - Two', line: "Couldn't check this album. (KeyError: 'rate')" }], false,
      "Checked 1 album: nothing found in what could be read. 1 couldn't be checked - run it again to try it again. Stopped at 2 of 3."])
  check('...the library told once at its end, since songs were measured - and the check behind what is kept; the Get runs untouched',
    [C.announced, S.libraryCareNow().checkBehind, S.libraryCareNow().behind], [1, true, { covers: false, disc: false, lyrics: false }])
  S.checkCaughtUp()
  const before = S.libraryCareNow()
  S.checkCaughtUp()
  check('checkCaughtUp once the library has been read again: behind no more - and a second telling moves nothing', [before.checkBehind, S.libraryCareNow() === before], [false, true])

  reset()
  const kept = S.startAudioCheck([one])
  await settle()
  await answer('audio', answerOf('A/One (2000)', [keptSong('1'), keptSong('2')]))
  await kept
  //? (review) the scan in hand counted this album unchecked and the server had kept it since (a filing's own check,
  //? another tab's run): were the check not behind, the button would come back over the same album for ever
  check('a run that measured nothing (every song already kept): the library not told - but the check behind, so the page reads again and stops offering that album', [S.libraryCareNow().check.measured, C.announced, S.libraryCareNow().checkBehind], [0, 0, true])
  S.checkCaughtUp()
  check('a run of nothing is no run', [await S.startAudioCheck([]), C.calls.length], [undefined, 1])
  S.stopAudioCheck()
  check('Stop with nothing running: nothing', S.libraryCareNow().checkStopping, false)

  reset()
  const refused = S.startAudioCheck([one, two, three])
  await settle()
  await answer('audio', answerOf('A/One (2000)', [song('1'), song('2')]))
  await answer('audio', new ApiError(503, "deadwax is running without soundfile, so it can't check what a file's sound holds", 'x'))
  while (call('audio')) await answer('audio', answerOf('A/Three (2000)', [song('1')]))
  await refused
  check('a 503 - this server can check nothing - ends the run at once: nothing more asked, and the result says so in the server\'s words',
    [C.calls.length, S.libraryCareNow().check.done, A.checkSummary(S.libraryCareNow().check)],
    [2, 1, "Checked 1 album: nothing found. deadwax is running without soundfile, so it can't check what a file's sound holds. Stopped at 1 of 3."])
  S.checkCaughtUp()

  reset()
  const empty = S.startAudioCheck([one])
  await settle()
  await answer('audio', undefined)
  await empty
  check('an answer with no album in it is no answer: couldn\'t be checked - and with nothing answered, nothing is behind', [S.libraryCareNow().check.tally.failed, S.libraryCareNow().check.found.failed[0].line, S.libraryCareNow().checkBehind], [1, "Couldn't check this album.", false])

  //? (review) deadwax gone mid-run, through the real store: a fetch that never reached it is `away`, a refusal isn't
  reset()
  const five = ['One', 'Two', 'Three', 'Four', 'Five'].map((name) => album(`A/${name} (2000)`, flacs(2)))
  const offline = S.startAudioCheck(five)
  await settle()
  await answer('audio', new ApiError(404, 'that album is not inside the library', 'x'))
  for (let n = 0; n < 4 && call('audio'); n += 1) await answer('audio', new TypeError('Failed to fetch'))
  await offline
  check('deadwax gone mid-run: a refusal is an answer, three calls that never reached it end the run - the fifth album never asked, and the result says why',
    [C.calls.length, S.libraryCareNow().check.done, S.libraryCareNow().check.tally.failed, S.libraryCareNow().check.cannot, S.libraryCareNow().checkBehind],
    [4, 4, 4, A.CHECK_AWAY, false])

  const was = S.libraryCareNow()
  S.checkedAlbumMoved('A/Elsewhere', null)
  check('the Edit panel\'s word about a folder the check doesn\'t list: nothing moves', S.libraryCareNow() === was, true)
  S.checkedAlbumMoved('A/One (2000)', 'A/One (2000) [CD]')
  check('...about one it lists: the row followed', S.libraryCareNow().check.found.failed[0].path, 'A/One (2000) [CD]')

  reset()
  const late = S.startAudioCheck([one])
  await settle()
  S.forgetLibraryCare()
  await answer('audio', answerOf('A/One (2000)', [song('1')]))
  await late
  check('a check from before a forget (a fresh page) draws nothing over it - its own latestOnly', [S.libraryCareNow().check, S.libraryCareNow().checkBehind], [null, false])
}

async function audioPage() {
  console.log('\nthe page: the fake FLAC check (3.0.10)')
  reset()
  S.forgetLibraryCare()
  const DUMMY = album('Portishead/Dummy (1994)', flacs(3))
  const THIRD = album('Portishead/Third (2008)', { ...flacs(4), edition: 'Deluxe edition' })
  const TAKK = album('Sigur Rós/Takk (2005)', flacs(2))
  const DONE = album('Air/Moon Safari (1998)', flacs(0, 10))
  const MP3S = album('Old Rips/Third rip', { audio_check: null })
  const LIB = [DUMMY, THIRD, TAKK, DONE, MP3S]
  const ALL = { shown: true, rescan: true, held: true, bulk: true, audio: true }
  const runRow = (kind) => classed('app-care-run').find((row) => row.props['aria-labelledby'] === `app-care-${kind}`)
  const runsTitle = () => words(find((node) => node.props?.id === 'app-care-runs')[0])
  const field = () => find((node) => node.type === 'input' && byClass('app-care-input')(node))[0]

  //? each part by its permission: the check is Look after the library's, the three Get runs Edit albums'
  libraryOf(LIB)
  const libraryOnly = mount(LibraryCare, { parts: { ...ALL, bulk: false }, live: true, backLabel: 'You', onBack() {} })
  libraryOnly.draw()
  check('Look after the library alone: the check and no Get run, under "Fake FLACs", the narrowing with it - and the page\'s line names it',
    [classed('app-care-run').map((row) => row.props['aria-labelledby']), runsTitle(), !!field(), words(classed('app-care-line')[0])],
    [['app-care-audio'], 'Fake FLACs', true, L.careLine({ rescan: true, bulk: false, audio: true })])
  libraryOnly.unmount()
  const editOnly = mount(LibraryCare, { parts: { ...ALL, rescan: false, held: false, audio: false }, live: true, backLabel: 'You', onBack() {} })
  editOnly.draw()
  check('Edit albums alone: the three Get runs and no check, the heading as it was',
    [classed('app-care-run').map((row) => row.props['aria-labelledby']), runsTitle(), /FLAC/.test(words(classed('app-care-line')[0]))],
    [['app-care-covers', 'app-care-disc', 'app-care-lyrics'], 'Covers, CD art and lyrics', false])
  editOnly.unmount()

  const edits = [], closes = []
  libraryOf(LIB, { stale: true })
  const one = mount(LibraryCare, { parts: ALL, live: true, backLabel: 'You', onBack() {}, editing: null, onEdit: (request, opener) => edits.push({ request, opener }), onCloseEdit: () => closes.push(true) })
  one.draw()
  check('both: the check the fourth run, after the three, under one heading', [classed('app-care-run').map((row) => row.props['aria-labelledby']), runsTitle(), words(classed('app-care-heading', runRow('audio'))[0])],
    [['app-care-covers', 'app-care-disc', 'app-care-lyrics', 'app-care-audio'], 'Covers, CD art, lyrics and fake FLACs', 'Fake FLACs'])
  check('the saved scan in hand: not offered yet', [classed('app-care-button', runRow('audio')).length, words(classed('app-care-note', runRow('audio'))[0])], [0, 'Checking the library…'])
  libraryOf(LIB)
  one.draw()
  check('the real scan in: the album folders holding a FLAC not checked yet, and what the run will do - it only reads',
    [words(classed('app-care-button', runRow('audio'))[0]), words(classed('app-care-note', runRow('audio'))[0]) === A.checkPlanWords(3, ''), /only reads the files/.test(words(classed('app-care-note', runRow('audio'))[0]))],
    ['Check for fake FLACs · 3', true, true])
  field().props.onInput({ currentTarget: { value: 'portishead' } })
  one.draw()
  check('...narrowed by the words typed, as the Get runs are', [words(classed('app-care-button', runRow('audio'))[0]), words(classed('app-care-note', runRow('audio'))[0]).startsWith('2 album folders with a FLAC not checked yet among the folders matching “portishead”.')],
    ['Check for fake FLACs · 2', true])
  field().props.onInput({ currentTarget: { value: '' } })
  libraryOf([DONE, MP3S])
  one.draw()
  check('nothing left to check: no button, and that said', [classed('app-care-button', runRow('audio')).length, words(classed('app-care-note', runRow('audio'))[0])], [0, 'Every album with FLACs has been checked in the whole library.'])
  libraryOf(LIB, { audioCheck: { available: false, missing: 'numpy, soundfile' } })
  one.draw()
  check('a server that can\'t check (the scan says so): no button, and a line saying so - the libraries it lacks for whoever runs deadwax',
    [classed('app-care-button', runRow('audio')).length, words(classed('app-care-note', runRow('audio'))[0])], [0, "This server can't check FLAC files. deadwax is running without numpy and soundfile - the image has both."])
  check('...the Get runs none the worse: each still says what it would act on', ['covers', 'disc', 'lyrics'].map((kind) => words(classed('app-care-note', runRow(kind))[0]) === L.planWords(kind, B.bulkTargets(kind, LIB).length, '')).concat(words(classed('app-care-button', runRow('disc'))[0])), [true, true, true, 'Get CD art · 5'])
  {
    const Access = require(path.join(OUT, 'app/access.js'))
    Access.noteAccess({ auth: 'on', user: 'ann', admin: false, permissions: ['request', 'library'] })
    one.draw()
    check('...for someone with Look after the library alone: that it can\'t, and who to tell - never the libraries',
      words(classed('app-care-note', runRow('audio'))[0]), "This server can't check FLAC files. Tell whoever runs deadwax.")
    Access.forgetAccess()
    one.draw()
  }

  libraryOf(LIB, { audioCheck: { available: true, missing: null } })
  one.draw()
  let told = one.redraws()
  classed('app-care-button', runRow('audio'))[0].props.onClick()
  await settle()
  check('pressed: the page told to draw again, the first album asked through the check\'s route - one a call', [one.redraws() > told, C.calls.map((c) => [c.route, c.path])], [true, [['audio', 'Portishead/Dummy (1994)']]])
  one.draw()
  check('...its button now Stop, as the other runs say it; its words empty while it runs',
    [words(classed('app-care-button', runRow('audio'))[0]), classed('app-care-button', runRow('audio'))[0].props.class.includes('is-running'), words(classed('app-care-result', runRow('audio'))[0])], ['Stop after this album · 1 of 3', true, ''])
  await answer('audio', answerOf('Portishead/Dummy (1994)', [lossySong('1'), lossySong('2'), song('3')], { looks_lossy: LOSSY_WORDS }))
  one.draw()
  check('one done: the next asked, Stop says the second - and nothing listed while it runs',
    [C.calls.map((c) => c.path), words(classed('app-care-button', runRow('audio'))[0]), classed('app-care-found').length], [['Portishead/Dummy (1994)', 'Portishead/Third (2008)'], 'Stop after this album · 2 of 3', 0])
  await answer('audio', answerOf('Portishead/Third (2008)', [edgeSong('1', 20.2), edgeSong('2', 20.6), song('3'), failedSong('4')]))
  one.draw()
  classed('app-care-button', runRow('audio'))[0].props.onClick()
  one.draw()
  check('Stop pressed on the last: "Stopping after", aria-disabled', [words(classed('app-care-button', runRow('audio'))[0]), classed('app-care-button', runRow('audio'))[0].props['aria-disabled']], ['Stopping after 3 of 3', 'true'])
  await answer('audio', new ApiError(500, 'the disk went away', 'x'))
  one.draw()
  check('ended: what it found in a sentence, kept on screen - a status the screen reader hears',
    [words(classed('app-care-result', runRow('audio'))[0]), classed('app-care-result', runRow('audio'))[0].props.role],
    ["Checked 2 albums: 1 looks lossy, 1 borderline. 2 couldn't be checked - run it again to try them again.", 'status'])
  const found = () => classed('app-care-found', runRow('audio')).map((group) => [words(classed('app-care-found-title', group)[0]), classed('app-care-found-row', group).map((row) => classed('app-care-held-name', row).concat(classed('app-care-held-path', row)).map(words))])
  check('...and under it the albums, flagged first, each with its line of evidence - the server\'s words where it has them',
    found(),
    [['Flagged · 1', [['Portishead - Dummy', LOSSY_WORDS]]],
      ['Borderline · 1', [['Portishead - Third · Deluxe edition', '2 of the 3 songs checked cut off at 20.2–20.6 kHz, as the best lossy files do - and plenty of real masters.']]],
      ["Couldn't be checked · 2", [['Portishead - Third · Deluxe edition', "Couldn't be checked: it couldn't be read just now."], ['Sigur Rós - Takk', "Couldn't check this album. (the disk went away)"]]]])
  check('...each list named by its heading', classed('app-care-found', runRow('audio')).map((group) => find((node) => node.type === 'ul', group)[0].props['aria-labelledby']),
    ['app-care-found-flagged', 'app-care-found-borderline', 'app-care-found-failed'])
  check('...the library told once (Needs a look reads the new flags)', C.announced, 1)
  check('a check that measured, ended: its button held back - never drawn again over the albums it just checked - the library read again at once; the Get runs not held with it',
    [classed('app-care-button', runRow('audio')).length, words(classed('app-care-note', runRow('audio'))[0]), C.reloads.map((r) => r.force), words(classed('app-care-button', runRow('disc'))[0])], [0, 'Checking the library…', [false], 'Get CD art · 5'])
  one.draw()
  check('...read once for it, however often the page draws meanwhile', C.reloads.length, 1)
  //? as the server would list them now: Dummy checked and flagged; Third's failed song and Takk still unchecked
  const AFTER = [{ ...DUMMY, ...flacs(0, 3) }, { ...THIRD, ...flacs(1, 4) }, TAKK, DONE, MP3S]
  libraryOf(AFTER, { loading: true })
  C.reloads[0].resolve(AFTER)
  await settle()
  one.draw()
  check('...that read answered while a newer one is still out: still held', classed('app-care-button', runRow('audio')).length, 0)
  libraryOf(AFTER)
  one.draw()
  check('...answered, nothing newer out: offered again over what is left - the albums that couldn\'t be checked, which the count never promised to clear',
    [words(classed('app-care-button', runRow('audio'))[0]), S.libraryCareNow().checkBehind, C.reloads.length, C.calls.length], ['Check for fake FLACs · 2', false, 1, 3])
  check('...what the last one found still there under it', found().map((group) => group[0]), ['Flagged · 1', 'Borderline · 1', "Couldn't be checked · 2"])

  //? a row opens its album in the Edit panel, as a Needs a look row does
  const rows = () => classed('app-care-found-row', runRow('audio'))
  const press = (row) => row.props.onClick({ currentTarget: { tag: words(classed('app-care-held-name', row)[0]) } })
  press(rows()[0])
  check('a row pressed: the Edit panel asked for its FOLDER, the library read again under it, the row what focus goes back to - no queue',
    edits.map((edit) => [edit.request.folder, edit.request.reread, typeof edit.request.onChange, edit.request.queue, edit.opener]),
    [['Portishead/Dummy (1994)', true, 'function', undefined, { tag: 'Portishead - Dummy' }]])
  one.draw({ editing: 'Portishead/Dummy (1994)' })
  check('...the row the panel has open: Explorer\'s selection and aria-current - only it',
    rows().map((row) => [row.props.class.includes('is-current'), row.props['aria-current'] ?? null]), [[true, 'true'], [false, null], [false, null], [false, null]])
  told = one.redraws()
  edits[0].request.onChange({ from: 'Portishead/Dummy (1994)', album: { ...DUMMY, path: 'Portishead/Dummy (1994) [CD]' }, deleted: false, wrote: true })
  check('the panel renamed its folder (a release applied): the page told to draw again', one.redraws() > told, true)
  one.draw()
  check('...the row still the one open - the panel goes on naming the folder it was asked for', rows()[0].props['aria-current'], 'true')
  press(rows()[0])
  check('the open row pressed again: the panel closed, as Edit pressed again closes it - nothing new asked', [closes.length, edits.length], [1, 1])
  one.draw({ editing: null })
  press(rows()[1])
  press(rows()[0])
  check('...another row, then the renamed one again: each asked for by the folder it has NOW', edits.slice(1).map((edit) => edit.request.folder), ['Portishead/Third (2008)', 'Portishead/Dummy (1994) [CD]'])
  one.draw({ editing: 'Portishead/Dummy (1994) [CD]' })
  edits.at(-1).request.onChange({ from: 'Portishead/Dummy (1994) [CD]', album: null, deleted: true, wrote: true })
  one.draw()
  check('the panel deleted it: the row stays, saying so - still the open one while the panel shows it',
    [words(classed('app-care-found-mark', rows()[0])[0]), rows()[0].props.class.includes('is-done'), rows()[0].props['aria-current'], rows()[0].props['aria-disabled'] ?? null], ['Deleted', true, 'true', null])
  one.draw({ editing: null })
  press(rows()[0])
  check('...the panel closed: aria-disabled, and a press opens nothing', [rows()[0].props['aria-disabled'], edits.length], ['true', 3])
  check('...both rows of an album under two groups are the open one', (one.draw({ editing: 'Portishead/Third (2008)' }), rows().map((row) => row.props['aria-current'] ?? null)), [null, 'true', 'true', null])
  one.draw({ editing: null })

  //? the page gone (the sidebar's Log, Back) and drawn again: what the check found still there
  one.unmount()
  libraryOf(AFTER)
  const again = mount(LibraryCare, { parts: ALL, live: true, backLabel: 'You', onBack() {} })
  again.draw()
  check('the page left and come back to: the sentence and the lists still there',
    [words(classed('app-care-result', runRow('audio'))[0]).startsWith('Checked 2 albums: 1 looks lossy'), found().map((group) => group[0])], [true, ['Flagged · 1', 'Borderline · 1', "Couldn't be checked · 2"]])
  check('...a row pressed with no panel to open (a page handed none): nothing, and no throw', (press(rows()[1]), edits.length), 3)

  //? a check that ended while no page drew it: a page drawn after begins every read of its own after it
  classed('app-care-button', runRow('audio'))[0].props.onClick()
  await settle()
  again.unmount()
  await answer('audio', answerOf('Portishead/Third (2008)', [keptSong('1'), keptSong('2'), keptSong('3'), song('4')]))
  await answer('audio', new ApiError(503, "deadwax is running without soundfile, so it can't check what a file's sound holds", 'x'))
  check('a check that measured, ended while the page was away: behind', S.libraryCareNow().checkBehind, true)
  C.reloads.length = 0
  const back = mount(LibraryCare, { parts: ALL, live: true, backLabel: 'You', onBack() {} })
  back.draw()
  check('...a page drawn after it: nothing held, no read asked for it - and what ended it said, the server\'s words',
    [S.libraryCareNow().checkBehind, C.reloads.length, words(classed('app-care-result', runRow('audio'))[0]), classed('app-care-found', runRow('audio')).length],
    [false, 0, "Checked 1 album: nothing found. deadwax is running without soundfile, so it can't check what a file's sound holds. Stopped at 1 of 2.", 0])

  //? the check's button gone with focus on it (it measured: held back): focus to what it said
  S.forgetLibraryCare()
  reset()
  libraryOf([DUMMY])
  back.draw()
  const wordsElement = { focused: false, focus() { this.focused = true } }
  const buttonElement = { isConnected: true }
  let body = { tag: 'button' }
  globalThis.document = { get activeElement() { return body }, body: { tag: 'body' } }
  const startButton = classed('app-care-button', runRow('audio'))[0]
  startButton.props.ref(buttonElement)
  classed('app-care-result', runRow('audio'))[0].props.ref(wordsElement)
  startButton.props.onFocus()
  startButton.props.onClick()
  await settle()
  back.draw()
  await answer('audio', answerOf('Portishead/Dummy (1994)', [song('1'), song('2'), song('3')]))
  classed('app-care-button', runRow('audio'))[0]?.props.onBlur({ currentTarget: buttonElement })
  buttonElement.isConnected = false
  classed('app-care-button', runRow('audio'))[0]?.props.ref(null)
  body = globalThis.document.body
  back.draw()
  check('the check ended, its button gone with focus on it: focus handed to what it said - never to the page', [classed('app-care-button', runRow('audio')).length, wordsElement.focused], [0, true])
  delete globalThis.document
  back.unmount()
  S.forgetLibraryCare()
}

//? a check waiting on an answer that never comes would let Node exit quietly, as if everything passed
let finished = false
process.on('exit', (code) => {
  if (!finished && code === 0) {
    console.log('\nFAIL  the sim ended before its last check - something it waited for never came')
    process.exitCode = 1
  }
})

runs()
  .then(pageWords)
  .then(audioRules)
  .then(store)
  .then(audioStore)
  .then(page)
  .then(audioPage)
  .then(retime)
  .then(picker)
  .then(() => {
    finished = true
    console.log(failures ? `\n${failures} FAILED` : '\nall passed')
    process.exit(failures ? 1 : 0)
  })
  .catch((error) => {
    console.error(error)
    process.exit(1)
  })

/**
 * Find another copy in the web app (F4b): the pure rules in lib/replaceCopy.ts, and what draws them - the
 * button (app/FindAnother.tsx) and its lookup (app/useFindAnother.ts, app/pressingLists.ts anotherGet), Sources
 * in its replace mode (app/Sources.tsx, app/SourceCard.tsx, hooks/useCandidateSearch.ts), the one confirmation
 * (app/ReplaceConfirm.tsx), and a replace's row in Requests (lib/requestsView.ts, app/JobCard.tsx,
 * hooks/useDownloadJobs.ts) - compiled with the repo's TypeScript and rendered by a small stand-in for Preact
 * into plain objects, as the other sims are.
 *
 * What it pins:
 *
 *  - WHO IS OFFERED IT: only someone with BOTH Get albums and Look after the library, only for an album with
 *    one of the audio check's three issues OUTSTANDING, never where the server can't check FLACs; "Apply a
 *    release first." in the button's place with no release id or no release-group id. The button is a real
 *    button named for its album, says "Finding…" (and takes no second press) while its pressing is looked
 *    up, and says after it why a press opened nothing. In Needs a look and Library care it is drawn AFTER
 *    the row's own button inside the row's list item (never inside that button); in the Edit panel on the
 *    first of the check's issues, focus going back to what opened the panel.
 *  - THE LOOKUP: the album's OWN pressing among its group's (never the usual one), the folder it would
 *    replace on the request; nothing on a guess - not from a list MusicBrainz broke off, not when the
 *    pressing isn't there; one lookup at a time, and one let go opens nothing.
 *  - SOURCES IN THIS MODE: the Find carries `replaces`; the head says "Find another copy", that only FLAC
 *    copies are shown, and the server's own sentence when it doesn't know the source; the album held is no
 *    bar; nothing is picked for you whatever the settings; a peer left out is last under every sort, never
 *    the best match, says why in the server's words, and its Get does nothing; a Get asks first, and only
 *    "Get and replace" asks for the download - with the folder as the SERVER spelled it, never a left-out
 *    peer among the runners-up, and nothing at all when the server's answer named no folder. An ordinary
 *    Get is as it was.
 *  - THE CONFIRMATION: its words (which album, what it is now, what takes its place and on what condition,
 *    what is kept, what a failure does, no undo); Cancel first and focused, "Get and replace" the other;
 *    the album's files read as it opens without being waited for ("FLAC · 412 MB", then "FLAC 24/96");
 *    Escape cancels and goes no further; never window.confirm().
 *  - REQUESTS: where each state goes and what it says, in the server's words; the answers only as the
 *    server lists them ("Replace anyway" asking first IN the card, "Try again", "Try another source",
 *    "Keep what I have", "Finish replacing"); no cancel, no ordinary next source, and "Same source again"
 *    only where the check didn't refuse the copy; a refused copy's notice as a sentence; one solid button
 *    on the screen; "Clear done" and the badge leaving a waiting replace alone; answering needs Look after
 *    the library (and another source Get albums too); the hook posting the answer, saying so on the button
 *    until the row shows it, and a refusal in the server's words on the row.
 *  - ERRORS: the server's own sentences for a refusal come through lib/errorWords.ts as written.
 *  - THE REVIEW'S (each drawn or called, none read from the source): a replace that failed or was cancelled
 *    still says what it is for (M1); the question can't be skipped - a card's Get follows the SEARCH's mode,
 *    the hook's download() asks for nothing without the folder the question named, and "Get and replace"
 *    sends nothing for another folder than the search's (L1); a superseded lookup leaves no button saying
 *    "Finding…" (L2); "Same source again" on a replace's row needs Look after the library (L3); an answer
 *    withheld for want of Get albums says so (L4); focus after Cancel is the Get's, taken from its tap
 *    (L6); "Get and replace" that asked for nothing says so (L7).
 *
 *  - AN ANSWER NAMES THE COPY IT WAS PRESSED OVER (the apps' review, after 3.0.17): every answer carries the row's state
 *    and peer as its card showed them (the request's body, read from the real api/download.ts); the card's
 *    question closes when the row's peer changes under it though the state and answers are the same, and
 *    never comes back; its yes sends what the question was opened over; the hook sends what the card gave
 *    it, never the newest poll's; and the server's 409 for a row that changed is the row's problem line,
 *    the jobs asked for again at once.
 *
 * THE FIXTURES are the server's own: every code and sentence here is one src/replace_copy.py, src/poller.py
 * or src/audio_check.py makes (review - the first ones were invented, and a row was pinned to words no
 * server sends).
 *
 * A script for the same reason as the other sims: there is no JS test runner here.
 *
 * Run it with:  node ui/test/replace.sim.cjs   (TMPDIR somewhere writable inside a sandbox)
 */

const { execFileSync } = require('child_process')
const fs = require('fs'), os = require('os'), path = require('path')

const UI = path.resolve(__dirname, '..')
const SRC = path.join(UI, 'src')
const OUT = fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-replace-'))

execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
  'src/lib/replaceCopy.ts', 'src/lib/requestsView.ts', 'src/lib/downloadOverlay.ts', 'src/lib/candidates.ts', 'src/lib/errorWords.ts',
  'src/app/Sources.tsx', 'src/app/JobCard.tsx', 'src/app/FindAnother.tsx', 'src/app/useFindAnother.ts', 'src/app/pressingLists.ts',
  'src/hooks/useDownloadJobs.ts',
  '--rootDir', 'src', '--outDir', OUT,
  '--module', 'commonjs', '--target', 'es2022', '--skipLibCheck', '--moduleResolution', 'node',
  '--lib', 'es2022,dom,dom.iterable', '--jsx', 'react-jsx', '--jsxImportSource', 'preact',
], { cwd: UI, stdio: 'inherit' })

//? JSX as plain objects, and hooks with a cursor, as Preact's are - the stand-in sources.sim.cjs uses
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
exports.useCallback = (f, deps) => { const s = slot(() => ({})); if (changed(s.deps, deps)) { s.v = f; s.deps = deps } return s.v }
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

/* ===== deadwax, faked: each answer is what the test says next ===== */

//? ...but the real api/download.ts is kept beside its fake, to see the request an answer really makes
fs.copyFileSync(path.join(OUT, 'api/download.js'), path.join(OUT, 'api/download.real.js'))
fs.writeFileSync(path.join(OUT, 'api/download.js'), `
exports.findCandidates = (body, signal) => globalThis.__replace.find(body, signal)
exports.listJobs = () => globalThis.__replace.list()
exports.answerReplacement = (jobId, answer, seen) => globalThis.__replace.answer(jobId, answer, seen)
exports.enqueue = () => new Promise(() => {})
`)
fs.writeFileSync(path.join(OUT, 'lib/downloadRequests.js'), `
exports.requestDownload = (body) => globalThis.__replace.request(body)
exports.joinDownload = () => Promise.resolve(true)
exports.onDownloadsChanged = () => () => {}
`)
fs.writeFileSync(path.join(OUT, 'app/useGetSettings.js'), `
exports.useGetSettings = () => ({ settings: globalThis.__replace.settings, canSave: true, problem: null })
exports.getSettingsNow = () => globalThis.__replace.settings
exports.formatPreferenceNow = () => 'prefer_lossless'
exports.askGetSettings = () => Promise.resolve()
`)
fs.writeFileSync(path.join(OUT, 'app/useSheet.js'), `
exports.useSheet = (options) => { globalThis.__replace.sheet = options }
exports.takeOpener = (event) => { const target = event.currentTarget ?? null; target?.focus?.(); return target }
`)
fs.writeFileSync(path.join(OUT, 'api/me.js'), `exports.addToMyLibrary = () => new Promise(() => {})\n`)
fs.writeFileSync(path.join(OUT, 'api/library.js'), `exports.trackDetails = (album) => globalThis.__replace.tracks(album)\n`)
fs.writeFileSync(path.join(OUT, 'api/musicbrainz.js'), `exports.getReleaseGroup = (id, signal) => globalThis.__replace.group(id, signal)\n`)
fs.writeFileSync(path.join(OUT, 'player/icons.js'),
  `exports.ChevronDownIcon = function ChevronDownIcon() { return null }\nexports.CloseIcon = function CloseIcon() { return null }\nexports.PlayIcon = function PlayIcon() { return null }\n`)

function deferred() {
  const d = {}
  d.promise = new Promise((yes, no) => { d.resolve = yes; d.reject = no })
  return d
}

const finds = []
const requested = []
const answers = []
const trackAsks = []
const groupAsks = []
globalThis.__replace = {
  settings: { get_mode: 'sources', quality_floor: 'any', format_preference: 'prefer_lossless' },
  sheet: null,
  find(body, signal) { const d = deferred(); finds.push({ body, signal, ...d }); return d.promise },
  request(body) { requested.push(body); return Promise.resolve({ status: 'queued', queued: body.files.length, job_id: requested.length }) },
  jobs: [],
  listed: 0,
  list() { this.listed++; return Promise.resolve({ jobs: this.jobs, tracking_enabled: true }) },
  answer(jobId, answer, seen) { const d = deferred(); answers.push({ jobId, answer, seen, ...d }); return d.promise },
  tracks(album) { const d = deferred(); trackAsks.push({ album, ...d }); return d.promise },
  group(id, signal) { const d = deferred(); groupAsks.push({ id, signal, ...d }); return d.promise },
}

//? a page's storage and a window.confirm() that counts (the app must never call it), and the least of a
//? document the confirmation and the sheet reach for: its key listeners kept, so a key can be sent to them
const stored = new Map()
globalThis.localStorage = { getItem: (key) => (stored.has(key) ? stored.get(key) : null), setItem: (key, value) => stored.set(key, String(value)), removeItem: (key) => stored.delete(key) }
const confirms = []
globalThis.window = { confirm: (words) => { confirms.push(words); return true } }
globalThis.HTMLElement = class HTMLElement {}
const keyListeners = new Set()
globalThis.document = {
  activeElement: null,
  addEventListener: (type, listener) => { if (type === 'keydown') keyListeners.add(listener) },
  removeEventListener: (type, listener) => { if (type === 'keydown') keyListeners.delete(listener) },
}
globalThis.console.error = () => {}

let failures = 0
function check(label, actual, expected) {
  const ok = JSON.stringify(actual) === JSON.stringify(expected)
  if (!ok) failures++
  console.log(`  ${ok ? 'PASS' : 'FAIL'}  ${label}: ${JSON.stringify(actual)}` +
              (ok ? '' : `  (expected ${JSON.stringify(expected)})`))
}

const hooks = require(path.join(OUT, 'node_modules/preact/hooks.js'))
const R = require(path.join(OUT, 'lib/replaceCopy.js'))
const V = require(path.join(OUT, 'lib/requestsView.js'))
const O = require(path.join(OUT, 'lib/downloadOverlay.js'))
const C = require(path.join(OUT, 'lib/candidates.js'))
const E = require(path.join(OUT, 'lib/errorWords.js'))
const { ApiError } = require(path.join(OUT, 'api/http.js'))
const Access = require(path.join(OUT, 'app/access.js'))
const { Sources } = require(path.join(OUT, 'app/Sources.js'))
const { SourceCard } = require(path.join(OUT, 'app/SourceCard.js'))
const { StoreState } = require(path.join(OUT, 'app/StoreState.js'))
const { ReplaceConfirm } = require(path.join(OUT, 'app/ReplaceConfirm.js'))
const { FindAnotherButton } = require(path.join(OUT, 'app/FindAnother.js'))
const { useFindAnother } = require(path.join(OUT, 'app/useFindAnother.js'))
const Lists = require(path.join(OUT, 'app/pressingLists.js'))
const Cards = require(path.join(OUT, 'app/JobCard.js'))
const { useDownloadJobs } = require(path.join(OUT, 'hooks/useDownloadJobs.js'))
const { useCandidateSearch } = require(path.join(OUT, 'hooks/useCandidateSearch.js'))
const Permissions = require(path.join(OUT, 'lib/permissions.js'))

/** Render a tree all the way down: every component called, each with hooks of its own. */
function deep(node) {
  if (Array.isArray(node)) return node.map(deep)
  if (!node || typeof node !== 'object') return node
  if (typeof node.type === 'function') return deep(hooks.root(node.type)(node.props))
  const children = node.props.children
  return children === undefined ? node : { ...node, props: { ...node.props, children: deep(children) } }
}
function find(test, within) {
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
function text(node) {
  if (node === null || node === undefined || node === false || node === true) return ''
  if (typeof node === 'string' || typeof node === 'number') return String(node)
  if (Array.isArray(node)) return node.map(text).join('')
  if (typeof node.type !== 'string' && node.type !== 'fragment') return ''  // a component, not drawn here
  return text(node.props?.children)
}
const byClass = (name) => (node) => typeof node.props?.class === 'string' && node.props.class.split(' ').includes(name)
const settle = () => new Promise((resolve) => setImmediate(() => setImmediate(resolve)))
const read = (file) => fs.readFileSync(path.join(SRC, file), 'utf8')

const BOTH = new Set(['request', 'library'])
const MB = 1024 * 1024
const REL = '11111111-1111-4111-8111-111111111111'
const RG = '22222222-2222-4222-8222-222222222222'
const ALBUM = {
  path: 'Air/Moon Safari (1998)', artist: 'Air', album: 'Moon Safari', release_mbid: REL, release_group_mbid: RG,
  track_count: 10, formats: ['flac'], total_size: 412 * MB, metadata_issues: ['looks_lossy'], metadata_ignored: [],
}

async function main() {
  /* ========================================================================== */
  console.log('\nwho is offered Find another copy')
  {
    check('both permissions and one of the check\'s issues outstanding: the button', R.offerFor(ALBUM, ['no_cover', 'looks_lossy'], BOTH), 'button')
    check('each of the three issues, and no other',
      ['looks_lossy', 'padded_24bit', 'looks_upsampled', 'no_cover', 'not_in_navidrome'].map((code) => R.offerFor(ALBUM, [code], BOTH)), ['button', 'button', 'button', null, null])
    check('none outstanding (every one marked fine): nothing', R.offerFor(ALBUM, [], BOTH), null)
    check('Get albums alone, Look after the library alone, Edit albums: nothing - it starts a download AND ends in a delete',
      [['request'], ['library'], ['edit', 'library'], ['request', 'edit'], []].map((list) => R.offerFor(ALBUM, ['looks_lossy'], new Set(list))), [null, null, null, null, null])
    check('no release id, or no release-group id (blank counts): "Apply a release first." in the button\'s place',
      [{ ...ALBUM, release_mbid: '' }, { ...ALBUM, release_mbid: null }, { ...ALBUM, release_group_mbid: undefined }, { ...ALBUM, release_group_mbid: '  ' }]
        .map((album) => R.offerFor(album, ['looks_lossy'], BOTH)), ['apply', 'apply', 'apply', 'apply'])
    check('...and its words', R.APPLY_FIRST, 'Apply a release first.')
    check('a server that can\'t check FLACs: never offered, button or words', [R.offerFor(ALBUM, ['looks_lossy'], BOTH, false), R.offerFor({ ...ALBUM, release_mbid: '' }, ['looks_lossy'], BOTH, false)], [null, null])
    check('the button, and its name for VoiceOver', [R.FIND_ANOTHER, R.findAnotherLabel('Air - Moon Safari'), R.findAnotherLabel('  ')],
      ['Find another copy', 'Find another copy of Air - Moon Safari', 'Find another copy'])
  }

  /* ========================================================================== */
  console.log('\nthe button, as each place draws it')
  {
    const pressed = []
    const idle = { finding: null, problem: null, find: (album, opener) => pressed.push([album.path, opener]), stop() {} }
    const draw = (more = {}) => FindAnotherButton({ album: ALBUM, outstanding: ['looks_lossy'], permissions: BOTH, checks: true, another: idle, name: 'Air - Moon Safari', ...more })
    const buttons = (tree) => find((node) => node.type === 'button', tree)
    let tree = draw()
    check('a real button, named for its album, in the text-button look - never the solid purple',
      buttons(tree).map((node) => [node.props.type, text(node), node.props['aria-label'], node.props.class, node.props['aria-disabled']]),
      [['button', 'Find another copy', 'Find another copy of Air - Moon Safari', 'app-text-button app-find-another-button', false]])
    const own = { tag: 'its own button' }
    buttons(tree)[0].props.onClick({ currentTarget: own })
    check('pressed: the lookup asked for the album, the button itself what focus comes back to', pressed, [['Air/Moon Safari (1998)', own]])
    const panelOpener = { tag: 'what opened the panel' }
    buttons(draw({ opener: () => panelOpener }))[0].props.onClick({ currentTarget: own })
    check('...or what its place says instead (the Edit panel: what opened the panel)', pressed[1], ['Air/Moon Safari (1998)', panelOpener])
    tree = draw({ another: { ...idle, finding: ALBUM.path } })
    buttons(tree)[0].props.onClick({ currentTarget: own })
    check('while its pressing is looked up: "Finding…", aria-disabled, and a second press asks nothing', [text(buttons(tree)[0]), buttons(tree)[0].props['aria-disabled'], pressed.length], ['Finding…', true, 2])
    check('...another album\'s lookup leaves this one as it was', text(buttons(draw({ another: { ...idle, finding: 'Other/Album' } }))[0]), 'Find another copy')
    tree = draw({ another: { ...idle, problem: { path: ALBUM.path, text: R.NOT_FOUND } } })
    check('a press that opened nothing: why, after the button, as a status', find(byClass('app-find-another-problem'), tree).map((node) => [text(node), node.props.role]),
      [["deadwax couldn't find this pressing on MusicBrainz. Apply a release again, then try.", 'status']])
    check('...only on the album it was about', find(byClass('app-find-another-problem'), draw({ another: { ...idle, problem: { path: 'Other/Album', text: 'x' } } })).length, 0)
    tree = draw({ album: { ...ALBUM, release_group_mbid: '' } })
    check('no release-group id: the words, and no button', [buttons(tree).length, find(byClass('app-find-another-apply'), tree).map(text)], [0, ['Apply a release first.']])
    check('nothing at all without both permissions, without the issue, without the lookup, or where FLACs can\'t be checked',
      [draw({ permissions: new Set(['library']) }), draw({ outstanding: ['no_cover'] }), draw({ another: undefined }), draw({ checks: false })], [null, null, null, null])
    check('where it sits is its place\'s: the wrapper named as told', [draw().props.class, draw({ wrap: 'app-find-another app-queue-another' }).props.class], ['app-find-another', 'app-find-another app-queue-another'])

    //? the three places, read from the source (each page is too wide to draw here; needslook.sim and care.sim draw them whole)
    const queue = read('app/NeedsALook.tsx')
    const row = queue.slice(queue.indexOf('<li key={row.key}>'), queue.indexOf('</li>', queue.indexOf('<li key={row.key}>')))
    check('Needs a look: after the row\'s own button, inside its list item - never inside the button, never on a marked or held row',
      [row.indexOf('<FindAnotherButton') > row.indexOf('</button>'), (row.match(/<button\b/g) ?? []).length, /\{!mark && !ending && \(\s*<FindAnotherButton/.test(row),
        /outstanding=\{outstandingIssues\(album\)\}/.test(row), /checks=\{library\.audioCheck\?\.available !== false\}/.test(row)],
      [true, 1, true, true, true])
    const care = read('app/LibraryCare.tsx')
    const found = care.slice(care.indexOf('<li key={`${index}:${row.path}`}>'), care.indexOf('</li>', care.indexOf('<li key={`${index}:${row.path}`}>')))
    check('Library care\'s Fake FLACs list: after the found row\'s button, by the album as the scan in hand has it - none for one deleted or gone',
      [found.indexOf('<FindAnotherButton') > found.indexOf('</button>'), (found.match(/<button\b/g) ?? []).length, /\{!row\.deleted && scanned\(row\.path\) && \(\s*<FindAnotherButton/.test(found),
        /outstanding=\{outstandingIssues\(scanned\(row\.path\)!\)\}/.test(found)],
      [true, 1, true, true])
    const panel = read('app/EditPanel.tsx')
    const editor = read('components/MetadataEditor.tsx')
    check('the Edit panel: on the first of the check\'s issues still outstanding, focus going back to what opened the panel',
      [/findAnother=\{another \? \(code, outstanding\) => code === outstanding\.find\(isAudioIssue\) && \(\s*<FindAnotherButton/.test(panel), /opener=\{\(\) => opener\?\.current \?\? null\}/.test(panel),
        /\{findAnother\?\.\(code, issues\)\}/.test(editor), editor.indexOf('{findAnother?.(code, issues)}') < editor.indexOf('markedFine.length > 0 && (')],
      [true, true, true, true])
    const app = read('app/App.tsx')
    check('one lookup for the app, handed to all three, let go as what is in front changes',
      [(app.match(/useFindAnother\(/g) ?? []).length, (app.match(/another=\{another\}/g) ?? []).length, /useEffect\(\(\) => \(\) => another\.stop\(\), \[anotherFront\]\)/.test(app)], [1, 3, true])
    //? seen in the browser, not by a sim: the pages are memoised, so a page drawn before the press kept its
    //? button as it was ("Find another copy", never "Finding…") until the memo was keyed on the lookup too
    check('the pages are drawn again as the lookup starts, ends or has something to say - and only then',
      [/artistRefreshes, hasSongs, another\],\s*\)/.test(app), /return useMemo\(\(\) => \(\{ finding, problem, find, stop \}\), \[finding, problem, find, stop\]\)/.test(read('app/useFindAnother.ts'))], [true, true])
  }

  /* ========================================================================== */
  console.log('\nthe lookup: the album\'s own pressing, never a guess')
  {
    const pressing = (id, more = {}) => ({
      id, title: 'Moon Safari', date: '1998-01-16', country: 'FR', 'artist-credit': [{ name: 'Air', artist: { id: 'air', name: 'Air' } }],
      'release-group': { id: RG, title: 'Moon Safari', 'first-release-date': '1998-01-16', 'primary-type': 'Album' },
      media: [{ position: 1, format: 'CD', tracks: [{ position: 1, number: '1', title: 'La femme d\'argent', length: 427000 }] }], ...more,
    })
    const LIST = { id: RG, releases: [pressing('99999999-9999-4999-8999-999999999999', { country: 'US', date: '1998-02-10' }), pressing(REL)], problem: null }
    const got = Lists.anotherGet(ALBUM, LIST)
    check('the release the folder is tagged with, among its group\'s - not the first, not the usual one', [got?.release.release_mbid, got?.release.release_group_mbid, got?.release.album, got?.release.artist],
      [REL, RG, 'Moon Safari', 'Air'])
    check('...with the folder it would replace, as the scan had it', got?.replaces, { path: 'Air/Moon Safari (1998)', album: 'Moon Safari', artist: 'Air', songs: 10, formats: ['flac'], total_size: 412 * MB })
    check('...and the sheet\'s subtitle: the album and that pressing', got?.subtitle, 'Moon Safari · CD · 1998 · FR')
    check('the pressing not among them, a list broken off, no list, no group id: nothing to search for',
      [Lists.anotherGet({ ...ALBUM, release_mbid: 'gone' }, LIST), Lists.anotherGet(ALBUM, { ...LIST, problem: 'MusicBrainz stopped answering' }), Lists.anotherGet(ALBUM, null), Lists.anotherGet({ ...ALBUM, release_group_mbid: '' }, LIST)],
      [null, null, null, null])

    const opened = []
    const hook = hooks.root(() => useFindAnother((request, opener) => opened.push([request, opener])))
    const draw = () => { const state = hook(); hook.commit(); return hook() || state }
    const opener = { tag: 'button' }
    draw().find(ALBUM, opener)
    check('pressed: MusicBrainz asked for the album\'s group, and the button says so', [groupAsks.map((ask) => ask.id), draw().finding, opened.length], [[RG], ALBUM.path, 0])
    draw().find(ALBUM, opener)
    check('...pressed again meanwhile: the same lookup still', groupAsks.length, 1)
    groupAsks[0].resolve(LIST)
    await settle()
    check('the answer: Sources opened on it, in its replace mode, focus to come back to the button', [opened.length, opened[0]?.[0].replaces?.path, opened[0]?.[0].release.release_mbid, opened[0]?.[1] === opener, draw().finding, draw().problem],
      [1, ALBUM.path, REL, true, null, null])
    draw().find(ALBUM, opener)
    await settle()
    check('pressed again later: the session\'s kept list, MusicBrainz asked nothing', [groupAsks.length, opened.length], [1, 2])

    const OTHER = { ...ALBUM, path: 'Air/Talkie Walkie (2004)', release_group_mbid: '33333333-3333-4333-8333-333333333333' }
    draw().find(OTHER, opener)
    groupAsks[1].resolve({ id: OTHER.release_group_mbid, releases: [pressing(REL)], problem: 'MusicBrainz stopped answering part way' })
    await settle()
    check('a list MusicBrainz broke off: nothing opened, said on that album, and not kept', [opened.length, draw().problem, Lists.kept(OTHER.release_group_mbid)],
      [2, { path: OTHER.path, text: "MusicBrainz didn't give all of this album's pressings. Try again in a minute." }, null])
    draw().find(OTHER, opener)
    check('...the next press clears it and asks again', [draw().problem, groupAsks.length, draw().finding], [null, 3, OTHER.path])
    groupAsks[2].resolve({ id: OTHER.release_group_mbid, releases: [pressing('99999999-9999-4999-8999-999999999999')], problem: null })
    await settle()
    check('the pressing not among its album\'s: nothing opened, and why', [opened.length, draw().problem?.text], [2, R.NOT_FOUND])
    Access.noteAccess({ auth: 'on', user: 'ethan', admin: false, permissions: ['request', 'library'] })
    const THIRD = { ...ALBUM, path: 'Air/10 000 Hz Legend (2001)', release_group_mbid: '44444444-4444-4444-8444-444444444444' }
    draw().find(THIRD, opener)
    groupAsks[3].reject(new TypeError('Failed to fetch'))
    await settle()
    check('MusicBrainz not reached: in a listener\'s words, never the error\'s own', [draw().problem?.path, /Failed to fetch/.test(draw().problem?.text ?? ''), (draw().problem?.text ?? '').length > 0, draw().finding], [THIRD.path, false, true, null])
    Access.forgetAccess()
    draw().find(THIRD, opener)
    draw().stop()
    groupAsks[4].resolve({ id: THIRD.release_group_mbid, releases: [pressing(REL)], problem: null })
    await settle()
    check('a lookup let go (the page that asked stopped showing): its answer opens nothing, and its fetch was called off', [opened.length, draw().finding, groupAsks[4].signal.aborted], [2, null, true])

    //? (review, L2) a lookup superseded by another album's press returns without a word - so the press clears it
    const FOURTH = { ...ALBUM, path: 'Air/Pocket Symphony (2007)', release_group_mbid: '55555555-5555-4555-8555-555555555555' }
    draw().find(FOURTH, opener)
    check('(a lookup under way)', [draw().finding, groupAsks.length], [FOURTH.path, 6])
    draw().find(ALBUM, opener)
    await settle()
    check('another album pressed meanwhile, its pressings already kept: Sources opens on it - and the first album\'s button no longer says "Finding…"', [opened.length, opened.at(-1)?.[0].replaces?.path, draw().finding], [3, ALBUM.path, null])
    groupAsks[5].resolve({ id: FOURTH.release_group_mbid, releases: [pressing(REL)], problem: null })
    await settle()
    check('...the superseded answer opens nothing', [opened.length, draw().finding], [3, null])
    draw().find(FOURTH, opener)
    check('...and that album\'s button takes a press again', [groupAsks.length, draw().finding], [7, FOURTH.path])
    draw().stop()
  }

  /* ========================================================================== */
  console.log('\nSources in this mode: the words, and who is left out')
  const source = (username, fields = {}) => ({
    username, directory: `share\\${username}\\Moon Safari`, directory_name: `Air - Moon Safari [${username}]`, score: 0.9,
    signals: { title_match: 1, track_count: 1, duration_match: 1, edition: 0.5, format: 1, peer: 0.2 },
    matched_tracks: 10, expected_tracks: 10, audio_file_count: 10, detected_edition_tags: [], formats: ['flac'],
    upload_speed: MB, queue_length: 0, has_free_slot: true, total_size: 342 * MB, bitrates: [], bit_depths: [16], sample_rates: [44100],
    variable_bitrate: false, missing_tracks: [], missing_count: 0, files: [{ filename: `share\\${username}\\Moon Safari\\01.flac`, size: 1 }],
    ...fields,
  })
  //? as the server marks them (src/replace_copy.py left_out): SOURCE_WORDS; WHY_WORDS of copy_refused's code and
  //? the day it was remembered; `at` the store's own ISO time
  const CAME = { reason: 'source', why: null, words: 'The copy you have came from here', at: '2026-12-01T10:00:00+00:00' }
  const REFUSED = { reason: 'refused', why: 'lossy', words: 'Their copy looked lossy, 2 Dec', at: '2026-12-02T10:00:00+00:00' }
  const PEOPLE = [{ username: 'glassbeads', ...CAME }, { username: 'tapehiss', ...REFUSED }]
  //? a Get as the card sends it: the candidate and the tap's event, whose target is the Get itself
  const getButton = () => ({ isConnected: true, focused: 0, focus() { this.focused++ } })
  const tap = (card, button = getButton()) => { card.props.onGet(card.props.candidate, { currentTarget: button }); return button }
  {
    check('the head: FLAC only - and the server\'s sentence when it doesn\'t know who the copy came from',
      [R.SOURCES_TITLE, R.sourcesHead({ words: null }), R.sourcesHead(undefined), R.sourcesHead({ words: "deadwax doesn't know who this copy came from, so nobody is left out." })],
      ['Find another copy', ['Only FLAC copies are shown.'], ['Only FLAC copies are shown.'], ['Only FLAC copies are shown.', "deadwax doesn't know who this copy came from, so nobody is left out."]])
    check('a left-out peer: why, in the server\'s words as sent - null for anyone else',
      [R.leftOutWords(source('glassbeads', { left_out: CAME })), R.leftOutWords(source('tapehiss', { left_out: REFUSED })), R.leftOutWords(source('ok')), R.leftOutWords(source('odd', { left_out: { reason: 'source', why: null, words: '', at: null } }))],
      ['The copy you have came from here', 'Their copy looked lossy, 2 Dec', null, 'Left out of this search'])
    //? (review, L5) a type has no behaviour to draw: read from the source, the one check here that is
    check('when it was remembered is typed as the store sends it - an ISO time, not seconds', /export interface LeftOut \{[\s\S]*?\n  at: string \| null\n\}/.test(read('api/types.ts')), true)
    const list = [source('glassbeads', { left_out: CAME, total_size: 900 * MB, bit_depths: [24], sample_rates: [96000] }), source('small', { total_size: 100 * MB }), source('big', { total_size: 500 * MB })]
    check('left out is last under every sort - never above a copy that can be got',
      ['score', 'quality', 'size_desc', 'size_asc'].map((sort) => C.sortCandidates(list, sort).map((each) => each.username)),
      [['small', 'big', 'glassbeads'], ['small', 'big', 'glassbeads'], ['big', 'small', 'glassbeads'], ['small', 'big', 'glassbeads']])
    check('...and a list with nobody left out sorts as it always did', C.sortCandidates([source('a', { total_size: 1 }), source('b', { total_size: 9 })], 'size_desc').map((each) => each.username), ['b', 'a'])

    const drawCard = (props) => hooks.root(SourceCard)(props)
    const got = []
    const card = drawCard({ candidate: list[0], best: false, onGet: (candidate) => got.push(candidate.username), reasons: 'shown', leftOut: R.leftOutWords(list[0]) })
    const get = find(byClass('app-source-get'), card)[0]
    const why = find(byClass('app-source-left-out'), card)[0]
    check('its card: Get stays, off (aria-disabled, so focus can reach it), described by why - the sentence under its facts',
      [text(get), get.props['aria-disabled'], get.props['aria-describedby'] === why?.props.id, text(why), get.props.class], ['Get', true, true, 'The copy you have came from here', 'app-source-get is-tinted'])
    const tapped = []
    const plain = drawCard({ candidate: list[1], best: true, onGet: (candidate, event) => tapped.push([candidate.username, event]), reasons: 'shown', leftOut: null })
    const click = { currentTarget: getButton() }
    find(byClass('app-source-get'), plain)[0].props.onClick(click)
    check('a Get hands on its copy AND its tap - the button itself is what a question gives focus back to', [tapped.length, tapped[0]?.[0], tapped[0]?.[1] === click], [1, 'small', true])
    check('any other card is as it was: no sentence, nothing disabled', [find(byClass('app-source-left-out'), plain).length, 'aria-disabled' in find(byClass('app-source-get'), plain)[0].props, 'aria-describedby' in find(byClass('app-source-get'), plain)[0].props],
      [0, false, false])
  }

  /* ========================================================================== */
  console.log('\nSources in this mode: the search, the confirmation, the download')
  const RELEASE = {
    artist: 'Air', album_artist: 'Air', artist_mbids: ['air'], album: 'Moon Safari', year: '1998', original_year: '1998',
    release_mbid: REL, edition_tags: [], tracks: [{ position: 1, title: 'La femme d\'argent' }], release_group_mbid: RG,
  }
  const TARGET = { path: 'Air/Moon Safari (1998)', album: 'Moon Safari', artist: 'Air', songs: 10, formats: ['flac'], total_size: 412 * MB }
  const answer = (candidates, fields = {}) => ({
    query: 'Air Moon Safari', queries: ['Air Moon Safari'], response_count: 9, candidates,
    held: null, downloading: null, downloading_part: null, other_pressings: [], ...fields,
  })
  {
    let tree = null
    const render = hooks.root(Sources)
    const queued = []
    const all = { open: false, request: null, opener: { current: null }, onClose() {}, onQueued: () => queued.push(1) }
    const draw = (more = {}) => { Object.assign(all, more); tree = render(all); render.commit(); tree = render(all); return tree }
    const cards = () => find((node) => node.type === SourceCard, tree)
    const title = () => text(find((node) => node.props?.id === 'app-sources-title', tree)[0])
    const confirm = () => find((node) => node.type === ReplaceConfirm, tree)[0]
    const layer = () => find(byClass('app-sources-layer'), tree)[0]

    //? "pick for me" on, to show that this mode never does
    globalThis.__replace.settings = { get_mode: 'pick', quality_floor: 'any', format_preference: 'prefer_lossless' }
    draw()
    draw({ open: true, request: { release: RELEASE, subtitle: 'Moon Safari · CD · 1998 · France', replaces: TARGET, key: 1 } })
    check('the Find: for the album\'s own release, naming the folder it would replace', [finds.length, finds[0]?.body.release_mbid, finds[0]?.body.replaces], [1, REL, 'Air/Moon Safari (1998)'])
    check('the head says what this is, and under it that only FLAC copies are shown', [title(), find(byClass('app-sources-replace'), tree).map(text)], ['Find another copy', ['Only FLAC copies are shown.']])

    const HELD = { path: 'Air/Moon Safari (1998)', complete: true, tracks: 10, expected: 10 }
    finds[0].resolve(answer(
      [source('glassbeads', { left_out: CAME, score: 0.97 }), source('vinylhead', { score: 0.9 }), source('bob', { score: 0.8 }), source('tapehiss', { left_out: REFUSED, score: 0.7 })],
      { held: HELD, replaces: { path: 'Air/Moon Safari (1998)', known: true, words: null, people: PEOPLE } },
    ))
    await settle()
    draw()
    check('the album held is no bar: the cards - the store\'s box has nothing to say ("Already in your library" never stands in their place), nor a note about filling gaps',
      [cards().length, find((node) => node.type === StoreState, tree).map((node) => [node.props.status, node.props.notes])], [4, [[null, []]]])
    check('...those left out last, whatever they scored', cards().map((card) => card.props.candidate.username), ['vinylhead', 'bob', 'glassbeads', 'tapehiss'])
    check('...the best match the best that can be got - never one left out', cards().map((card) => card.props.best), [true, false, false, false])
    check('...each left-out card told why, the rest nothing', cards().map((card) => card.props.leftOut), [null, null, 'The copy you have came from here', 'Their copy looked lossy, 2 Dec'])
    check('nothing was picked for you, though the settings say pick - and nothing says one wasn\'t', [requested.length, queued.length, find(byClass('app-sources-not-picked'), tree).length], [0, 0, 0])

    const off = tap(cards()[2])
    draw()
    check('a left-out card\'s Get, reached anyway: no question, no download - and focus not moved', [!!confirm(), requested.length, off.focused], [false, 0, 0])

    const asker = tap(cards()[1])
    draw()
    check('a Get asks first: the confirmation over the sheet, for that copy and that album - and nothing asked of deadwax yet',
      [confirm()?.props.candidate.username, confirm()?.props.target.path, requested.length, queued.length], ['bob', 'Air/Moon Safari (1998)', 0, 0])
    check('...the sheet under it inert, and Escape the question\'s (the sheet is covered)', [layer().props.inert, layer().props['aria-hidden'], globalThis.__replace.sheet.covered], [true, true, true])
    confirm().props.onCancel()
    draw()
    check('Cancel: the question gone, the sheet live again, nothing asked for', [!!confirm(), layer().props.inert, requested.length, queued.length], [false, false, 0, 0])
    //? (review, L6) WebKit focuses no tapped button, so document.activeElement (null here, as there) says nothing
    check('...and focus back on the Get that asked - taken from its own tap (focused then, and again now), never from document.activeElement', asker.focused, 2)

    const sender = tap(cards()[1])
    draw()
    confirm().props.onConfirm()
    draw()
    check('"Get and replace" hands over: focus goes with the sheet, not back to the Get', sender.focused, 1)
    check('"Get and replace": the download asked for, to replace the folder as the SERVER spelled it, then handed over',
      [requested.length, requested[0]?.username, requested[0]?.replaces, requested[0]?.release.release_mbid, queued.length, !!confirm()], [1, 'bob', 'Air/Moon Safari (1998)', REL, 1, false])
    check('...its runners-up the other copies that can be got - never a peer left out', requested[0]?.alternatives.map((alt) => alt.username), ['vinylhead'])

    //? the server's own sentence when it can't tell who the copy came from, and a Find that named no folder
    draw({ open: false })
    draw({ open: true, request: { release: RELEASE, subtitle: 'Moon Safari', replaces: TARGET, key: 2 } })
    finds[1].resolve(answer([source('vinylhead')], { held: HELD, replaces: { path: 'Air/Moon Safari (1998)', known: false, words: "deadwax doesn't know who this copy came from, so nobody is left out.", people: [] } }))
    await settle()
    draw()
    check('the server doesn\'t know the source: its sentence under the head, as sent', find(byClass('app-sources-replace'), tree).map(text),
      ["Only FLAC copies are shown. deadwax doesn't know who this copy came from, so nobody is left out."])
    draw({ open: false })
    draw({ open: true, request: { release: RELEASE, subtitle: 'Moon Safari', replaces: TARGET, key: 3 } })
    finds[2].resolve(answer([source('vinylhead')], { held: HELD }))
    await settle()
    draw()
    const unsent = tap(cards()[0])
    draw()
    confirm().props.onConfirm()
    draw()
    check('an answer that named no folder (a server from before this): nothing is asked for - never an ordinary download of an album you have', [requested.length, queued.length], [1, 1])
    //? (review, L7) it closed the question without a word
    const notAsked = () => find(byClass('app-sources-replace'), tree).filter((node) => node.props.class.includes('is-warning'))
    const status = () => text(find((node) => node.props?.role === 'status', tree)[0])
    check('...and the sheet says so, in amber under its head and to a screen reader - for whoever runs deadwax, why',
      [notAsked().map((node) => [text(node.props.children[0]), node.props.class]), find(byClass('app-error-detail'), notAsked()).map(text), status(), !!confirm(), unsent.focused],
      [[["Nothing was asked for: deadwax couldn't tell which album this copy would replace.", 'app-sources-replace is-warning']],
        ["the search's answer named no folder to replace - is the server older than this page?"], "Nothing was asked for: deadwax couldn't tell which album this copy would replace.", false, 2])
    Access.noteAccess({ auth: 'on', user: 'ethan', admin: false, permissions: ['request', 'library'] })
    draw()
    check('...for a listener: the sentence, what to do, and never the why',
      [notAsked().map((node) => text(node.props.children[0])), find(byClass('app-error-detail'), notAsked()).length],
      [["Nothing was asked for: deadwax couldn't tell which album this copy would replace. If it keeps happening, tell whoever runs deadwax."], 0])
    Access.forgetAccess()
    tap(cards()[0])
    draw()
    check('...gone as the next Get asks its question', [notAsked().length, !!confirm()], [0, true])
    confirm().props.onCancel()

    //? only the peers left out answered: cards to read, none to get, none the best match
    draw({ open: false })
    draw({ open: true, request: { release: RELEASE, subtitle: 'Moon Safari', replaces: TARGET, key: 31 } })
    finds[3].resolve(answer([source('glassbeads', { left_out: CAME })], { held: HELD, replaces: { path: 'Air/Moon Safari (1998)', known: true, words: null, people: PEOPLE.slice(0, 1) } }))
    await settle()
    draw()
    check('only peers left out answered: their cards, and no best match among them', cards().map((card) => [card.props.candidate.username, card.props.best]), [['glassbeads', false]])

    //? an ordinary Get, after all that: as it was
    globalThis.__replace.settings = { get_mode: 'sources', quality_floor: 'any', format_preference: 'prefer_lossless' }
    draw({ open: false })
    draw({ open: true, request: { release: RELEASE, subtitle: 'Moon Safari · CD', key: 4 } })
    check('an ordinary Get: no `replaces` in its Find, the head its own, no line under it', ['replaces' in finds[4].body, title(), find(byClass('app-sources-replace'), tree).length], [false, 'Choose a source', 0])
    finds[4].resolve(answer([source('vinylhead'), source('bob')]))
    await settle()
    draw()
    const plainGet = tap(cards()[1])
    draw()
    check('...its Get asks for the download in the tap, no question, no `replaces`', [requested.length, 'replaces' in requested[1], !!confirm(), queued.length, cards().map((card) => card.props.leftOut), plainGet.focused], [2, false, false, 2, [null, null], 0])
    draw({ open: false })

    /* ----- (review, L1) the question can't be skipped: closed at both ends ----- */
    //? what a card's Get does follows the SEARCH its cards are of. For one render a new request is over the last
    //? search's cards (the search starts in an effect): drawn here without committing, as that render is
    const over = (request) => { Object.assign(all, { open: true, request }); tree = render(all); return tree }
    const REPLACED_ANSWER = { held: HELD, replaces: { path: 'Air/Moon Safari (1998)', known: true, words: null, people: PEOPLE } }
    draw({ open: true, request: { release: RELEASE, subtitle: 'Moon Safari', replaces: TARGET, key: 40 } })
    finds[5].resolve(answer([source('vinylhead'), source('glassbeads', { left_out: CAME })], REPLACED_ANSWER))
    await settle()
    draw()
    let before = requested.length
    over({ release: RELEASE, subtitle: 'Moon Safari · CD', key: 41 })
    check('an ordinary request over a replace search\'s cards: they are still its cards - the album held is no bar to them, as it was none', cards().map((card) => card.props.candidate.username), ['vinylhead', 'glassbeads'])
    const early = cards().length ? tap(cards()[0]) : getButton()
    tree = render(all)
    check('...their Get still asks first (the tap taken, the sheet covered for the question), a left-out peer still says why - and nothing is asked for',
      [requested.length - before, early.focused, globalThis.__replace.sheet.covered, cards().map((card) => card.props.leftOut)], [0, 1, true, [null, 'The copy you have came from here']])
    draw()
    check('...then the ordinary search begins, and the question that was nobody\'s is gone', [finds.length, 'replaces' in finds[6].body, !!confirm(), globalThis.__replace.sheet.covered], [7, false, false, false])
    finds[6].resolve(answer([source('vinylhead'), source('bob')]))
    await settle()
    draw()
    before = requested.length
    over({ release: RELEASE, subtitle: 'Moon Safari', replaces: TARGET, key: 42 })
    tap(cards()[0])
    tree = render(all)
    check('a replace request over an ordinary search\'s cards: their Get is the plain one - no question promising a replace that an ordinary download would follow',
      [requested.length - before, 'replaces' in requested.at(-1), !!confirm()], [1, false, false])
    draw()
    finds[7].resolve(answer([source('vinylhead'), source('bob')], REPLACED_ANSWER))
    await settle()
    draw()

    //? "Get and replace" for another folder than the search on screen is for: nothing sent, and it says so
    const OTHER_TARGET = { ...TARGET, path: 'Air/Talkie Walkie (2004)', album: 'Talkie Walkie' }
    tap(cards()[0])
    draw()
    before = requested.length
    over({ release: RELEASE, subtitle: 'Talkie Walkie', replaces: OTHER_TARGET, key: 43 })
    check('(the question, for one render, naming another album than the search its copy came from)', [confirm()?.props.target.path, confirm()?.props.candidate.username], ['Air/Talkie Walkie (2004)', 'vinylhead'])
    confirm().props.onConfirm()
    tree = render(all)
    check('"Get and replace" sends nothing unless the search on screen is for the folder the question named - and says so',
      [requested.length - before, notAsked().map((node) => text(node.props.children[0])), find(byClass('app-error-detail'), notAsked()).map(text)],
      [0, ["Nothing was asked for: deadwax couldn't tell which album this copy would replace."], ['the search on screen is for another folder than the one the question named']])
    draw()
    check('...gone with the search that follows', [finds.length, finds[8].body.replaces, notAsked().length], [9, 'Air/Talkie Walkie (2004)', 0])
    draw({ open: false })

    //? ...and the hook itself: in a search for another copy, download() asks for nothing without the folder the
    //? question named - whatever handler a card was handed
    const searching = hooks.root(() => useCandidateSearch({
      picking: () => ({ pick: false, filters: {}, sort: 'score' }), onPicked() {}, formatPreference: () => 'prefer_lossless',
      //? spelled as a scan never would, to tell the two spellings apart: the server answers its own
      replaces: () => 'Air/Moon Safari (1998)/',
    }))
    const state = () => { searching(); searching.commit(); return searching() }
    state().start(RELEASE)
    await settle()
    finds[9].resolve(answer([source('vinylhead'), source('bob')], REPLACED_ANSWER))
    await settle()
    const found = state().search.result.candidates
    before = requested.length
    check('the hook, in a search for another copy: no download without the folder the question named, none for another folder - not even the server\'s spelling of this one',
      [state().download(found[0], found), state().download(found[0], found, 'Air/Talkie Walkie (2004)'), state().download(found[0], found, 'Air/Moon Safari (1998)'), requested.length - before],
      [false, false, false, 0])
    check('...with it (the very string the search sent): asked for, to replace the folder as the SERVER spelled it',
      [state().download(found[0], found, 'Air/Moon Safari (1998)/'), requested.length - before, requested.at(-1)?.replaces], [true, 1, 'Air/Moon Safari (1998)'])
  }

  /* ========================================================================== */
  console.log('\nthe confirmation')
  {
    const INPUT = { album: 'Moon Safari', artist: 'Air', songs: 10, path: 'Air/Moon Safari (1998)', has: 'FLAC 16/44.1', gets: 'FLAC 24/96', from: 'bob' }
    check('its words', R.confirmWords(INPUT), {
      title: 'Replace this copy of Moon Safari?',
      lines: [
        'Moon Safari by Air: 10 songs, FLAC 16/44.1, in Air/Moon Safari (1998).',
        "With FLAC 24/96 from bob, if it passes deadwax's check for fake FLACs.",
        'When a copy passes, your old songs are deleted and the new ones take their places, keeping their file names, tags and pictures.',
        'If it fails, the next source is tried, up to three. Anything doubtful waits for your answer in Requests.',
        'There is no undo.',
      ],
      action: 'Get and replace',
      cancel: 'Cancel',
    })
    check('one song, no artist, no album name', [R.confirmWords({ ...INPUT, songs: 1, artist: '' }).lines[0], R.confirmWords({ ...INPUT, album: ' ' }).title, R.confirmWords({ ...INPUT, album: ' ' }).lines[0]],
      ['Moon Safari: 1 song, FLAC 16/44.1, in Air/Moon Safari (1998).', 'Replace this copy?', 'this album by Air: 10 songs, FLAC 16/44.1, in Air/Moon Safari (1998).'])
    const file = (bits, rate, format = 'flac') => ({ format, bits_per_sample: bits, sample_rate: rate })
    check('the copy you have, written as a source card writes a quality - from its files',
      [R.oldQuality([file(16, 44100), file(16, 44100)], TARGET), R.oldQuality([file(24, 96000)], TARGET), R.oldQuality([file(16, 44100), file(24, 96000)], TARGET), R.oldQuality([file(24, 88200)], TARGET)],
      ['FLAC 16/44.1', 'FLAC 24/96', 'FLAC 16-24/44.1-96', 'FLAC 24/88.2'])
    check('...and until they are read, or when they can\'t be: what the scan knows',
      [R.oldQuality(null, TARGET), R.oldQuality([], TARGET), R.oldQuality(null, { formats: [], total_size: 0 }), R.oldQuality([file(null, null)], TARGET)], ['FLAC · 412 MB', 'FLAC · 412 MB', 'FLAC', 'FLAC'])

    const said = []
    const render = hooks.root(ReplaceConfirm)
    const props = { target: TARGET, candidate: source('bob', { bit_depths: [24], sample_rates: [96000] }), onConfirm: () => said.push('confirm'), onCancel: () => said.push('cancel') }
    let tree = render(props)
    render.commit()
    const lines = () => find(byClass('app-people-line'), tree).map(text)
    const buttons = () => find((node) => node.type === 'button', tree)
    const dialog = () => find((node) => node.props?.role === 'dialog', tree)[0]
    check('a dialog of the app\'s own - modal, named by its title, described by "There is no undo."',
      [dialog().props['aria-modal'], dialog().props['aria-labelledby'], text(find((node) => node.props?.id === 'app-replace-title', tree)[0]), text(find((node) => node.props?.id === dialog().props['aria-describedby'], tree)[0])],
      ['true', 'app-replace-title', 'Replace this copy of Moon Safari?', 'There is no undo.'])
    check('opened before the album\'s files are read: what the scan knows, and the copy picked as its card writes it', [trackAsks.map((ask) => ask.album), lines()[0], lines()[1]],
      [['Air/Moon Safari (1998)'], 'Moon Safari by Air: 10 songs, FLAC · 412 MB, in Air/Moon Safari (1998).', "With FLAC 24/96 from bob, if it passes deadwax's check for fake FLACs."])
    check('Cancel first, then the action - sentence case, and the action the one in the danger look', buttons().map((node) => [text(node), node.props.class, node.props.type]),
      [['Cancel', 'app-button', 'button'], ['Get and replace', 'app-button is-danger', 'button']])
    trackAsks[0].resolve({ album: TARGET.path, files: Array.from({ length: 11 }, () => file(16, 44100)) })
    await settle()
    tree = render(props)
    check('the files read: the line becomes what they are - and how many there really are', lines()[0], 'Moon Safari by Air: 11 songs, FLAC 16/44.1, in Air/Moon Safari (1998).')
    buttons()[1].props.onClick()
    buttons()[0].props.onClick()
    check('each button its own answer', said, ['confirm', 'cancel'])
    const stopped = []
    for (const listener of keyListeners) listener({ key: 'Escape', preventDefault: () => stopped.push('default'), stopPropagation: () => stopped.push('propagation') })
    check('Escape cancels, and goes no further (the sheet under it stays)', [said.at(-1), said.length, stopped], ['cancel', 3, ['default', 'propagation']])
    for (const listener of keyListeners) listener({ key: 'Enter', preventDefault() {}, stopPropagation() {} })
    check('Enter, from anywhere else, confirms nothing', said.length, 3)
    dialog().props.onClick?.({ target: 1, currentTarget: 2 })
    const backdrop = tree
    backdrop.props.onClick({ target: backdrop, currentTarget: backdrop })
    backdrop.props.onClick({ target: dialog(), currentTarget: backdrop })
    check('the backdrop cancels; a click inside the dialog does nothing', said.length, 4)

    //? a read that fails changes nothing; one that lands after it closed draws nothing
    const second = hooks.root(ReplaceConfirm)
    let other = second(props)
    second.commit()
    trackAsks[1].reject(new Error('boom'))
    await settle()
    other = second(props)
    check('the read failing: the line as it was, and no error drawn', [find(byClass('app-people-line'), other).map(text)[0], find(byClass('app-people-line'), other).length],
      ['Moon Safari by Air: 10 songs, FLAC · 412 MB, in Air/Moon Safari (1998).', 5])
    const code = read('app/ReplaceConfirm.tsx') + read('app/Sources.tsx') + read('app/JobCard.tsx') + read('app/FindAnother.tsx') + read('app/useFindAnother.ts')
    check('never window.confirm(), in any of it', [/\bconfirm\(/.test(code.replace(/\/\/[^\n]*|\/\*[\s\S]*?\*\//g, '').replace(/\{\/\*[\s\S]*?\*\/\}/g, '')), confirms.length], [false, 0])
    check('the read goes through latestOnly(), and focus opens on Cancel',
      [/const reads = useMemo\(latestOnly, \[\]\)/.test(read('app/ReplaceConfirm.tsx')), /if \(read\.current\(\)\) setFiles\(answer\.files\)/.test(read('app/ReplaceConfirm.tsx')), /cancel\.current\?\.focus\(/.test(read('app/ReplaceConfirm.tsx'))],
      [true, true, true])
  }

  /* ========================================================================== */
  console.log('\nRequests: where a replace stands, and the answers it takes')
  const NOW = Date.parse('2026-12-20T12:00:00Z')
  const ago = (seconds) => new Date(NOW - seconds * 1000).toISOString().replace('.000Z', '+00:00')
  let nextId = 1
  const job = (status, more = {}) => ({
    id: nextId++, artist: 'Air', album: 'Moon Safari', year: '1998', username: 'bob', directory: 'd', status, error: null, created_at: ago(3600),
    queue_position: null, progress: 0, state: null, speed: 0, bytes_transferred: 0, files_done: 0, files_total: 10, matched: true, attempt: 1,
    release_mbid: REL, release_group_mbid: RG, edition: null, updated_at: ago(60), outcome: null, ...more,
  })
  const replaces = (state, more = {}) => ({ path: 'Air/Moon Safari (1998)', state, why: null, evidence: null, words: null, answers: [], sources_left: 2, ...more })
  const input = (jobs, more = {}) => ({ jobs, pending: [], speeds: new Map(), cancelling: new Set(), retrying: new Set(), retryingSame: new Set(), retryProblems: new Map(), ...more })
  const view = (jobs, more) => V.requestsView(input(jobs, more), NOW)
  /*
   * The server's own codes and sentences throughout, as GET /download/jobs sends them (src/replace_copy.py row):
   * `why` only of a copy held (`findings`, `borderline`, `unjudged` - passes()), its `evidence` the album's
   * verdict whole (src/audio_check.py AlbumVerdict.summary); the sentences held_words(), paused_said('room') with
   * the plan's own words as an admin's `detail`, stopped_said(4, 10), and a refused copy's copy_said() around the
   * audio check's evidence sentence. A notice is src/poller.py's: `text` what the row says, `said` the copy's own
   * first sentence without its stop, `reason` the evidence, `at` in seconds.
   */
  const HELD_WORDS = 'This copy is waiting for you: 1 of its 10 songs looks like a fake FLAC, too few to refuse it.'
  const SUMMARY = { flacs: 10, checked: 9, unchecked: 1, judged: 9, unreadable: 0, lossy: 1, padded: 0, upsampled: 0, suspect: 1, borderline: 2, flagged: false, issues: [], evidence: {} }
  const HELD = replaces('held', { why: 'findings', words: HELD_WORDS, answers: ['replace', 'another', 'keep'], evidence: SUMMARY })
  const PAUSED_WORDS = "This copy is downloaded, but it couldn't be put in place yet. There isn't enough room beside the album for the new songs."
  const PAUSED_DETAIL = 'the new songs need 342 MB beside the old ones until they are swapped, and the library has 96 MB free'
  const PAUSED = replaces('paused', { words: PAUSED_WORDS, detail: PAUSED_DETAIL, answers: ['replace', 'another', 'keep'] })
  const STOPPED_WORDS = "The replace didn't finish. 4 of this album's 10 songs are the new copy's and the rest are as they were. Something went wrong that deadwax didn't expect. Finish replacing to do the rest."
  const STOPPED = replaces('stopped', { words: STOPPED_WORDS, answers: ['finish'] })
  const EVIDENCE = "7 of 10 songs have nothing above 16.0 kHz. An MP3 of about 128 kbps stops there; a CD rip doesn't."
  const SAID = `The copy from bob looks lossy (${EVIDENCE.replace(/\.$/, '')})`
  const REFUSAL = `${SAID}.`
  const THREE_TRIED = 'Three copies were tried and none could replace yours. Your album is unchanged.'
  const TO_REPLACE = 'To replace the copy in your library'
  {
    check('which heading: coming where any download of its status is; checked or put in place under Downloading; waiting, moving on or failed under Needs attention; settled under Done',
      ['coming', 'checking', 'replacing', 'held', 'paused', 'stopped', 'moving', 'failed', 'cancelled', 'replaced', 'kept', 'ended'].map(R.replaceSection),
      [null, 'downloading', 'downloading', 'attention', 'attention', 'attention', 'attention', 'attention', 'attention', 'done', 'done', 'done'])
    check('...whatever the job\'s own status says', [
      V.sectionOf(job('complete', { replaces: HELD })), V.sectionOf(job('complete', { replaces: replaces('checking') })), V.sectionOf(job('organized', { outcome: 'filed', replaces: replaces('replaced') })),
      V.sectionOf(job('downloading', { replaces: replaces('coming') })), V.sectionOf(job('queued', { replaces: replaces('coming') })), V.sectionOf(job('complete', { outcome: 'filed' })),
    ], ['attention', 'downloading', 'done', 'downloading', 'waiting', 'done'])

    check('the answers are the server\'s list, in its order, in words - "Replace anyway" the one that asks first',
      R.replaceButtons(HELD).map((button) => [button.answer, button.label, button.kind, button.asks]),
      [['replace', 'Replace anyway', 'main', true], ['another', 'Try another source', 'secondary', false], ['keep', 'Keep what I have', 'secondary', false]])
    check('paused: the same answer is "Try again", and asks nothing', R.replaceButtons(PAUSED).map((button) => [button.label, button.asks]), [['Try again', false], ['Try another source', false], ['Keep what I have', false]])
    check('no source left: no "Try another source" - only what the server lists', R.replaceButtons({ state: 'held', answers: ['replace', 'keep'] }).map((button) => button.label), ['Replace anyway', 'Keep what I have'])
    check('stopped: "Finish replacing", alone', R.replaceButtons(STOPPED).map((button) => [button.label, button.kind]), [['Finish replacing', 'main']])
    check('failed with a source left: "Try another source", the card\'s main button for want of another', R.replaceButtons({ state: 'failed', answers: ['another'] }).map((button) => [button.label, button.kind]), [['Try another source', 'main']])
    check('none listed, or one this page doesn\'t know: no button - never guessed', [R.replaceButtons({ state: 'held', answers: [] }), R.replaceButtons({ state: 'replacing', answers: ['undo'] }), R.replaceButtons({ state: 'kept' })], [[], [], []])
    check('what each says while its answer is on its way', R.replaceButtons(HELD).concat(R.replaceButtons(PAUSED)[0], R.replaceButtons(STOPPED)).map((button) => button.busy),
      ['Replacing…', 'Trying another source…', 'Keeping yours…', 'Trying again…', 'Finishing…'])

    check('a held copy\'s counts, from what the check kept', [
      R.countsLine(HELD.evidence), R.countsLine({ flacs: 1, judged: 0, unreadable: 1 }), R.countsLine({ flacs: 11, judged: 9, lossy: 2, borderline: 3, padded: 1, upsampled: 1, unreadable: 1 }),
      R.countsLine({ flacs: 10, judged: 10 }), R.countsLine({ flacs: 0 }), R.countsLine(null),
    ], [
      'Of its 10 songs: 1 looks lossy, 2 borderline, 1 couldn\'t be checked.', "Of its 1 song: 1 couldn't be read.",
      "Of its 11 songs: 2 look lossy, 1 is 24-bit in name only, 1 looks upsampled, 3 borderline, 1 couldn't be read, 1 couldn't be checked.", null, null, null,
    ])

    //? the rows
    const coming = view([job('downloading', { files_done: 3, bytes_transferred: 5, replaces: replaces('coming') })]).sections.downloading[0]
    check('coming: an ordinary downloading row - its ✕ and all - saying what it is for', [coming.cancel, coming.replace.note, coming.replace.buttons], ['ready', 'To replace the copy in your library', []])
    const checking = view([job('organizing', { files_done: 10, replaces: replaces('checking') })]).sections.downloading[0]
    const replacing = view([job('organizing', { files_done: 10, replaces: replaces('replacing') })]).sections.downloading[0]
    check('being checked, being put in place: said on the bar\'s line, the bar full, and NO cancel (the server refuses one)',
      [[checking.data, checking.progress, checking.cancel, checking.brief], [replacing.data, replacing.progress, replacing.cancel, replacing.brief]],
      [['10 of 10 files · checking this copy…', 100, null, 'checking…'], ['10 of 10 files · replacing your songs…', 100, null, 'replacing…']])
    const quiet = view([job('complete', { files_done: 10, replaces: replaces('checking') })])
    check('...counted as arriving exactly when the badge counts it (never one without the other)',
      [checking.arriving, O.activeCount([job('organizing', { replaces: replaces('checking') })], O.NO_OVERLAYS), quiet.sections.downloading[0].arriving, O.activeCount([job('complete', { replaces: replaces('checking') })], O.NO_OVERLAYS)], [true, 1, false, 0])

    const held = view([job('complete', { replaces: HELD })]).sections.attention[0]
    check('held: the server\'s sentence (not a failure\'s reason), its counts, its three answers - no next source, no same source',
      [held.replace.words, held.reason, held.replace.counts, held.replace.buttons.map((button) => button.label), held.nextPeer, held.askAgain, held.cancel],
      [HELD_WORDS, null, "Of its 10 songs: 1 looks lossy, 2 borderline, 1 couldn't be checked.", ['Replace anyway', 'Try another source', 'Keep what I have'], null, null, null])
    const paused = view([job('complete', { replaces: PAUSED })]).sections.attention[0]
    check('paused: its sentence, the plan\'s own words kept for whoever runs deadwax, no counts', [paused.replace.words, paused.replace.detail, paused.replace.counts, paused.replace.buttons[0].label],
      [PAUSED_WORDS, PAUSED_DETAIL, null, 'Try again'])
    const stopped = view([job('complete', { replaces: STOPPED })]).sections.attention[0]
    check('stopped: its sentence, and the one way on', [stopped.replace.words, stopped.replace.buttons.map((button) => button.label)], [STOPPED_WORDS, ['Finish replacing']])

    const notice = { kind: 'refused', text: REFUSAL, said: SAID, from: 'bob', to: null, reason: EVIDENCE, at: NOW / 1000 - 30, moving: true }
    const moving = view([job('failed', { error: REFUSAL, notice, replaces: replaces('moving', { words: REFUSAL }) })]).sections.attention[0]
    check('refused, and the next source being asked: why once, in the server\'s words, and nothing to press', [moving.reason, moving.notice, moving.replace.note, moving.replace.buttons, moving.nextPeer, moving.askAgain],
      [REFUSAL, null, 'Asking the next source…', [], null, null])
    const failedWords = `${REFUSAL} ${THREE_TRIED}`
    //? the ask's third copy refused: the notice no longer `moving` (the key is gone), its text the whole sentence
    const { moving: _, ...settledNotice } = notice
    const lastNotice = { ...settledNotice, text: failedWords }
    const refused = view([job('failed', { error: failedWords, alternatives_left: 2, notice: lastNotice, replaces: replaces('failed', { words: failedWords, answers: ['another'], sources_left: 1 }) })]).sections.attention[0]
    check('failed, the check having refused this copy: the server\'s whole sentence, "Try another source" - and never "Same source again" nor the ordinary next source',
      [refused.reason, refused.replace.buttons.map((button) => button.label), refused.askAgain, refused.nextPeer, refused.notice], [failedWords, ['Try another source'], null, null, null])
    //? failed as any download does: the replace has no sentence of its own (`words` null), the job's `error` speaks
    const dropped = view([job('failed', { error: 'the transfer errored', state: 'Completed, Errored', alternatives_left: 2, replaces: replaces('failed', { answers: ['another'] }) })]).sections.attention[0]
    const cancelled = view([job('cancelled', { replaces: replaces('cancelled', { answers: ['another'] }) })]).sections.attention[0]
    const DAMAGED_SAID = 'The copy from bob was damaged (extra data after the end of 3 of 10 songs)'
    const damagedNotice = { kind: 'damaged', text: `${DAMAGED_SAID}.`, said: DAMAGED_SAID, from: 'bob', to: null, reason: 'extra data after the end of 3 of 10 songs', at: NOW / 1000 - 30 }
    const damaged = view([job('failed', { error: `${DAMAGED_SAID}.`, notice: damagedNotice, replaces: replaces('failed', { words: `${DAMAGED_SAID}.`, answers: [], sources_left: 0 }) })]).sections.attention[0]
    //? (review, M1) either button of such a row starts a download that deletes the songs by itself if its copy passes
    check('failed or cancelled, the row still says what it is for - as one coming does, and whether or not the check refused the copy',
      [dropped.replace.note, cancelled.replace.note, damaged.replace.note, refused.replace.note, coming.replace.note], [TO_REPLACE, TO_REPLACE, TO_REPLACE, TO_REPLACE, TO_REPLACE])
    check('...the other states say it in their own words: no second line (held, paused, stopped, being checked or put in place, settled)',
      ['held', 'paused', 'stopped', 'checking', 'replacing', 'replaced', 'kept', 'ended'].map((state) => R.replaceRow({ replaces: replaces(state), notice: null, username: 'bob' }).note), [null, null, null, null, null, null, null, null])
    check('"Same source again" kept where the download stopped as any does: a transfer that failed, one cancelled, a damaged copy',
      [dropped.askAgain?.label, cancelled.askAgain?.label, damaged.askAgain?.label, dropped.nextPeer, cancelled.replace.buttons.map((button) => button.label)], ['Same source again', 'Same source again', 'Same source again', null, ['Try another source']])
    check('...the rule: the check refused the copy this row is at (a refusal, from its own source)',
      [R.checkRefused({ notice, username: 'bob' }), R.checkRefused({ notice, username: 'vinylhead' }), R.checkRefused({ notice: { ...notice, kind: 'damaged' }, username: 'bob' }), R.checkRefused({ notice: null, username: 'bob' })], [true, false, false, false])
    //? moved on (src/poller.py _move_on): the notice names where it comes from now, and is no longer `moving`
    const movedOn = { ...settledNotice, text: `${SAID}. Now coming from vinylhead.`, to: 'vinylhead' }
    const elsewhere = view([job('downloading', { username: 'vinylhead', notice: movedOn, replaces: replaces('coming') })]).sections.downloading[0]
    const SHOUTED = SAID.replace('bob', 'FLAC_HUNTER')
    const shouting = { ...movedOn, from: 'FLAC_HUNTER', said: SHOUTED, text: `${SHOUTED}. Now coming from vinylhead.` }
    check('a refused copy\'s notice on the next source\'s row: the sentence as sent - a peer\'s name in it is not plumbing to hide - and hidden only where it names slskd',
      [elsewhere.notice, view([job('downloading', { username: 'vinylhead', notice: shouting, replaces: replaces('coming') })]).sections.downloading[0].notice,
        V.noticeText({ ...notice, text: `${SAID}. slskd couldn't be reached to ask the next source; it asks again shortly.` })],
      [`${SAID}. Now coming from vinylhead.`, `${SHOUTED}. Now coming from vinylhead.`, null])

    const done = (state, more, jobMore = {}) => view([job('organized', { outcome: 'filed', replaces: replaces(state, more), ...jobMore })]).sections.done[0]
    const replaced = done('replaced', { words: 'Replaced 10 songs with the copy from bob.' })
    const kept = done('kept', { words: 'You kept the copy you have.' }, { status: 'complete', outcome: null })
    const ended = done('ended', { words: "Nothing was replaced. This album isn't as it was when you asked." }, { status: 'complete', outcome: null })
    const said = (row) => row.line.split(' · ')
    check('Done: the server\'s sentence each, then how long ago (its last full stop dropped before the dot) - never "In your library" - and "ended" in amber',
      [[said(replaced)[0], said(replaced).length, replaced.lineTone], [said(kept)[0], kept.lineTone], [said(ended)[0], ended.lineTone], [replaced, kept, ended].some((row) => /In your library/.test(row.line))],
      [['Replaced 10 songs with the copy from bob', 2, 'plain'], ['You kept the copy you have', 'plain'], ["Nothing was replaced. This album isn't as it was when you asked", 'warning'], false])
    check('...only a replaced row opens its album', [replaced.release, kept.release, ended.release, done('ended', {}, { outcome: 'filed' }).release], [REL, null, null, null])
    check('...and an older row with no sentence still says which', [done('replaced', {}).line.includes('Replaced with another copy'), done('ended', {}).line.includes('Nothing was replaced')], [true, true])

    //? one solid button on the screen, and Clear done
    const two = view([job('complete', { replaces: HELD }), job('complete', { replaces: PAUSED }), job('failed', { error: 'x', alternatives_left: 2 })])
    check('one solid purple button on the screen: the first card\'s main answer, and no other card\'s', two.sections.attention.map((row) => [row.replacePrimary, row.nextPeer?.primary ?? null]), [[true, null], [false, null], [false, false]])
    check('"Clear done" never offered for a replace that waits (the server keeps it: its row is the only way to answer) - nor does the page hide one',
      [view([job('complete', { replaces: HELD })]).clearable, view([job('complete', { replaces: STOPPED })]).clearable, view([job('complete', { replaces: replaces('checking') })]).clearable,
        view([job('complete', { replaces: replaces('kept') })]).clearable, view([job('failed', { replaces: replaces('failed') })]).clearable,
        O.finishedIds([job('complete', { id: 71, replaces: HELD }), job('complete', { id: 72, replaces: replaces('kept') }), job('complete', { id: 73 })])],
      [false, false, false, true, true, [72, 73]])
    check('...the rule', ['held', 'paused', 'stopped', 'checking', 'replacing', 'coming', 'moving', 'failed', 'cancelled', 'replaced', 'kept', 'ended'].filter((state) => R.staysListed({ replaces: replaces(state) })),
      ['held', 'paused', 'stopped', 'checking', 'replacing'])
    check('any other download is as it was: no replace on its row', [view([job('failed', { error: 'x' })]).sections.attention[0].replace, view([job('downloading')]).sections.downloading[0].replace], [null, null])
  }

  /* ========================================================================== */
  console.log('\nRequests: the card')
  {
    const said = []
    //? ...and the copy each answer was pressed over, as the card hands it on
    const over = []
    const drawn = (row) => {
      const render = hooks.root(Cards.AttentionCard)
      const props = { row, onRetry() {}, onAnswer: (which, answer, seen) => { said.push([which.jobId, answer]); over.push(seen) } }
      const draw = () => { const tree = render(props); render.commit(); return deep(render(props)) }
      return draw
    }
    const buttons = (tree) => find((node) => node.type === 'button', tree)
    const labels = (tree) => buttons(tree).map(text)
    const lines = (tree) => find(byClass('app-job-line'), tree).map((node) => [text(node), node.props.class])
    Access.forgetAccess()
    const heldRow = view([job('complete', { id: 41, replaces: HELD })]).sections.attention[0]
    const draw = drawn(heldRow)
    let tree = draw()
    check('held: the sentence in amber, its counts, three buttons - the main one solid', [lines(tree).slice(-2), buttons(tree).map((node) => [text(node), node.props.class])],
      [[[HELD_WORDS, 'app-job-line is-warning'], ["Of its 10 songs: 1 looks lossy, 2 borderline, 1 couldn't be checked.", 'app-job-line']],
        [['Replace anyway', 'app-job-action is-primary'], ['Try another source', 'app-job-action is-secondary'], ['Keep what I have', 'app-job-action is-secondary']]])
    buttons(tree)[0].props.onClick()
    tree = draw()
    check('"Replace anyway" asks first, IN the card: the question, "Not now" and the answer - and nothing sent yet',
      [find(byClass('app-job-confirm-text'), tree).map(text), labels(tree), said.length, confirms.length],
      [["The check wasn't sure of this copy. Replace your songs with it anyway? There is no undo."], ['Not now', 'Replace anyway'], 0, 0])
    buttons(tree)[0].props.onClick()
    tree = draw()
    check('"Not now": the buttons back, nothing sent', [labels(tree), said.length], [['Replace anyway', 'Try another source', 'Keep what I have'], 0])
    buttons(tree)[0].props.onClick()
    tree = draw()
    buttons(tree)[1].props.onClick()
    tree = draw()
    check('answered in the card: sent then, once', [said, labels(tree)], [[[41, 'replace']], ['Replace anyway', 'Try another source', 'Keep what I have']])
    buttons(tree)[2].props.onClick()
    buttons(tree)[1].props.onClick()
    check('the others ask nothing first', said.slice(1), [[41, 'keep'], [41, 'another']])
    check('every answer carries the copy it was pressed over: the row\'s state, and whose copy it is', over, [{ state: 'held', peer: 'bob' }, { state: 'held', peer: 'bob' }, { state: 'held', peer: 'bob' }])
    check('...the rule: what a row shows of its copy', [R.seenCopy(heldRow.replace), heldRow.replace.peer, view([job('complete', { username: 'sofaking', replaces: PAUSED })]).sections.attention[0].replace.peer],
      [{ state: 'held', peer: 'bob' }, 'bob', 'sofaking'])

    /*
     * (the apps' review, after 3.0.17) The question is the copy's it was asked over. Elsewhere "Try another source" is
     * answered and the next peer's copy comes and is held too: the same download, the same state, the same
     * three answers - only whose copy it is has changed.
     */
    {
      const sent = []
      const card = hooks.root(Cards.AttentionCard)
      const cardProps = { row: null, onRetry() {}, onAnswer: (which, answer, seen) => sent.push([which.jobId, answer, seen]) }
      const show = (row) => { cardProps.row = row; card(cardProps); card.commit(); return deep(card(cardProps)) }
      const rowOf = (username) => view([job('complete', { id: 61, username, replaces: HELD })]).sections.attention[0]
      const question = (within) => find(byClass('app-job-confirm-text'), within).length
      let shown = show(rowOf('bob'))
      buttons(shown)[0].props.onClick()
      shown = show(rowOf('bob'))
      check('(the question, up over bob\'s held copy - and still up at the next poll of the same row)', [question(shown), labels(shown), question(show(rowOf('bob')))], [1, ['Not now', 'Replace anyway'], 1])
      shown = show(rowOf('sofaking'))
      check('the row is at another peer\'s copy now - held too, the same answers on offer: the question closes, and nothing was sent',
        [question(shown), labels(shown), sent.length], [0, ['Replace anyway', 'Try another source', 'Keep what I have'], 0])
      check('...and is forgotten: it never comes back over a copy it wasn\'t asked about, even bob\'s again', question(show(rowOf('bob'))), 0)
      buttons(show(rowOf('sofaking')))[0].props.onClick()
      shown = show(rowOf('sofaking'))
      buttons(shown)[1].props.onClick()
      check('asked again, over the copy in hand: its yes sends the state and peer the question was opened over', sent, [[61, 'replace', { state: 'held', peer: 'sofaking' }]])
      const asked = { answer: 'replace', seen: { state: 'held', peer: 'bob' } }
      const asks = R.replaceButtons(HELD)
      check('...the rule: a question stands only over the same state AND the same peer, while its answer is still one that asks',
        [R.questionStands(asked, { state: 'held', peer: 'bob', buttons: asks }), R.questionStands(asked, { state: 'held', peer: 'sofaking', buttons: asks }),
          R.questionStands(asked, { state: 'paused', peer: 'bob', buttons: asks }), R.questionStands(asked, { state: 'held', peer: 'bob', buttons: R.replaceButtons(PAUSED) }),
          R.questionStands(asked, { state: 'held', peer: 'bob', buttons: asks.slice(1) }), R.questionStands(null, { state: 'held', peer: 'bob', buttons: asks }), R.questionStands(asked, null)],
        [true, false, false, false, false, false, false])
      //? a paused copy's "Try again" is the same `replace`, and asks nothing: it says which copy it was pressed over
      const paused = view([job('complete', { id: 62, replaces: PAUSED })]).sections.attention[0]
      buttons(show(paused))[0].props.onClick()
      check('"Try again" on a paused row: sent at once, as an answer to a PAUSED copy - which the server refuses if it has been held since', sent.at(-1), [62, 'replace', { state: 'paused', peer: 'bob' }])
    }

    const busyRow = view([job('complete', { id: 42, replaces: HELD })], { answering: new Map([[42, { answer: 'keep', state: 'held' }]]) }).sections.attention[0]
    tree = drawn(busyRow)()
    const before = said.length
    buttons(tree).forEach((node) => node.props.onClick())
    check('an answer on its way: its button says so, every button waits (aria-disabled, focus kept), and a press sends nothing',
      [buttons(tree).map((node) => [text(node), node.props['aria-disabled']]), said.length - before], [[['Replace anyway', true], ['Try another source', true], ['Keeping yours…', true]], 0])

    const second = view([job('complete', { replaces: HELD }), job('complete', { replaces: PAUSED })]).sections.attention[1]
    check('a second card\'s main answer is tinted - one solid button on the screen', buttons(drawn(second)()).map((node) => node.props.class)[0], 'app-job-action is-tinted')
    const pausedTree = drawn(view([job('complete', { replaces: PAUSED })]).sections.attention[0])()
    check('paused, for whoever runs deadwax: the plan\'s own words under the sentence', find(byClass('app-error-detail'), pausedTree).map(text), [PAUSED_DETAIL])
    const one = drawn(view([job('complete', { replaces: STOPPED })]).sections.attention[0])()
    check('stopped: one button, the row\'s whole width', [labels(one), find(byClass('app-job-actions'), one)[0].props.class], [['Finish replacing'], 'app-job-actions is-single'])

    Access.noteAccess({ auth: 'on', user: 'ethan', admin: false, permissions: ['request'] })
    tree = drawn(heldRow)()
    check('without Look after the library: no answer to press, and why', [labels(tree), lines(tree).at(-1)], [[], ['Answering this needs Look after the library - ask an admin.', 'app-job-line app-get-off']])
    check('...nor the plan\'s own words', find(byClass('app-error-detail'), drawn(view([job('complete', { replaces: PAUSED })]).sections.attention[0])()).length, 0)
    Access.noteAccess({ auth: 'on', user: 'ethan', admin: false, permissions: ['library'] })
    check('Look after the library without Get albums: every answer but another source (it starts a download)', labels(drawn(heldRow)()), ['Replace anyway', 'Keep what I have'])
    Access.forgetAccess()

    //? (review, M1) a replace that failed or was cancelled, as its card draws it
    const off = (tree) => find(byClass('app-get-off'), tree).map(text)
    const cancelledRow = view([job('cancelled', { id: 43, replaces: replaces('cancelled', { answers: ['another'] }) })]).sections.attention[0]
    const droppedRow = view([job('failed', { id: 44, error: 'the transfer errored', state: 'Completed, Errored', alternatives_left: 2, replaces: replaces('failed', { answers: ['another'] }) })]).sections.attention[0]
    const failedWords = `${REFUSAL} ${THREE_TRIED}`
    const refusedRow = view([job('failed', {
      id: 45, error: failedWords, alternatives_left: 2, replaces: replaces('failed', { words: failedWords, answers: ['another'], sources_left: 1 }),
      notice: { kind: 'refused', text: failedWords, said: SAID, from: 'bob', to: null, reason: EVIDENCE, at: NOW / 1000 - 30 },
    })]).sections.attention[0]
    const endRow = view([job('failed', { id: 46, error: 'the transfer errored', state: 'Completed, Errored', replaces: replaces('failed', { answers: [], sources_left: 0 }) })]).sections.attention[0]
    const plainRow = view([job('failed', { id: 47, error: 'the transfer errored', state: 'Completed, Errored', alternatives_left: 2 })]).sections.attention[0]
    const said43 = said.length
    tree = drawn(cancelledRow)()
    check('cancelled: its card says what it is for, in a plain line - over the two buttons that start it again',
      [lines(tree).filter(([words]) => words === TO_REPLACE), labels(tree)], [[[TO_REPLACE, 'app-job-line']], ['Try another source', 'Same source again']])
    check('failed as any download does, and failed with its copy refused: the same line', [drawn(droppedRow)(), drawn(refusedRow)()].map((card) => lines(card).filter(([words]) => words === TO_REPLACE).length), [1, 1])
    const order = (card) => find((node) => byClass('app-job-line')(node) || byClass('app-job-reason')(node), card).map((node) => (byClass('app-job-reason')(node) ? 'reason' : text(node) === TO_REPLACE ? 'for' : null)).filter(Boolean)
    check('...above what became of it, not after', [order(drawn(refusedRow)()), order(drawn(cancelledRow)())], [['for', 'reason'], ['for', 'reason']])
    check('an ordinary download that failed says no such thing', lines(drawn(plainRow)()).filter(([words]) => words === TO_REPLACE).length, 0)

    //? (review, L3) "Same source again" on a replace's row starts the replace again: Look after the library's too
    Access.noteAccess({ auth: 'on', user: 'ethan', admin: false, permissions: ['request'] })
    check('Get albums without Look after the library, a replace cancelled or failed: no "Same source again" (the server answers 403) nor any answer - and why',
      [cancelledRow, droppedRow, endRow].map((row) => { const card = drawn(row)(); return [labels(card), off(card)] }),
      [[[], [R.REPLACE_OFF]], [[], [R.REPLACE_OFF]], [[], [R.REPLACE_OFF]]])
    check('...an ordinary download\'s row is as it was for them: both ways on', labels(drawn(plainRow)()), [plainRow.nextPeer.label, 'Same source again'])

    //? (review, L4) Look after the library without Get albums: a way on withheld says so - never a card with nothing
    Access.noteAccess({ auth: 'on', user: 'ethan', admin: false, permissions: ['library'] })
    check('Look after the library without Get albums, a refused copy whose only way on is another source: no button - and why, in Get albums\' words',
      (() => { const card = drawn(refusedRow)(); return [labels(card), off(card)] })(), [[], [Permissions.GET_OFF]])
    check('...a held copy: the two answers they have, and the same words for the one withheld', (() => { const card = drawn(heldRow)(); return [labels(card), off(card)] })(),
      [['Replace anyway', 'Keep what I have'], [Permissions.GET_OFF]])
    check('...a stopped replace (no source to try): nothing withheld, nothing said', off(drawn(view([job('complete', { replaces: STOPPED })]).sections.attention[0])()), [])
    Access.noteAccess({ auth: 'on', user: 'ethan', admin: false, permissions: [] })
    check('neither: no button, and both said', (() => { const card = drawn(cancelledRow)(); return [labels(card), off(card)] })(), [[], [Permissions.GET_OFF, R.REPLACE_OFF]])
    Access.forgetAccess()
    check('both: every way on', [cancelledRow, droppedRow, refusedRow, endRow].map((row) => { const card = drawn(row)(); return [labels(card), off(card)] }),
      [[['Try another source', 'Same source again'], []], [['Try another source', 'Same source again'], []], [['Try another source'], []], [['Same source again'], []]])
    check('(nothing was sent by drawing them)', said.length, said43)
  }

  /* ========================================================================== */
  console.log('\nRequests: the answer, posted')
  {
    check('an answer has been taken once the row left the state it was pressed in, or no longer lists it - or is gone',
      [R.answered({ answer: 'replace', state: 'held' }, HELD), R.answered({ answer: 'replace', state: 'held' }, replaces('replacing')), R.answered({ answer: 'another', state: 'held' }, { state: 'held', answers: ['replace', 'keep'] }),
        R.answered({ answer: 'keep', state: 'held' }, null)], [false, true, true, true])
    const hook = hooks.root(({ open }) => useDownloadJobs(open))
    const draw = () => { hook({ open: true }); hook.commit(); return hook({ open: true }) }
    globalThis.__replace.jobs = [job('complete', { id: 51, replaces: HELD })]
    draw()
    await settle()
    let state = draw()
    check('the jobs as polled', state.jobs.map((each) => [each.id, each.replaces.state]), [[51, 'held']])
    void state.answer(51, 'keep', { state: 'held', peer: 'bob' })
    state = draw()
    check('an answer: posted to that download\'s replacement route, and the row says so at once', [answers.map((each) => [each.jobId, each.answer]), [...state.answering]], [[[51, 'keep']], [[51, { answer: 'keep', state: 'held' }]]])
    const listed = globalThis.__replace.listed
    globalThis.__replace.jobs = [job('complete', { id: 51, replaces: replaces('kept', { words: 'You kept the copy you have.' }) })]
    answers[0].resolve({ status: 'ok', answer: 'keep' })
    await settle()
    state = draw()
    await settle()
    state = draw()
    check('taken: the jobs asked for again at once, and the row stops saying so once it shows it', [globalThis.__replace.listed > listed, state.jobs[0].replaces.state, [...state.answering]], [true, 'kept', []])

    globalThis.__replace.jobs = [job('complete', { id: 52, replaces: HELD })]
    const again = hooks.root(({ open }) => useDownloadJobs(open))
    const redraw = () => { again({ open: true }); again.commit(); return again({ open: true }) }
    redraw()
    await settle()
    state = redraw()
    void state.answer(52, 'replace', { state: 'held', peer: 'bob' })
    answers[1].reject(new ApiError(409, "That answer isn't open for this download as it stands now. Look at it again.", 'POST /download/jobs/52/replacement failed', false, null, null, '/download/jobs/52/replacement'))
    await settle()
    state = redraw()
    check('refused: the server\'s own sentence on the row, and the button free again', [state.retryProblems.get(52)?.text, [...state.answering]], ["That answer isn't open for this download as it stands now. Look at it again.", []])
    const row = V.requestsView({ jobs: state.jobs, pending: [], speeds: new Map(), cancelling: new Set(), retrying: new Set(), retryingSame: new Set(), retryProblems: state.retryProblems, answering: state.answering }, NOW).sections.attention[0]
    check('...drawn as the row\'s problem', row.problem, "That answer isn't open for this download as it stands now. Look at it again.")
    void state.answer(999, 'keep', { state: 'held', peer: 'bob' })
    check('an answer for a download that isn\'t a replace: nothing posted', answers.length, 2)
    check('each answer went with the copy it was pressed over', answers.map((each) => each.seen), [{ state: 'held', peer: 'bob' }, { state: 'held', peer: 'bob' }])

    /*
     * (the apps' review, after 3.0.17) The card is a render behind the poll: it showed bob's held copy, and the jobs as last
     * polled are already at sofaking's. The answer goes with what the CARD showed - the server then refuses
     * it in words of its own, which are the row's, and the page looks again at once.
     */
    globalThis.__replace.jobs = [job('complete', { id: 53, username: 'sofaking', replaces: HELD })]
    const ahead = hooks.root(({ open }) => useDownloadJobs(open))
    const look = () => { ahead({ open: true }); ahead.commit(); return ahead({ open: true }) }
    look()
    await settle()
    state = look()
    check('(the newest poll: sofaking\'s copy, held)', state.jobs.map((each) => [each.id, each.username, each.replaces.state]), [[53, 'sofaking', 'held']])
    void state.answer(53, 'replace', { state: 'held', peer: 'bob' })
    state = look()
    check('an answer is sent with the copy the card showed, never the newest poll\'s', [answers.at(-1).jobId, answers.at(-1).answer, answers.at(-1).seen, [...state.answering]],
      [53, 'replace', { state: 'held', peer: 'bob' }, [[53, { answer: 'replace', state: 'held' }]]])
    const CHANGED = 'This download has changed since you looked. Look again, then answer.'
    const polled = globalThis.__replace.listed
    answers.at(-1).reject(new ApiError(409, CHANGED, 'POST /download/jobs/53/replacement failed', false, null, null, '/download/jobs/53/replacement'))
    await settle()
    state = look()
    check('the server\'s refusal of a row that changed: its own sentence on the row, the button free - and the jobs asked for again at once',
      [state.retryProblems.get(53)?.text, [...state.answering], globalThis.__replace.listed > polled], [CHANGED, [], true])
    check('...drawn as the row\'s problem, as written',
      V.requestsView({ jobs: state.jobs, pending: [], speeds: new Map(), cancelling: new Set(), retrying: new Set(), retryingSame: new Set(), retryProblems: state.retryProblems, answering: state.answering }, NOW).sections.attention[0].problem, CHANGED)

    //? the request itself, from the real api/download.ts over a fetch that keeps what it was sent
    const fetched = []
    globalThis.fetch = (address, init) => { fetched.push([address, init]); return Promise.resolve({ ok: true, status: 200, json: () => Promise.resolve({ status: 'ok', answer: 'keep' }) }) }
    const Real = require(path.join(OUT, 'api/download.real.js'))
    await Real.answerReplacement(7, 'keep', { state: 'held', peer: 'bob' })
    await Real.answerReplacement(8, 'replace', { state: 'paused', peer: '' })
    check('the request: POST …/jobs/{id}/replacement with the answer and BOTH of what the row showed - always, even an empty peer',
      fetched.map(([address, init]) => [address.replace(/^.*\/download/, '/download'), init.method, JSON.parse(init.body)]),
      [['/download/jobs/7/replacement', 'POST', { answer: 'keep', state: 'held', peer: 'bob' }], ['/download/jobs/8/replacement', 'POST', { answer: 'replace', state: 'paused', peer: '' }]])
  }

  /* ========================================================================== */
  console.log('\nerrors: the server\'s refusals, in its own words')
  {
    const refusal = (status, detail, why) => new ApiError(status, detail, 'x failed', false, null, why ?? null, '/download/find')
    const say = (error, admin) => E.errorWords(error, { service: 'downloads', failed: "That didn't work.", admin })
    const BUSY = "This album's songs are being replaced just now. Try again in a minute."
    const CANT = "This server can't check FLAC files, so it can't look for another copy."
    check('an album being replaced, to an editor (409): as written', [say(refusal(409, BUSY), false).text, say(refusal(409, BUSY), true).text], [BUSY, BUSY])
    //? the server's own `why` (src/routes/download.py _replacing)
    const WHY = "deadwax is running without numpy, so it can't check what a file's sound holds"
    const listener = say(refusal(503, CANT, WHY), false)
    const admin = say(refusal(503, CANT, WHY), true)
    check('a server that can\'t check FLACs (503, explained): its sentence for anyone, the missing libraries only for whoever runs deadwax',
      [listener.text.startsWith(CANT), /numpy/.test(listener.text + (listener.detail ?? '')), admin.text.startsWith(CANT), /numpy/.test(admin.text + (admin.detail ?? ''))], [true, false, true, true])
    const first = 'Apply a release first: this album isn\'t matched to a release, so deadwax can\'t tell which copy to look for.'
    check('no release to look for (400): as written', say(refusal(400, first), false).text, first)
  }

  console.log(failures ? `\n${failures} FAILED` : '\nall passed')
  process.exit(failures ? 1 : 0)
}

main().catch((error) => { console.error(error); process.stderr.write(String(error?.stack ?? error) + '\n'); process.exit(1) })

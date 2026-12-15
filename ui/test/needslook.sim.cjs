/**
 * Needs a look (2.0.0-player.25) - the review queue in the app (a phone's too since 2.0.0-player.47): the pure rules in
 * lib/needsLook.ts, and the page itself (app/NeedsALook.tsx), compiled with the repo's TypeScript and
 * rendered by the small stand-in for Preact the other page sims use (group.sim, artist.sim).
 *
 * What it pins:
 *
 *  - THE LIST is metadataQueue.ts's queueAlbums - the same function and order as the main page (new
 *    imports first, worst first, then alphabetical) - and the facets: All N, Newly added N only when
 *    there is one, one chip per kind of issue with albums, the most first. A facet that has emptied
 *    shows All. The page's All count is summaryTotal, which is what the badge's route counts (the
 *    Python side: tests/test_queue_summary.py).
 *  - THE SESSION: begun at the clicked row with the list as shown; nothing moves while it lasts - a
 *    fixed, ignored or deleted album stays in its row saying which, a renamed one followed by path;
 *    stepping away from an album marks it reviewed (never one deleted), and asks the count again;
 *    an album gone when stepped to ends it; it ends as the panel closes or the facet changes, its
 *    rows held until a fresh scan lands, the list then worked out again.
 *  - THE PAGE: the spinner, the problem, a failed read with Try again, "Nothing needs a look", the
 *    quiet "Checking the library…" in a line that is always there, the selected row (Explorer's look
 *    and aria-current), what the panel is asked for (the folder, the queue's place, read again only
 *    for a session's first album), its own count standing in for the server's only while it shows
 *    with a real scan and no session - and for anyone deadwax says isn't its admin a note, with nothing
 *    asked (2.0.0-player.47: the page is told `admin`, never the frame - a phone draws it as a desktop
 *    does; until then a phone drew a note pointing at the main page).
 *  - AFTER REVIEW: the ending's scan asked only once the album left has been noted reviewed (go()'s
 *    ending too); its rows held, aria-disabled and refusing a click, until no read is still out (a
 *    superseded read answering doesn't end it); the chips held for the session and its ending; a facet
 *    not reset on a SAVED scan; disc_label before the edition; a failed cover's plain tile; Try again
 *    aria-disabled and refused while a read is out; a write about a path two rows share (merged disc
 *    folders) the current row's.
 *  - REFRESH (3.0.9): a button in the page's bar after the back link, reading the library again underneath
 *    (never a rescan); aria-disabled and refused while a read is out and while a session lasts; there
 *    over an empty list and a failed read; absent for someone the page refuses.
 *  - IGNORES THAT CAN'T BE SAVED (2.0.0-player.42): warned of, in the page, as the main page's queue
 *    warns, when the library's answer (review_tracking_enabled) or the count's (tracking_enabled) says
 *    deadwax has no job store - never on a phone, never before either has said so.
 *  - NOT IN NAVIDROME (2.0.0-player.46): what the page says about the albums' check against Navidrome
 *    (lib/needsLook.ts's navidromeNote - not set up, failed, was scanning, not answered yet), said in the
 *    status line that is always there once the disk's read is in - one line, its whole in the title - so
 *    nothing above the list comes or goes in any state, mid-session included; never over no library nor
 *    on a phone; the page's own line naming such albums; a folder Navidrome doesn't list as a row like
 *    any other - its chip and facet in the server's words, the facet to the address, the Edit panel on
 *    its folder; and the gate's words (app/NeedsNavidrome.tsx, compiled with the page): deadwax needs
 *    Navidrome for the library, set up in deadwax's settings.
 *  - THE AUDIO CHECK'S EVIDENCE (3.0.10): a row with Looks Like a Lossy Copy, 24-Bit in Name Only or Looks
 *    Upsampled outstanding draws that album's own sentence (the server's, lib/audioCheck.ts) as a line of
 *    the row's own after its names and chips (which such a row wraps as one line) - one each, none for an issue marked fine, none on a marked row, none made up
 *    when the server sent none - and every other row has the children it had; the Edit panel's issue line
 *    reads the same rule (evidence in the hint's place, the hint still the title); the scan's audio_check
 *    reaches the library's hook.
 *  - IGNORED (2.0.0-player.66): the last chip, only when an album has an accepted issue and none
 *    outstanding, counting only those, never in All's count or the badge's; its rows drawn as the others
 *    with a quiet "Ignored" word; a row opens Edit, and an Un-ignore brings the album back to All.
 *  - THE COUNT'S STORE: the real app/useQueueSummary.ts against a faked deadwax - one request out and
 *    exactly one more, a failure keeping the last number (null with none), the page's count first;
 *    whether ignores can be kept, and useQueueTracking's caller told to draw again as an answer lands
 *    (a caller gone told nothing more).
 *  - THE LIBRARY'S HOOK: the real hooks/useLibrary.ts against a faked loadScan, under a stand-in for
 *    Preact's hooks that keeps their state - the answer's navidrome_check reaching navidromeCheck (the
 *    saved scan's, then the disk's; null from an answer that says nothing of it), and
 *    review_tracking_enabled reaching reviewTracking: the page above is handed a library object, so
 *    only this says the hook passes them on (review: setting it to null passed every other check).
 *
 * Run it with:  node ui/test/needslook.sim.cjs   (TMPDIR somewhere writable inside a sandbox)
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

/* ===== the pure rules ===== */

const OUT = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-needslook-')))
execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
  'src/lib/needsLook.ts', '--outDir', OUT, '--module', 'commonjs', '--target', 'es2022',
  '--skipLibCheck', '--moduleResolution', 'node',
], { cwd: UI, stdio: 'inherit' })
const N = require(path.join(OUT, 'lib/needsLook.js'))
const Q = require(path.join(OUT, 'lib/metadataQueue.js'))

const TYPES = {
  no_release: { label: 'no release', hint: 'Not matched to a MusicBrainz release.', severity: 3 },
  no_art: { label: 'no cover', hint: 'No cover art saved with the album.', severity: 1 },
  misfiled: { label: 'folder off-convention', hint: 'The folder is not named as deadwax would.', severity: 2 },
  not_in_navidrome: { label: 'Not in Navidrome', hint: "Navidrome doesn't list this album, so the app can't show or play it.", severity: 2 },
}
const album = (path, more = {}) => ({
  path, artist: path.split('/')[0], album: path.split('/')[1], edition: '', art: 'file', art_mtime: 1,
  issues: [], ignored_issues: [], needs_attention: false, severity: 0, imported: false, reviewed: false, ...more,
})
const issues = (codes, more = {}) => ({ issues: codes, needs_attention: codes.length > 0, severity: Math.max(0, ...codes.map((c) => TYPES[c].severity)), ...more })

const RIP = album('Old Rips/Third rip', issues(['no_release', 'misfiled', 'no_art'], { art: '' }))
const COVERLESS = album('Portishead/Dummy (1994)', issues(['no_art'], { art: '' }))
const IGNORED = album('Bootlegs/Live 1998', { ...issues(['no_release']), ignored_issues: ['no_release'], needs_attention: false, severity: 0 })
const NEW_CLEAN = album('Tame Impala/Currents (2015)', { imported: true })
const NEW_BROKEN = album('Ye/BULLY (2025)', { ...issues(['misfiled']), imported: true })
const SEEN = album('Ye/Donda (2021)', { imported: true, reviewed: true })
const CLEAN = album('Pink Floyd/Wish You Were Here (1975)')
const LIBRARY = [CLEAN, RIP, COVERLESS, IGNORED, NEW_CLEAN, NEW_BROKEN, SEEN]
const paths = (albums) => albums.map((one) => one.path)

console.log('\nthe list and its facets')
{
  check('the list is queueAlbums: new imports first, then worst first, then alphabetical',
    paths(N.facetAlbums(LIBRARY, null)), paths(Q.queueAlbums(LIBRARY, null)))
  check('...which is: the two new imports, the rip, the coverless album', paths(N.facetAlbums(LIBRARY, null)),
    ['Ye/BULLY (2025)', 'Tame Impala/Currents (2015)', 'Old Rips/Third rip', 'Portishead/Dummy (1994)'])
  const chips = N.facets(LIBRARY, TYPES)
  check('the chips: All, Newly added, then each issue with albums - the most first, then by label',
    chips.map((chip) => [chip.id, chip.label, chip.count]),
    [[null, 'All', 4], ['new', 'Newly added', 2], ['misfiled', 'folder off-convention', 2], ['no_art', 'no cover', 2], ['no_release', 'no release', 1], ['ignored', 'Marked fine', 1]])
  check('...each issue chip carrying its hint, for its title', chips.slice(2, 5).map((chip) => chip.hint), [TYPES.misfiled.hint, TYPES.no_art.hint, TYPES.no_release.hint])
  check('Newly added only when there is one', N.facets([RIP, COVERLESS], TYPES).map((chip) => chip.id), [null, 'no_art', 'misfiled', 'no_release'])
  check('an ignored issue is not an issue chip, nor counted in All', N.facets([IGNORED], TYPES).map((chip) => [chip.id, chip.count]), [[null, 0], ['ignored', 1]])
  check('Newly added lists the new imports, in the list\'s order', paths(N.facetAlbums(LIBRARY, N.NEW_FACET)), ['Ye/BULLY (2025)', 'Tame Impala/Currents (2015)'])
  check('an issue lists the albums with it outstanding, as queueAlbums does', paths(N.facetAlbums(LIBRARY, 'no_art')), paths(Q.queueAlbums(LIBRARY, 'no_art')))
  check('the page\'s All count is the badge\'s count over the same albums', [N.summaryTotal(LIBRARY), chips[0].count, Q.queueAlbums(LIBRARY, null).length], [4, 4, 4])
  check('a facet with albums shows; one that has emptied, or was never there, falls back to All',
    [N.facetShown(chips, 'no_art'), N.facetShown(N.facets([RIP], TYPES), 'new'), N.facetShown(chips, 'nonsense'), N.facetShown(chips, null)],
    ['no_art', null, null, null])
  {
    //? (2.0.8) the stored ignores can name a problem since fixed: marked fine for no cover, then a cover got
    const fixedSince = { ...IGNORED, issues: ['misfiled'], ignored_issues: ['misfiled', 'no_art'] }
    check('Marked fine names only what the album still has - not a cover got since', Q.markedFineIssues(fixedSince), ['misfiled'])
    check('...and nothing when every marked problem has gone', Q.markedFineIssues({ ...IGNORED, issues: [], ignored_issues: ['no_art'] }), [])
    const editor = fs.readFileSync(path.join(UI, 'src/components/MetadataEditor.tsx'), 'utf8')
    const page = fs.readFileSync(path.join(UI, 'src/app/NeedsALook.tsx'), 'utf8')
    check('Edit album\'s "Marked fine: …" line and Needs a look\'s chip title both say markedFineIssues, never the stored list',
      [/Marked fine: \{markedFine\.map\(/.test(editor), /const markedFine = markedFineIssues\(album\)/.test(editor),
       /album\.ignored_issues\.map\(/.test(editor), /markedFineIssues\(album\)\.map\(/.test(page)],
      [true, true, false, true])
    //? (review) and whether the box is drawn at all: a stored ignore whose problem has gone draws no empty box
    check('Edit album\'s issues box is drawn on what it will show (issues, markedFine), never the stored ignore list',
      [/\(issues\.length > 0 \|\| markedFine\.length > 0\) && \(\s*<div id="metadata-issues">/.test(editor), /album\.ignored_issues\.length/.test(editor)],
      [true, false])
  }
  check('a count for VoiceOver', [N.needsLookLabel('Needs a look', 3), N.needsLookLabel('Needs a look', 1), N.needsLookLabel('Needs a look', 0), N.needsLookLabel('Needs a look', null)],
    ['Needs a look, 3 albums', 'Needs a look, 1 album', 'Needs a look', 'Needs a look'])
}

console.log('\nIgnored (2.0.0-player.66): the albums whose every issue was accepted, as a view')
{
  //? accepted, but something else outstanding: in the queue, not Ignored
  const HALF = album('Bootlegs/Live 1999', { ...issues(['no_release', 'no_art']), ignored_issues: ['no_art'] })
  //? the issue it accepted has gone since (a cover found): nothing accepted is found on it now
  const STALE = album('Bootlegs/Live 1997', { ignored_issues: ['no_art'] })
  //? Not in Navidrome accepted with "It's fine as it is": the folder G1 was about
  const UNLISTED = album('Aphex Twin/Unlisted (1999)', { ...issues(['not_in_navidrome', 'no_art']), ignored_issues: ['not_in_navidrome', 'no_art'], needs_attention: false, severity: 0 })
  check('nothing ignored: no Ignored chip', N.facets([RIP, COVERLESS, NEW_CLEAN, CLEAN], TYPES).some((chip) => chip.id === N.IGNORED_FACET), false)
  const chips = N.facets([...LIBRARY, HALF, STALE, UNLISTED], TYPES)
  check('Ignored is the last chip, its title the spec\'s words', [chips.at(-1).id, chips.at(-1).label, chips.at(-1).hint],
    ['ignored', 'Marked fine', "Albums you marked fine as they are, with \u201cIt's fine as it is\u201d"])
  check('...counting only albums with an accepted issue and nothing outstanding (not HALF, not STALE)',
    [chips.at(-1).count, [IGNORED, HALF, STALE, UNLISTED, CLEAN].map(N.isIgnoredOnly)], [2, [true, false, false, true, false]])
  check('...never in All\'s count nor the badge\'s: both count HALF (outstanding), neither IGNORED nor UNLISTED',
    [chips[0].count, N.summaryTotal([...LIBRARY, HALF, STALE, UNLISTED])], [5, 5])
  check('...its list alphabetical, artist then album', paths(N.facetAlbums([...LIBRARY, HALF, STALE, UNLISTED], N.IGNORED_FACET)),
    ['Aphex Twin/Unlisted (1999)', 'Bootlegs/Live 1998'])
  check('...a facet the address can name while it has albums; falling back to All once it has none',
    [N.facetShown(chips, N.IGNORED_FACET), N.facetShown(N.facets([RIP], TYPES), N.IGNORED_FACET)], ['ignored', null])
  check('...not an issue code the scan can send', [N.IGNORED_FACET in TYPES, /^[a-z]+$/.test(N.IGNORED_FACET), N.IGNORED_FACET !== N.NEW_FACET], [false, true, true])
}

console.log('\nNot in Navidrome (2.0.0-player.46): what the page says about the check, once')
{
  const unset = { state: 'unset', problem: null }
  const failed = { state: 'failed', problem: "Navidrome couldn't be reached at http://navidrome:4533: refused" }
  const scanning = { state: 'scanning', problem: null }
  const waiting = { state: 'checking', problem: null }
  const listed = { state: 'listed', problem: null }
  check('checked, or nothing said at all: nothing to say', [N.navidromeNote(listed), N.navidromeNote(null)], [null, null])
  check('not set up: said, with where to set it up', [N.navidromeNote(unset), /no album is checked/.test(N.NAVIDROME_UNSET), /Server settings \(Connections\)/.test(N.NAVIDROME_UNSET)],
    [N.NAVIDROME_UNSET, true, true])
  check('failed: why, as deadwax said it', [N.navidromeNote(failed), /^Couldn't ask Navidrome which albums it has: Navidrome couldn't be reached/.test(N.navidromeFailed(failed.problem))],
    [N.navidromeFailed(failed.problem), true])
  check('...a failure with no words still says something', N.navidromeFailed(null), "Couldn't ask Navidrome which albums it has - try again in a minute.")
  //? (2.0.8, UX batch 5) Navidrome's own words only for whoever runs deadwax - its address is nothing anyone else can act on
  check('...and only whoever runs deadwax reads Navidrome\'s own words', [N.navidromeNote(failed, false), N.navidromeNote(failed, true) === N.navidromeFailed(failed.problem)],
    ["Couldn't ask Navidrome which albums it has - try again in a minute.", true])
  check('scanning, or not answered yet: said', [N.navidromeNote(scanning), N.navidromeNote(waiting)], [N.NAVIDROME_SCANNING, N.NAVIDROME_WAITING])
  check('...the scan in the past tense - still true once it has ended, with nothing reading again on its own',
    [/^Navidrome was scanning when last asked/.test(N.NAVIDROME_SCANNING), /is scanning/.test(N.NAVIDROME_SCANNING)], [true, false])
  check('the page\'s own line names the albums Navidrome doesn\'t list - and says what to do (2.0.8)', [/albums Navidrome doesn't list/.test(N.NEEDS_LOOK_LINE), /Open one to fix it, or to mark it fine as it is\.$/.test(N.NEEDS_LOOK_LINE), /want attention|filed/.test(N.NEEDS_LOOK_LINE)], [true, true, false])
  check('(2.1.31) without Edit albums the line promises neither a fix nor marking fine - only seeing and deleting',
    [/albums Navidrome doesn't list/.test(N.NEEDS_LOOK_LINE_NO_EDIT), /fix it|mark it fine/.test(N.NEEDS_LOOK_LINE_NO_EDIT),
      /Open one to see what it has, or to delete it\.$/.test(N.NEEDS_LOOK_LINE_NO_EDIT)], [true, false, true])
}

console.log('\nthe session')
{
  const list = N.facetAlbums(LIBRARY, null)
  const begun = N.startSession(list, RIP.path, null)
  check('begun on the clicked row, the list as shown, in its order', [begun.index, begun.rows.map((row) => row.path), begun.facet],
    [2, paths(list), null])
  check('a row not listed begins nothing', N.startSession(list, CLEAN.path, null), null)

  const fixed = { ...RIP, issues: [], needs_attention: false, severity: 0, release_mbid: 'x' }
  const ignored = { ...RIP, ignored_issues: ['no_release', 'misfiled', 'no_art'], needs_attention: false }
  const half = { ...RIP, issues: ['no_art'] }
  check('a mark: every issue gone is Fixed; gone with some accepted, Ignored; something left, none',
    [N.markFor(RIP, fixed), N.markFor(RIP, ignored), N.markFor(RIP, half)], ['fixed', 'ignored', null])
  check('...and a clean new import had nothing to fix: no mark', N.markFor(NEW_CLEAN, { ...NEW_CLEAN, reviewed: true }), null)

  const renamed = { ...fixed, path: 'Portishead/Third (2008)' }
  const after = N.rowChanged(begun, { from: RIP.path, album: renamed, deleted: false })
  check('a write: the row followed to its new path, marked, in its place - nothing else moved',
    [after.rows.map((row) => row.path), after.rows[2].mark, after.rows[2].listed.path, after.index],
    [['Ye/BULLY (2025)', 'Tame Impala/Currents (2015)', 'Portishead/Third (2008)', 'Portishead/Dummy (1994)'], 'fixed', RIP.path, 2])
  check('...a delete marks it Deleted', N.rowChanged(begun, { from: COVERLESS.path, album: null, deleted: true }).rows[3].mark, 'deleted')
  check('...a write to an album not in the session changes nothing', N.rowChanged(begun, { from: 'Elsewhere/X', album: CLEAN, deleted: false }), begun)

  const there = () => true
  check('stepping to the row it is on, or past either end: nothing', [N.stepTarget(begun, 2, there), N.stepTarget(begun, -1, there), N.stepTarget(begun, 4, there)].map((t) => t.kind), ['stay', 'stay', 'stay'])
  const next = N.stepTarget(after, 3, there)
  check('stepping on: the album left is marked reviewed - by the path it has now', [next.kind, next.leaving, next.session.index], ['step', 'Portishead/Third (2008)', 3])
  const gone = N.rowChanged(after, { from: 'Portishead/Third (2008)', album: null, deleted: true })
  check('...never one deleted here', N.stepTarget(gone, 3, there).leaving, null)
  check('an album deleted here, stepped to: the session ends', N.stepTarget(N.rowChanged(begun, { from: COVERLESS.path, album: null, deleted: true }), 3, there),
    { kind: 'end', leaving: RIP.path })
  check('...and one gone from the scan (deleted outside)', N.stepTarget(begun, 3, (p) => p !== COVERLESS.path).kind, 'end')
  check('...but one a write has told of is there, whatever an older scan says (a rename)',
    N.stepTarget({ ...after, index: 3 }, 2, (p) => p !== 'Portishead/Third (2008)').kind, 'step')
  check('the album to mark as the session ends: the one on, unless deleted', [N.leavingAtEnd(after), N.leavingAtEnd(gone)], ['Portishead/Third (2008)', null])

  //? a set kept one folder per disc: both listed; the first renamed to the release's folder, the
  //? second merged into it - two rows, one path. A write from the second's panel is the second's.
  const DISCS = album('Radiohead/In Rainbows (2007)', issues(['misfiled']))
  const DISC4 = album('Radiohead/In Rainbows (Disc 4)', issues(['misfiled']))
  const MERGED = 'Radiohead/In Rainbows (2007) [Discbox]'
  let set = N.startSession([DISCS, DISC4], DISCS.path, null)
  set = N.rowChanged(set, { from: DISCS.path, album: { ...DISCS, path: MERGED, issues: [] }, deleted: false })
  set = { ...set, index: 1 }
  set = N.rowChanged(set, { from: DISC4.path, album: { ...DISC4, path: MERGED, issues: [] }, deleted: false })
  check('two rows come to one path (a disc folder merged into the other\'s)', set.rows.map((row) => row.path), [MERGED, MERGED])
  const dropped = N.rowChanged(set, { from: MERGED, album: null, deleted: true })
  check('...a delete from the current row\'s panel marks THAT row, not the first with the path', dropped.rows.map((row) => row.mark), ['fixed', 'deleted'])
  check('...so stepping on reviews nothing deleted', N.stepTarget(dropped, 0, there).leaving, null)
  check('...a write about a path the current row hasn\'t still finds its row', N.rowChanged({ ...set, index: 0 }, { from: MERGED, album: null, deleted: true }).rows.map((row) => row.mark), ['deleted', 'fixed'])
}

/* ===== the page itself: app/NeedsALook.tsx, rendered ===== */

const PAGE = fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-needslook-page-'))
execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
  'src/app/NeedsALook.tsx', 'src/app/NeedsNavidrome.tsx', '--rootDir', 'src', '--outDir', PAGE,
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
  render.unmount = () => { for (const s of root.slots) if (s && typeof s.cleanup === 'function') s.cleanup() }
  return render
}
`)

const write = (file, body) => fs.writeFileSync(path.join(PAGE, file), body)
//? the main page's hook, as the test says it stands; the queue's calls, kept
write('hooks/useLibrary.js', `exports.useLibrary = (enabled) => { globalThis.__page.enabled.push(enabled); return globalThis.__page.library }\n`)
write('api/library.js', `exports.markReviewed = (path) => {
  const W = globalThis.__page
  W.reviewed.push(path)
  //? held: the note not written yet, to see what waits for it
  return W.holdMarks ? new Promise((resolve) => W.marks.push(() => resolve({ reviewed: true }))) : Promise.resolve({ reviewed: true })
}
`)
write('app/useQueueSummary.js', `
exports.useQueueTracking = () => globalThis.__page.tracking
exports.askQueueSummary = () => { globalThis.__page.asked++ }
exports.setPageQueueCount = (count) => { globalThis.__page.counts.push(count) }
`)
write('app/useSheet.js', `exports.takeOpener = (event) => event?.currentTarget ?? null\n`)
write('player/icons.js', `exports.ChevronLeftIcon = function Icon() { return null }\n`)

const W = globalThis.__page = { enabled: [], reviewed: [], asked: 0, counts: [], reloads: [], library: null, holdMarks: false, marks: [], tracking: null }
function libraryOf(albums, more = {}) {
  W.library = {
    albums, issueTypes: TYPES, problem: null, error: null, loading: false, loaded: true, stale: false, reviewTracking: true,
    reload: (force) => new Promise((resolve) => W.reloads.push({ force, resolve })), ...more,
  }
}
function reset() {
  W.enabled.length = 0; W.reviewed.length = 0; W.asked = 0; W.counts.length = 0; W.reloads.length = 0
  W.holdMarks = false; W.marks.length = 0; W.tracking = null
}

const hooks = require(path.join(PAGE, 'node_modules/preact/hooks.js'))
const { NeedsALook } = require(path.join(PAGE, 'app/NeedsALook.js'))
const R = require(path.join(PAGE, 'lib/appRoutes.js'))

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
const rowButtons = () => classed('app-queue-row')
const rowAlbums = () => classed('app-queue-album').map(words)
const rowMarks = () => rowButtons().map((row) => words(find(byClass('app-queue-mark'), row)[0]) || null)
const facetChips = () => classed('app-queue-facet').map((chip) => [words(chip), chip.props['aria-pressed']])
const click = (node) => node.props.onClick({ currentTarget: { focus() {}, tag: words(node) } })

function mount(props = {}) {
  const render = hooks.root(NeedsALook)
  const edits = [], facetsAsked = [], closes = []
  const all = {
    admin: true, shown: true, facet: null, editing: null, backLabel: 'You', onBack() {},
    onFacet: (facet) => facetsAsked.push(facet),
    onEdit: (request, opener) => { edits.push({ request, opener }); all.editing = request.folder },
    onCloseEdit: () => { closes.push(true); all.editing = null },
    ...props,
  }
  const draw = (more = {}) => {
    Object.assign(all, more)
    //? (2.0.0-player.61) the page is told `allowed` - Look after the library, which an admin has
    all.allowed = all.admin
    tree = render(all)
    render.commit()
    tree = render(all)
    render.commit()
    return tree
  }
  return { draw, all, edits, facetsAsked, closes, unmount: () => render.unmount() }
}

async function page() {
  console.log('\nthe page: not the admin, a note - and nothing asked')
  {
    reset()
    libraryOf(LIBRARY)
    const refused = mount({ admin: false })
    refused.draw()
    check('the note, and no link out (the phone\'s pointer at the main page went in 2.0.0-player.47)',
      [words(classed('app-placeholder-text')[0]), find((node) => node.type === 'a').length], [R.MANAGING_ADMINS_ONLY, 0])
    check('...the library never read, no row, no count, nothing reviewed', [W.enabled.every((on) => on === false), rowButtons().length, W.counts.every((c) => c === null), W.reviewed, W.asked],
      [true, 0, true, [], 0])
    check('...and no Refresh (3.0.9): there is nothing of theirs to read', classed('app-queue-refresh').length, 0)
    //? the page knows no frame: what was a desktop's is drawn for the admin, whatever App might hand it
    refused.draw({ admin: true, desktop: false })
    check('...the admin, told nothing of the frame: the page, read, its rows drawn', [W.enabled.at(-1), rowButtons().length > 0, classed('app-placeholder-text').length], [true, true, 0])
  }

  console.log('\nthe page: its states')
  {
    reset()
    libraryOf([], { loaded: false })
    const one = mount()
    one.draw()
    check('until the first answer: the spinner, nothing else', [classed('pl-spinner').length, rowButtons().length, classed('app-queue-facets').length], [1, 0, 0])
    check('...the library read once it shows', W.enabled.at(-1), true)

    libraryOf([], { problem: 'LIBRARY_PATH is not set' })
    one.draw()
    check('LIBRARY_PATH not set: said plainly, as the scan said it', words(classed('app-queue-state')[0]), 'LIBRARY_PATH is not set')

    libraryOf([], { error: 'HTTP 502' })
    one.draw()
    const retry = find((node) => node.type === 'button' && words(node) === 'Try again')[0]
    check('a failed read with nothing to show: said, with Try again', [words(classed('app-queue-state')[0]).includes('HTTP 502'), !!retry], [true, true])
    //? (2.0.8, UX batch 5) in words (lib/errorWords.ts): the sentence for anyone, the read's own words only for whoever runs
    //? deadwax - it was "deadwax couldn't read the library: HTTP 502" for everyone
    check('...in a sentence, its own words under it for whoever runs deadwax', words(classed('app-queue-state')[0]), "Couldn't read the library.HTTP 502Try again")
    {
      const Access = require(path.join(PAGE, 'app/access.js'))
      Access.noteAccess({ auth: 'on', user: 'ann', admin: false, permissions: ['request', 'library'] })
      one.draw()
      check('...and for someone with Look after the library alone, the sentence and the tell - never the read\'s words',
        words(classed('app-queue-state')[0]), "Couldn't read the library. If it keeps happening, tell whoever runs deadwax.Try again")
      Access.forgetAccess()
      one.draw()
    }
    click(find((node) => node.type === 'button' && words(node) === 'Try again')[0])
    check('...which reads the library again', W.reloads.length, 1)

    libraryOf([CLEAN, SEEN])
    one.draw()
    check('nothing outstanding: "Nothing needs a look."', [words(classed('app-queue-state')[0]), rowButtons().length, facetChips()], ['Nothing needs a look.', 0, [['All 0', true]]])

    libraryOf(LIBRARY, { stale: true })
    one.draw()
    check('the saved scan shown: the rows at once, and the quiet line', [rowAlbums().length, words(classed('app-queue-checking')[0])], [4, 'Checking the library…'])
    libraryOf(LIBRARY)
    one.draw()
    check('...the real scan in: the line still there, saying nothing - so no row moves', [classed('app-queue-checking').length, words(classed('app-queue-checking')[0])], [1, ''])
  }

  console.log('\nthe page: the list, its facets, and its count')
  {
    reset()
    libraryOf(LIBRARY)
    const one = mount()
    one.draw()
    check('the rows in queueAlbums\' order', rowAlbums(), ['BULLY (2025)', 'Currents (2015)', 'Third rip', 'Dummy (1994)'])
    check('the facets, All pressed', facetChips(), [['All 4', true], ['Newly added 2', false], ['folder off-convention 2', false], ['no cover 2', false], ['no release 1', false], ['Marked fine 1', false]])
    check('...Marked fine titled with what it lists', classed('app-queue-facet').at(-1).props.title, "Albums you marked fine as they are, with \u201cIt's fine as it is\u201d")
    check('...and no Ignored row in All - the album is out of the queue', rowAlbums().includes('Live 1998'), false)
    const rip = rowButtons()[2]
    check('a row: New for a new import, its outstanding issues as chips, each titled with its hint, the plain tile with no cover',
      [find(byClass('app-queue-chip'), rowButtons()[0]).map(words), find(byClass('app-queue-chip'), rip).map((chip) => [words(chip), chip.props.title]), find(byClass('is-empty'), rip).length],
      [['New', 'folder off-convention'], [['no release', TYPES.no_release.hint], ['folder off-convention', TYPES.misfiled.hint], ['no cover', TYPES.no_art.hint]], 1])
    check('...and the folder\'s cover through the art route where it has one', find((node) => node.type === 'img', rowButtons()[1])[0].props.src,
      '/deadwax/library/art?album=Tame%20Impala%2FCurrents%20(2015)&v=1')
    check('its count stands in for the server\'s: shown, a real scan, no session', W.counts.at(-1), 4)
    click(find((node) => byClass('app-queue-facet')(node) && words(node).startsWith('no cover'))[0])
    check('a facet chosen: the address told', one.facetsAsked, ['no_art'])
    one.draw({ facet: 'no_art' })
    check('...the list narrowed, the chip pressed', [rowAlbums(), facetChips()[3]], [['Third rip', 'Dummy (1994)'], ['no cover 2', true]])
    one.draw({ facet: 'misfiled' })
    libraryOf([RIP, COVERLESS].map((one) => ({ ...one, issues: one.issues.filter((c) => c !== 'misfiled') })))
    one.draw()
    check('a facet that has emptied: All shown, and the address told', [facetChips()[0], one.facetsAsked.at(-1)], [['All 2', true], null])
    one.draw({ shown: false })
    check('hidden: the count is the server\'s again', W.counts.at(-1), null)
    const reads = W.reloads.length
    one.draw({ shown: true })
    check('shown again later: the library read again underneath, once', W.reloads.length - reads, 1)
  }
  {
    //? a facet that empties while the page is HIDDEN (its read landing under another tab): the router
    //? rewrites the tab that shows, so the address is told only once the page shows again
    reset()
    libraryOf(LIBRARY)
    const hid = mount({ facet: 'misfiled' })
    hid.draw()
    hid.draw({ shown: false })
    libraryOf([RIP, COVERLESS].map((one) => ({ ...one, issues: one.issues.filter((c) => c !== 'misfiled') })))
    hid.draw()
    check('a facet emptied while hidden: the address not told yet', hid.facetsAsked, [])
    hid.draw({ shown: true })
    check('...shown again: the address says All', hid.facetsAsked, [null])

    //? gone with NO session (back from a real scan): the page's count cleared, the server's again
    reset()
    libraryOf(LIBRARY)
    const gone = mount()
    gone.draw()
    check('a real scan, no session: the page\'s count', W.counts.at(-1), 4)
    gone.unmount()
    check('...the page gone (back) with no session: the count the server\'s again', W.counts.at(-1), null)
  }

  console.log('\nthe page: the audio check\'s evidence (3.0.10)')
  {
    reset()
    const AUDIO_TYPES = {
      ...TYPES,
      looks_lossy: { label: 'Looks Like a Lossy Copy', hint: "At least half of this album's songs stop dead at a frequency where MP3 and AAC encoders cut the sound off.", severity: 2 },
      padded_24bit: { label: '24-Bit in Name Only', hint: "At least half of this album's songs say they are 24-bit and use no more than 16 of the bits.", severity: 1 },
      looks_upsampled: { label: 'Looks Upsampled', hint: "At least half of this album's songs have a hi-res sample rate and hold nothing above what a CD holds.", severity: 1 },
    }
    const LOSSY_WORDS = "9 of 11 songs have nothing above 16.0 kHz. An MP3 of about 128 kbps stops there; a CD rip doesn't."
    const PADDED_WORDS = 'Every song uses only 16 of its 24 bits: a 16-bit file padded out.'
    const UPSAMPLED_WORDS = 'Every song is 96 kHz with nothing above 22.0 kHz: a CD-rate file stretched.'
    const audio = (evidence) => ({ audio_check: { flacs: 11, checked: 11, unchecked: 0, judged: 11, unreadable: 0, lossy: 9, padded: 0, upsampled: 0, suspect: 9, borderline: 0, flagged: true, issues: Object.keys(evidence), evidence } })
    const of = (codes, more = {}) => ({ issues: codes, needs_attention: true, severity: 2, ...more })
    const LOSSY = album('Air/Moon Safari (1998)', { ...of(['looks_lossy', 'no_art']), art: '', ...audio({ looks_lossy: LOSSY_WORDS }) })
    const HIRES = album('Beck/Sea Change (2002)', { ...of(['padded_24bit', 'looks_upsampled']), ...audio({ padded_24bit: PADDED_WORDS, looks_upsampled: UPSAMPLED_WORDS }) })
    //? flagged, and its one issue marked fine: out of the queue's All, listed under Marked fine
    const ACCEPTED = album('Can/Tago Mago (1971)', { issues: ['looks_lossy'], ignored_issues: ['looks_lossy'], needs_attention: false, severity: 0, ...audio({ looks_lossy: LOSSY_WORDS }) })
    //? one issue of the check's marked fine, the other still asked about
    const HALF = album('Dead Can Dance/Aion (1990)', { ...of(['padded_24bit', 'looks_upsampled']), ignored_issues: ['padded_24bit'], ...audio({ padded_24bit: PADDED_WORDS, looks_upsampled: UPSAMPLED_WORDS }) })
    //? flagged by a server that sent no sentence for it; and an album the check says nothing of
    const BARE = album('Eno/Another Green World (1975)', { ...of(['looks_lossy']), audio_check: null })
    const PLAIN = album('Faust/IV (1973)', { ...of(['no_art']), art: '', ...audio({}) })
    libraryOf([LOSSY, HIRES, ACCEPTED, HALF, BARE, PLAIN], { issueTypes: AUDIO_TYPES })
    const one = mount()
    one.draw()
    const evidence = (row) => find(byClass('app-queue-evidence'), row).map(words)
    const rowOf = (name) => rowButtons()[rowAlbums().indexOf(name)]
    check('a row with Looks Like a Lossy Copy outstanding: what was measured on THAT album, the server\'s sentence, as a line of the row - its chips as they were',
      [evidence(rowOf('Moon Safari (1998)')), find(byClass('app-queue-chip'), rowOf('Moon Safari (1998)')).map((chip) => [words(chip), chip.props.title])],
      [[LOSSY_WORDS], [['Looks Like a Lossy Copy', AUDIO_TYPES.looks_lossy.hint], ['no cover', TYPES.no_art.hint]]])
    check('...text in the row, never a title: a line of the row\'s own after its names and chips - which are wrapped as one line, the names\' column left as it was - with no title of its own',
      (() => {
        const row = rowOf('Moon Safari (1998)')
        const kids = [].concat(row.props.children).flat(Infinity).filter(Boolean)
        const inLine = find(byClass('app-queue-main'), row)[0]
        const text = find(byClass('app-queue-text'), inLine)[0]
        const line = find(byClass('app-queue-evidence'), row)[0]
        return [
          row.props.class.split(' ').includes('has-evidence'),
          kids.map((kid) => kid.props.class),
          ['app-queue-cover', 'app-queue-text', 'app-queue-chips'].map((name) => find((node) => (node.props?.class ?? '').split(' ').includes(name), inLine).length),
          [].concat(text.props.children).flat().filter(Boolean).map((kid) => kid.props.class),
          find(byClass('app-queue-evidence'), inLine).length, line.type, line.props.title ?? null,
        ]
      })(), [true, ['app-queue-main', 'app-queue-evidence'], [1, 1, 1], ['app-queue-album', 'app-queue-artist'], 0, 'span', null])
    check('24-Bit in Name Only and Looks Upsampled together: a line each, in the issues\' order', evidence(rowOf('Sea Change (2002)')), [PADDED_WORDS, UPSAMPLED_WORDS])
    check('an issue marked fine draws no line, as it draws no chip - the one still asked about does', evidence(rowOf('Aion (1990)')), [UPSAMPLED_WORDS])
    check('a flagged album with no sentence sent: its chip alone - nothing made up', [evidence(rowOf('Another Green World (1975)')), find(byClass('app-queue-chip'), rowOf('Another Green World (1975)')).map(words)], [[], ['Looks Like a Lossy Copy']])
    check('any other row: nothing added - no wrapper, no class, the same children it had',
      [evidence(rowOf('IV (1973)')), find(byClass('app-queue-main'), rowOf('IV (1973)')).length, rowOf('IV (1973)').props.class,
        [].concat(find(byClass('app-queue-text'), rowOf('IV (1973)'))[0].props.children).flat().filter(Boolean).map((kid) => kid.props.class)],
      [[], 0, 'app-queue-row', ['app-queue-album', 'app-queue-artist']])
    check('...and none anywhere else in the list', classed('app-queue-evidence').length, 4)
    check('the wrapper is never app-queue-line - that class is the page\'s intro paragraphs\', whose colour and size a row\'s names would take (three rows with evidence here, one of them with two sentences)', [classed('app-queue-line').map((node) => node.type), classed('app-queue-main').map((node) => node.type)], [['p'], ['span', 'span', 'span']])
    click(find((node) => byClass('app-queue-facet')(node) && words(node).startsWith('Marked fine'))[0])
    one.draw({ facet: one.facetsAsked.at(-1) })
    check('under Marked fine: the album whose flag was accepted, and no evidence - it isn\'t being asked about', [rowAlbums(), classed('app-queue-evidence').length], [['Tago Mago (1971)'], 0])
    one.draw({ facet: null })
    //? a session: the row says what became of it, in the evidence's place
    click(rowOf('Moon Safari (1998)'))
    one.draw()
    check('...the open row still says it', evidence(rowOf('Moon Safari (1998)')), [LOSSY_WORDS])
    //? deleted in the panel: the row keeps the album as it was listed - its issues with it - and says Deleted
    one.edits.at(-1).request.onChange({ from: LOSSY.path, album: null, deleted: true, wrote: true })
    one.draw()
    check('a row the session has marked (Deleted, here): its mark, and no evidence under it', [rowMarks()[rowAlbums().indexOf('Moon Safari (1998)')], evidence(rowOf('Moon Safari (1998)'))], ['Deleted', []])
    one.unmount()

    //? the Edit panel's own list of what's wrong (components/MetadataEditor.tsx - too wide to draw here): the same rule
    const editor = fs.readFileSync(path.join(UI, 'src/components/MetadataEditor.tsx'), 'utf8')
    const issueLine = editor.slice(editor.indexOf('class="metadata-issue"'), editor.indexOf('class="metadata-issue"') + 700)
    check('the Edit panel\'s issue line: the album\'s evidence in the hint\'s place, the hint when there is none - and the hint still its title',
      [/title=\{issueTypes\[code\]\?\.hint\}/.test(issueLine), /\{audioEvidence\(album, code\) \?\? issueTypes\[code\]\?\.hint\}/.test(issueLine), /import \{ audioEvidence \} from '\.\.\/lib\/audioCheck'/.test(editor)],
      [true, true, true])
    const page = fs.readFileSync(path.join(UI, 'src/app/NeedsALook.tsx'), 'utf8')
    check('...and the row\'s lines from the same module', /import \{ evidenceLines \} from '\.\.\/lib\/audioCheck'/.test(page), true)
    const E = require(path.join(PAGE, 'lib/audioCheck.js'))
    check('the rule both read: an album\'s sentence for the check\'s three issues only; a row\'s lines for the OUTSTANDING ones',
      [E.audioEvidence(HIRES, 'padded_24bit'), E.audioEvidence(HIRES, 'no_art'), E.audioEvidence(BARE, 'looks_lossy'), E.audioEvidence(album('x/y'), 'looks_lossy'),
        E.evidenceLines(HIRES, ['looks_upsampled', 'no_art', 'padded_24bit']), E.evidenceLines(HIRES, []), E.evidenceLines(PLAIN, ['no_art'])],
      [PADDED_WORDS, null, null, null, [UPSAMPLED_WORDS, PADDED_WORDS], [], []])
  }

  console.log('\nthe page: Ignored (2.0.0-player.66) - a row opens Edit, where Un-ignore brings it back to All')
  {
    reset()
    libraryOf(LIBRARY)
    const one = mount({ facet: 'ignored' })
    one.draw()
    check('the Ignored facet: its album, the chip pressed', [rowAlbums(), facetChips().at(-1)], [['Live 1998'], ['Marked fine 1', true]])
    const word = find(byClass('is-ignored'), rowButtons()[0])
    check('...drawn as the others are, with a quiet Ignored word titled with what was accepted, and no issue chip',
      [word.map(words), word[0].props.title, find(byClass('app-queue-chip'), rowButtons()[0]).length], [['Marked fine'], 'Marked fine: no release', 1])
    check('...the count still All\'s, not Ignored\'s', W.counts.at(-1), 4)
    click(rowButtons()[0])
    one.draw()
    const opened = one.edits[0]
    check('a row clicked: the Edit panel on its folder, like any row', [opened.request.folder, opened.request.reread, opened.request.queue.total], [IGNORED.path, true, 1])
    //? Un-ignore in the panel: the issue outstanding again
    const back = { ...IGNORED, ignored_issues: [], needs_attention: true, severity: 3 }
    opened.request.onChange({ from: IGNORED.path, album: back, deleted: false, wrote: true })
    one.draw()
    check('...Un-ignore: the row in its place, its issue a chip again, the quiet word gone', [rowAlbums(), find(byClass('app-queue-chip'), rowButtons()[0]).map(words)],
      [['Live 1998'], ['no release']])
    one.draw({ editing: null })
    await settle()
    libraryOf(LIBRARY.map((one) => (one === IGNORED ? back : one)))
    W.reloads.shift().resolve([])
    await settle()
    one.draw()
    one.draw({ facet: one.facetsAsked.at(-1) ?? one.all.facet })
    check('...the session over and the scan in: Ignored emptied, so All - the album back in it, the address told',
      [facetChips()[0], rowAlbums().includes('Live 1998'), facetChips().some(([label]) => label.startsWith('Marked fine')), one.facetsAsked.at(-1)],
      [['All 5', true], true, false, null])
    check('...and the badge counts it again', W.counts.at(-1), 5)
  }
  {
    //? a new import whose every issue was accepted (Edit's "It's fine as it is" outside a session): in All
    //? because it is new, drawn there as before - New, no Ignored word; the word only under Ignored
    reset()
    const NEW_ACCEPTED = album('Ye/Vultures (2024)', { ...issues(['no_art']), ignored_issues: ['no_art'], needs_attention: false, severity: 0, imported: true })
    libraryOf([...LIBRARY, NEW_ACCEPTED])
    const all = mount()
    all.draw()
    const row = rowButtons()[rowAlbums().indexOf('Vultures (2024)')]
    check('a new import with every issue accepted, in All: New, and no Ignored word', [find(byClass('app-queue-chip'), row).map(words), find(byClass('is-ignored'), row).length], [['New'], 0])
    all.unmount()
    reset()
    libraryOf([...LIBRARY, NEW_ACCEPTED])
    const ign = mount({ facet: 'ignored' })
    ign.draw()
    check('...under Ignored: the quiet word', find(byClass('is-ignored'), rowButtons()[rowAlbums().indexOf('Vultures (2024)')]).map(words), ['Marked fine'])
  }

  console.log('\nthe page: a session')
  {
    reset()
    libraryOf(LIBRARY)
    const one = mount()
    one.draw()
    click(rowButtons()[2])
    one.draw()
    const first = one.edits[0]
    check('a row clicked: the panel asked for its folder, read again underneath, with the queue\'s place',
      [first.request.folder, first.request.reread, first.request.queue.position, first.request.queue.total, first.opener.tag.startsWith('Third rip')],
      [RIP.path, true, 3, 4, true])
    check('...the row Explorer\'s selection, aria-current', rowButtons().map((row) => [row.props.class.includes('is-current'), row.props['aria-current'] ?? null]),
      [[false, null], [false, null], [true, 'true'], [false, null]])
    check('...and the count the server\'s while the session lasts', W.counts.at(-1), null)
    {
      //? (3.0.9) Refresh while a session lasts: its read is the session's own, so the button is held
      const held = classed('app-queue-refresh')[0]
      const reads = W.reloads.length
      click(held)
      check('...Refresh held while it lasts: aria-disabled, and the tap refused', [held.props['aria-disabled'], W.reloads.length - reads], ['true', 0])
    }

    //? the album fixed, and re-filed, by the panel: its row in its place, saying so
    first.request.onChange({ from: RIP.path, album: { ...RIP, path: 'Portishead/Third (2008)', album: 'Third', issues: [], needs_attention: false }, deleted: false, wrote: true })
    libraryOf(LIBRARY.filter((one) => one !== RIP))
    one.draw()
    check('a write: the row says Fixed, in its place - the scan dropping it moves nothing', [rowAlbums(), rowMarks()],
      [['BULLY (2025)', 'Currents (2015)', 'Third', 'Dummy (1994)'], [null, null, 'Fixed', null]])
    check('...faded, its word not', rowButtons()[2].props.class.includes('is-done'), true)

    first.request.queue.onNext()
    one.draw()
    await settle()
    const second = one.edits[1]
    check('Next: the album left marked reviewed by its new path, the count asked again', [W.reviewed, W.asked], [['Portishead/Third (2008)'], 1])
    check('...the panel asked for the next folder, not read again, its place moved on', [second.request.folder, second.request.reread, second.request.queue.position, second.opener !== undefined],
      [COVERLESS.path, false, 4, true])
    check('...and the selection moved with it', rowButtons().map((row) => row.props.class.includes('is-current')), [false, false, false, true])

    second.request.onChange({ from: COVERLESS.path, album: null, deleted: true, wrote: true })
    one.draw()
    check('a delete: the row says Deleted', rowMarks()[3], 'Deleted')
    click(rowButtons()[0])
    one.draw()
    await settle()
    check('another row clicked: no review for the one deleted; the panel on the row clicked', [W.reviewed, one.edits[2].request.folder, one.edits[2].request.queue.position],
      [['Portishead/Third (2008)'], NEW_BROKEN.path, 1])
    one.edits[2].request.queue.onPrevious()
    one.draw()
    check('Previous at the first: nothing', [one.edits.length, W.reviewed.length], [3, 1])

    click(rowButtons()[0])
    one.draw()
    check('its own row clicked again: the panel closes', one.closes.length, 1)
    await settle()
    check('...the session ends: the album left marked reviewed, a fresh scan asked for, the rows held meanwhile',
      [W.reviewed.at(-1), W.reloads.length, rowMarks()], [NEW_BROKEN.path, 1, [null, null, 'Fixed', 'Deleted']])
    libraryOf([NEW_CLEAN, { ...NEW_BROKEN, reviewed: true }, IGNORED, CLEAN])
    W.reloads.shift().resolve([])
    await settle()
    one.draw()
    check('...and once it lands, the list worked out again from it - the new import first', rowAlbums(), ['Currents (2015)', 'BULLY (2025)'])
    check('...no row selected, the count the page\'s again', [rowButtons().some((row) => row.props.class.includes('is-current')), W.counts.at(-1)], [false, 2])
  }

  console.log('\nthe page: how else a session ends')
  {
    reset()
    libraryOf(LIBRARY)
    const one = mount()
    one.draw()
    click(rowButtons()[1])
    one.draw()
    one.draw({ editing: null })
    await settle()
    check('the panel closed (Close, Escape, another panel, the page left): the album left marked reviewed, the list read again',
      [W.reviewed, W.reloads.length], [[NEW_CLEAN.path], 1])

    reset()
    libraryOf(LIBRARY)
    const two = mount()
    two.draw()
    click(rowButtons()[2])
    two.draw()
    click(find((node) => byClass('app-queue-facet')(node) && words(node).startsWith('Newly'))[0])
    two.draw()
    await settle()
    check('a facet chosen in a session: it ends - reviewed, the panel closed - and the address told', [W.reviewed, two.closes.length, two.facetsAsked], [[RIP.path], 1, ['new']])

    reset()
    libraryOf(LIBRARY)
    const three = mount()
    three.draw()
    click(rowButtons()[2])
    three.draw()
    libraryOf(LIBRARY.filter((one) => one !== COVERLESS))
    three.draw()
    three.edits[0].request.queue.onNext()
    three.draw()
    await settle()
    check('an album gone when stepped to (deleted outside): the session ends, the panel closes, the one left reviewed',
      [three.closes.length, W.reviewed, three.edits.length], [1, [RIP.path], 1])

    reset()
    libraryOf(LIBRARY)
    const four = mount()
    four.draw()
    click(rowButtons()[0])
    four.draw()
    four.unmount()
    await settle()
    check('the page gone with a session on (back): the album left marked reviewed, the count the server\'s', [W.reviewed, W.counts.at(-1)], [[NEW_BROKEN.path], null])
  }

  console.log('\nthe page: after review')
  {
    //? the fresh scan is asked only once the album left has been noted reviewed - else it can still
    //? count it (a new import keeping its New chip, and the page's count beating the server's)
    reset()
    libraryOf(LIBRARY)
    W.holdMarks = true
    const one = mount()
    one.draw()
    click(rowButtons()[1])
    one.draw()
    one.draw({ editing: null })
    await settle()
    check('the panel closed: the album noted - and NO scan asked until the note is written', [W.reviewed, W.reloads.length], [[NEW_CLEAN.path], 0])
    check('...the rows held meanwhile, each refused and seen to be (aria-disabled)', rowButtons().map((row) => row.props['aria-disabled'] ?? null), ['true', 'true', 'true', 'true'])
    click(rowButtons()[3])
    one.draw()
    check('...a row clicked then begins nothing', one.edits.length, 1)
    W.marks.shift()()
    await settle()
    check('the note written: now the scan is asked', W.reloads.length, 1)

    //? the ending's read answered while a scan gathered after a write is still out: its albums were
    //? never written - so the rows stay until that one lands, never the list from before the session
    libraryOf(LIBRARY, { loading: true })
    W.reloads.shift().resolve([])
    await settle()
    one.draw()
    check('...answered with another read still out: the rows still held, still refused', [rowAlbums(), rowButtons()[0].props['aria-disabled']],
      [['BULLY (2025)', 'Currents (2015)', 'Third rip', 'Dummy (1994)'], 'true'])
    libraryOf([NEW_BROKEN, COVERLESS])
    one.draw()
    check('...no read out: the list worked out again from what is in, the rows taken again', [rowAlbums(), rowButtons()[0].props['aria-disabled'] ?? null],
      [['BULLY (2025)', 'Dummy (1994)'], null])

    //? go()'s own ending (an album gone when stepped to) waits for its note too
    reset()
    libraryOf(LIBRARY)
    W.holdMarks = true
    const two = mount()
    two.draw()
    click(rowButtons()[2])
    two.draw()
    libraryOf(LIBRARY.filter((album) => album !== COVERLESS))
    two.draw()
    two.edits[0].request.queue.onNext()
    two.draw()
    await settle()
    check('an album gone when stepped to: the one left noted, the scan waiting for it', [W.reviewed, W.reloads.length], [[RIP.path], 0])
    W.marks.shift()()
    await settle()
    check('...then asked', W.reloads.length, 1)
  }

  console.log('\nthe page: the chips while a session lasts')
  {
    reset()
    libraryOf(LIBRARY)
    const one = mount({ facet: 'no_art' })
    one.draw()
    click(rowButtons()[1])
    one.draw()
    //? the session's last coverless album fixed, the page's own scan rescanned (a write announced)
    libraryOf(LIBRARY.map((album) => ({ ...album, issues: album.issues.filter((code) => code !== 'no_art') })))
    one.draw()
    check('the chips as the session began, its facet pressed - none vanishing, none shifting, no count moving',
      facetChips(), [['All 4', false], ['Newly added 2', false], ['folder off-convention 2', false], ['no cover 2', true], ['no release 1', false], ['Marked fine 1', false]])
    one.draw({ editing: null })
    await settle()
    check('...and while its rows are held, still', facetChips()[3], ['no cover 2', true])
    W.reloads.shift().resolve([])
    await settle()
    one.draw()
    check('...the fresh scan in: the chips worked out again', facetChips().map(([label]) => label).includes('no cover 2'), false)
  }

  console.log('\nthe page: a facet, a row\'s words, a cover that fails, Try again')
  {
    reset()
    libraryOf(LIBRARY.map((album) => ({ ...album, issues: album.issues.filter((code) => code !== 'misfiled') })), { stale: true })
    const one = mount({ facet: 'misfiled' })
    one.draw()
    check('a facet the SAVED scan lacks: the address left alone until a real scan says so', one.facetsAsked, [])
    libraryOf(W.library.albums)
    one.draw()
    check('...the real scan agreeing: the address says All', one.facetsAsked, [null])

    const SPLIT = album('Radiohead/In Rainbows (Disc 4)', { ...issues(['no_art']), art: '', edition: 'Discbox', disc_label: 'Disc 4' })
    const COVERED = album('Portishead/Third (2008)', { ...issues(['misfiled']), edition: 'Made in Germany' })
    libraryOf([SPLIT, COVERED])
    one.draw({ facet: null })
    check('a row\'s second line: the artist, then disc_label before the edition', classed('app-queue-artist').map(words), ['Portishead · Made in Germany', 'Radiohead · Disc 4'])
    const img = find((node) => node.type === 'img', rowButtons()[0])[0]
    img.props.onError()
    one.draw()
    check('a cover that fails to load: the plain tile instead', [find((node) => node.type === 'img', rowButtons()[0]).length, find(byClass('is-empty'), rowButtons()[0]).length], [0, 1])

    libraryOf([], { error: 'HTTP 502', loading: true })
    one.draw()
    const retry = find((node) => node.type === 'button' && words(node) === 'Try again')[0]
    const reads = W.reloads.length
    check('Try again while a read is out: aria-disabled, never disabled (focus stays on it)', [retry.props['aria-disabled'], retry.props.disabled ?? null], ['true', null])
    click(retry)
    check('...and the tap refused', W.reloads.length - reads, 0)
    libraryOf([], { error: 'HTTP 502' })
    one.draw()
    click(find((node) => node.type === 'button' && words(node) === 'Try again')[0])
    check('...ready again: it reads the library', W.reloads.length - reads, 1)
  }

  console.log('\nthe page: Refresh (3.0.9)')
  {
    reset()
    libraryOf(LIBRARY)
    const one = mount()
    one.draw()
    const refresh = () => classed('app-queue-refresh')[0]
    check('in the page\'s bar, after the back link: a button reading Refresh, ready',
      [refresh().type, words(refresh()), refresh().props['aria-disabled'] ?? null, classed('pl-nav-bar')[0].props.class,
        [].concat(classed('pl-nav-bar')[0].props.children).filter(Boolean).map((kid) => kid.props.class.split(' ')[0])],
      ['button', 'Refresh', null, 'pl-nav-bar app-album-bar', ['pl-back', 'app-text-button']])
    const reads = W.reloads.length
    click(refresh())
    check('pressed: the library read again, underneath (never a rescan)', [W.reloads.length - reads, W.reloads.at(-1).force], [1, false])
    check('...the rows as they were meanwhile', rowAlbums().length, 4)

    libraryOf(LIBRARY, { loading: true })
    one.draw()
    check('while a read is out: aria-disabled, never disabled (focus stays on it)', [refresh().props['aria-disabled'], refresh().props.disabled ?? null], ['true', null])
    click(refresh())
    check('...and the tap refused', W.reloads.length - reads, 1)
    libraryOf(LIBRARY)
    one.draw()
    check('...ready again once it lands', refresh().props['aria-disabled'] ?? null, null)

    //? where a refresh is wanted most: nothing to show, a problem, a failed read - the button is in the bar, not the list
    libraryOf([CLEAN, SEEN])
    one.draw()
    check('with nothing needing a look: still there', [words(classed('app-queue-state')[0]), classed('app-queue-refresh').length], ['Nothing needs a look.', 1])
    libraryOf([], { error: 'HTTP 502' })
    one.draw()
    check('over a failed read: there, beside Try again', [classed('app-queue-refresh').length, find((node) => node.type === 'button' && words(node) === 'Try again').length], [1, 1])
    click(refresh())
    check('...and it reads the library', W.reloads.length - reads, 2)
  }

  console.log('\nthe page: Not in Navidrome (2.0.0-player.46)')
  {
    const note = () => classed('app-queue-navidrome').map(words)
    //? the body's parts in order, by their first class - what moves the rows when it comes or goes
    const parts = () => {
      const body = classed('app-queue-body')[0]
      const kids = [].concat(body.props.children).flat(Infinity).filter((kid) => kid && typeof kid === 'object')
      return kids.flatMap((kid) => (kid.type === 'fragment' ? [].concat(kid.props.children).flat(Infinity).filter((k) => k && typeof k === 'object') : [kid]))
        .map((kid) => (kid.props.class || kid.type).split(' ')[0])
    }
    const UNLISTED = album('Old Rips/Roseland', issues(['not_in_navidrome']))
    reset()
    libraryOf([CLEAN, UNLISTED, COVERLESS], { navidromeCheck: { state: 'listed', problem: null } })
    const one = mount()
    one.draw()
    check('a folder Navidrome doesn\'t list is a row like any other, its chip in the server\'s words, titled with its hint',
      [rowAlbums(), classed('app-queue-chip').map((chip) => [words(chip), chip.props.title ?? null])],
      [['Roseland', 'Dummy (1994)'], [['Not in Navidrome', TYPES.not_in_navidrome.hint], ['no cover', TYPES.no_art.hint]]])
    check('...with its facet, counted (ties by label)', facetChips(), [['All 2', true], ['no cover 1', false], ['Not in Navidrome 1', false]])
    check('...checked: nothing said about the check', note(), [])
    click(find((node) => node.type === 'button' && words(node) === 'Not in Navidrome 1')[0])
    check('...its facet chosen goes to the address', one.facetsAsked, ['not_in_navidrome'])
    one.draw({ facet: 'not_in_navidrome' })
    check('...and lists it alone', rowAlbums(), ['Roseland'])
    click(rowButtons()[0])
    check('a row opens the Edit panel on its folder, as any queue folder', [one.edits.at(-1).request.folder, one.edits.at(-1).request.queue.total], ['Old Rips/Roseland', 1])
    one.unmount()

    reset()
    libraryOf(LIBRARY, { navidromeCheck: { state: 'unset', problem: null }, stale: true })
    const two = mount()
    two.draw()
    const settled = parts()
    check('over the saved scan the status line says it is checking the library', [note(), words(classed('app-queue-checking')[0])], [[], 'Checking the library…'])
    libraryOf(LIBRARY, { navidromeCheck: { state: 'unset', problem: null } })
    two.draw()
    const line = classed('app-queue-navidrome')[0]
    check('Navidrome not set up: said once the disk\'s read is in, IN the status line, its whole in its title',
      [note(), find(byClass('app-queue-navidrome'), classed('app-queue-checking')[0]).length, line.props.title], [[N.NAVIDROME_UNSET], 1, N.NAVIDROME_UNSET])
    check('...nothing above the list came or went: no row moved', parts(), settled)
    libraryOf(LIBRARY, { navidromeCheck: { state: 'failed', problem: 'Navidrome answered 502' }, loading: true })
    two.draw()
    check('a read out: the line says that instead, in the same place', [note(), words(classed('app-queue-checking')[0]), parts()], [[], 'Checking the library…', settled])
    libraryOf(LIBRARY, { navidromeCheck: { state: 'failed', problem: 'Navidrome answered 502' } })
    two.draw()
    check('...a failure said when it lands, why as deadwax said it', [note(), parts()], [[N.navidromeFailed('Navidrome answered 502')], settled])
    {
      //? (2.0.8, UX batch 5) Navidrome's own words only for whoever runs deadwax - someone given Look after the library
      //? alone reads what to do
      const Access = require(path.join(PAGE, 'app/access.js'))
      Access.noteAccess({ auth: 'on', user: 'ann', admin: false, permissions: ['request', 'library'] })
      two.draw()
      check('...for someone who doesn\'t run deadwax, no Navidrome words: what to do', note(), ["Couldn't ask Navidrome which albums it has - try again in a minute."])
      Access.forgetAccess()
      two.draw()
    }
    for (const state of ['scanning', 'checking', 'listed']) {
      libraryOf(LIBRARY, { navidromeCheck: { state, problem: null } })
      two.draw()
      check(`...${state}: ${state === 'listed' ? 'nothing said' : 'said'}, and still no row moved`, [note().length, parts()], [state === 'listed' ? 0 : 1, settled])
    }

    console.log('\nthe page: mid-session, Navidrome\'s state changing moves nothing')
    libraryOf(LIBRARY, { navidromeCheck: { state: 'listed', problem: null } })
    two.draw()
    click(rowButtons()[1])
    two.draw()
    const during = [parts(), rowAlbums(), rowButtons().map((row) => row.props['aria-current'] ?? null)]
    for (const [state, problem] of [['scanning', null], ['failed', 'Navidrome answered 502'], ['listed', null], ['unset', null]]) {
      libraryOf(LIBRARY, { navidromeCheck: { state, problem } })
      two.draw()
      check(`a read mid-session answering ${state}: the body's parts, the rows and the current one as they were`,
        [parts(), rowAlbums(), rowButtons().map((row) => row.props['aria-current'] ?? null)], during)
    }
    two.draw({ editing: null })
    libraryOf([], { problem: 'LIBRARY_PATH is not set', navidromeCheck: { state: 'unset', problem: null } })
    two.draw()
    check('no library to check: nothing said about Navidrome', note(), [])
    libraryOf(LIBRARY, { navidromeCheck: { state: 'unset', problem: null } })
    two.draw({ desktop: true })
    const onDesktop = note()
    two.draw({ desktop: false })
    //? (2.0.0-player.47: a phone draws the page too, so it says what a desktop says)
    check('...and the same on a phone, where the page is drawn too', [onDesktop.length, note()], [1, onDesktop])
    two.unmount()
  }

  console.log('\nthe gate: Navidrome is needed for the library (2.0.0-player.46)')
  {
    const { NeedsNavidrome, NAVIDROME_REQUIRED, NAVIDROME_UNREACHED } = require(path.join(PAGE, 'app/NeedsNavidrome.js'))
    const gate = (status) => {
      tree = NeedsNavidrome({ status, onRetry() {}, children: 'THE LIBRARY' })
      return tree
    }
    check('set up and reached: what it guards', gate({ ok: true, configured: true, problem: null }).props.children, 'THE LIBRARY')
    gate({ ok: false, configured: false, problem: 'Navidrome isn\'t set up - fill in NAVIDROME_URL' })
    const setUp = find((node) => node.type === 'button')[0]
    check('not set up: Connect Navidrome, the reason, then why and how', [words(classed('app-needs-title')[0]), classed('app-needs-text').map(words).map((w) => w.replace(/\s+/g, ' '))],
      ['Connect Navidrome', ['Navidrome isn\'t set up - fill in NAVIDROME_URL', `${NAVIDROME_REQUIRED} Set it up in Server settings (Connections), then come back.`]])
    check('...needed for the library, said so', /needs Navidrome for your library/.test(NAVIDROME_REQUIRED), true)
    //? (2.0.0-player.47: the link to the main page's settings tab became "Set up Navidrome", opening the app's own)
    check('...and "Set up Navidrome", the app\'s own settings, no link out', [words(setUp), setUp.props.class, find((node) => node.type === 'a').length], ['Set up Navidrome', 'app-button app-needs-setup', 0])
    gate({ ok: false, configured: true, problem: 'Navidrome couldn\'t be reached at http://navidrome:4533: refused' })
    check('set up, not reached: Can\'t reach Navidrome, the reason, that the library is Navidrome\'s, Try again',
      [words(classed('app-needs-title')[0]), classed('app-needs-text').map(words), find((node) => node.type === 'button').map(words)],
      ['Can\'t reach Navidrome', ['Navidrome couldn\'t be reached at http://navidrome:4533: refused', NAVIDROME_UNREACHED], ['Try again']])
    check('...which says the library comes from it', /library comes from Navidrome/.test(NAVIDROME_UNREACHED), true)
  }

  console.log('\nthe page: ignores that can\'t be saved are warned of (2.0.0-player.42)')
  {
    const warning = () => classed('app-queue-warning').map(words)
    reset()
    libraryOf(LIBRARY)
    const one = mount()
    one.draw()
    check('deadwax can keep them (both say so, or the count hasn\'t said): no warning', warning(), [])
    W.tracking = true
    one.draw()
    check('...the count saying it can: none either', warning(), [])
    libraryOf(LIBRARY, { reviewTracking: false })
    one.draw()
    check('the library\'s answer says it can\'t: the main page\'s warning, in the app\'s words', warning(), [N.IGNORES_UNSAVED])
    check('...which says what comes of it', /can't save to its database/.test(N.IGNORES_UNSAVED) && /come back/.test(N.IGNORES_UNSAVED) && /DB_PATH/.test(N.IGNORES_UNSAVED), true)
    libraryOf([], { loaded: false, reviewTracking: false })
    W.tracking = null
    one.draw()
    check('...but not from a library that hasn\'t answered yet (its default says nothing)', warning(), [])
    W.tracking = false
    one.draw()
    check('the count\'s route saying so is enough - before the library has answered too', warning(), [N.IGNORES_UNSAVED])
    one.draw({ admin: false })
    check('...never for anyone but the admin (the page is a note for them)', warning(), [])
    check('the rule: either one saying so, a library only once it has answered',
      [N.ignoresUnsaved({ loaded: true, reviewTracking: true }, null), N.ignoresUnsaved({ loaded: true, reviewTracking: false }, null),
        N.ignoresUnsaved({ loaded: false, reviewTracking: false }, true), N.ignoresUnsaved({ loaded: true, reviewTracking: true }, false), N.ignoresUnsaved({ loaded: false, reviewTracking: true }, true)],
      [false, true, false, true, false])
  }
}

/* ===== the count's store: app/useQueueSummary.ts itself, against a faked deadwax ===== */

async function store() {
  console.log('\nthe count\'s store (the real useQueueSummary.ts)')
  const DIR = fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-needslook-store-'))
  execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
    'src/app/useQueueSummary.ts', '--rootDir', 'src', '--outDir', DIR,
    '--module', 'commonjs', '--target', 'es2022', '--skipLibCheck', '--moduleResolution', 'node',
    '--lib', 'es2022,dom', '--jsx', 'react-jsx', '--jsxImportSource', 'preact',
  ], { cwd: UI, stdio: 'inherit' })
  fs.mkdirSync(path.join(DIR, 'node_modules/preact'), { recursive: true })
  //? a caller: its setter counts the times it is told to draw again, its effect run at once, the cleanup kept
  fs.writeFileSync(path.join(DIR, 'node_modules/preact/hooks.js'), `
exports.useState = (v) => [v, () => { globalThis.__store.told++ }]
exports.useEffect = (f) => { globalThis.__store.cleanups.push(f()) }
`)
  //? deadwax answering when the test says, and the downloads' "an album was filed"
  fs.writeFileSync(path.join(DIR, 'api/library.js'), `
exports.queueSummary = () => new Promise((resolve, reject) => globalThis.__store.asks.push({ resolve, reject }))
`)
  fs.writeFileSync(path.join(DIR, 'lib/libraryEvents.js'), `
exports.onAlbumsFiled = (listener) => { globalThis.__store.filed.push(listener); return () => {} }
`)
  const S = globalThis.__store = { asks: [], filed: [], told: 0, cleanups: [] }
  const Q = require(path.join(DIR, 'app/useQueueSummary.js'))
  const answer = async (reply) => { const ask = S.asks.shift(); if (reply instanceof Error) ask.reject(reply); else ask.resolve(reply); await settle() }

  check('nothing known before deadwax has said: null, never 0', Q.queueCountNow(), null)
  check('nothing heard of filings until something asks', S.filed.length, 0)
  Q.askQueueSummary()
  check('an ask: one request out, and filings heard from now on', [S.asks.length, S.filed.length], [1, 1])
  Q.askQueueSummary()
  Q.askQueueSummary()
  check('asked twice more meanwhile: still one request out', S.asks.length, 1)
  await answer({ total: 3, imports: 1, known: true })
  check('it answers: the count, and exactly ONE more asked after it', [Q.queueCountNow(), S.asks.length], [3, 1])
  await answer({ total: 2, imports: 0, known: true })
  check('...which answers last, the newest question\'s; nothing more asked', [Q.queueCountNow(), S.asks.length], [2, 0])
  Q.askQueueSummary()
  await answer(new Error('HTTP 502'))
  check('a failed ask keeps the last number', Q.queueCountNow(), 2)
  Q.setPageQueueCount(5)
  check('the page\'s own count stands in while it knows better', Q.queueCountNow(), 5)
  Q.askQueueSummary()
  await answer({ total: 4, imports: 0, known: true })
  check('...even over a newer answer from the server', Q.queueCountNow(), 5)
  Q.setPageQueueCount(null)
  check('the page stops knowing better: the server\'s number again', Q.queueCountNow(), 4)
  S.filed[0]()
  check('an album filed: asked again', S.asks.length, 1)
  await answer({ total: 5, imports: 1, known: true })
  check('...and the count moves', Q.queueCountNow(), 5)
  check('the filing listener added once, however many asks', S.filed.length, 1)
  //? (2.0.0-player.42) whether deadwax can keep ignores, as the route says it - for Needs a look's warning
  check('whether ignores can be kept: what the route last said (true when it says nothing of it)', Q.queueTrackingNow(), true)
  Q.askQueueSummary()
  await answer({ total: 5, imports: 1, known: true, tracking_enabled: false })
  check('...false once it says so', Q.queueTrackingNow(), false)
  Q.askQueueSummary()
  await answer(new Error('HTTP 502'))
  check('...kept through a failed ask', Q.queueTrackingNow(), false)
  Q.askQueueSummary()
  await answer({ total: 5, imports: 1, known: true, tracking_enabled: true })
  check('...and true again when it says so', Q.queueTrackingNow(), true)
  //? Needs a look's warning is drawn from useQueueTracking: its caller has to be told as an answer lands
  //? (review: nothing pinned it - dropping the hook's listener left the page as it was)
  check('useQueueTracking: what the route last said', Q.useQueueTracking(), true)
  let told = S.told
  Q.askQueueSummary()
  await answer({ total: 5, imports: 1, known: true, tracking_enabled: false })
  check('...its caller told to draw again as an answer lands', S.told > told, true)
  told = S.told
  Q.askQueueSummary()
  await answer(new Error('HTTP 502'))
  check('...a failed ask, nothing new: not told', S.told, told)
  for (const cleanup of S.cleanups.splice(0)) cleanup()
  Q.askQueueSummary()
  await answer({ total: 5, imports: 1, known: true, tracking_enabled: true })
  check('...a caller gone told nothing more (its listener let go)', S.told, told)
  return DIR
}

async function storeFailingFirst(DIR) {
  //? a fresh module: the first ask failing leaves the count unknown, never 0
  delete require.cache[require.resolve(path.join(DIR, 'app/useQueueSummary.js'))]
  const S = globalThis.__store = { asks: [], filed: [], told: 0, cleanups: [] }
  const Q = require(path.join(DIR, 'app/useQueueSummary.js'))
  Q.askQueueSummary()
  S.asks.shift().reject(new Error('down'))
  await settle()
  check('a first ask that fails: still null - no badge of 0 over an unknown', Q.queueCountNow(), null)
  check('...and whether ignores can be kept unknown too: null, no warning over it', Q.queueTrackingNow(), null)
}

/* ===== the library's hook: hooks/useLibrary.ts itself, against a faked loadScan ===== */

async function libraryHook() {
  console.log('\nthe library\'s hook (the real useLibrary.ts)')
  const DIR = fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-needslook-hook-'))
  execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
    'src/hooks/useLibrary.ts', '--rootDir', 'src', '--outDir', DIR,
    '--module', 'commonjs', '--target', 'es2022', '--skipLibCheck', '--moduleResolution', 'node',
    '--lib', 'es2022,dom', '--jsx', 'react-jsx', '--jsxImportSource', 'preact',
  ], { cwd: UI, stdio: 'inherit' })
  fs.mkdirSync(path.join(DIR, 'node_modules/preact'), { recursive: true })
  //? one component's hooks, in call order, kept between renders; effects run after a render when
  //? their dependencies moved - enough of Preact to read what the hook hands its page
  fs.writeFileSync(path.join(DIR, 'node_modules/preact/hooks.js'), `
const H = () => globalThis.__hook
const slot = (make) => { const h = H(), k = h.i++; if (!(k in h.slots)) h.slots[k] = make(); return [h, k] }
exports.useState = (initial) => {
  const [h, k] = slot(() => initial)
  return [h.slots[k], (v) => { h.slots[k] = typeof v === 'function' ? v(h.slots[k]) : v }]
}
exports.useRef = (initial) => { const [h, k] = slot(() => ({ current: initial })); return h.slots[k] }
exports.useCallback = (f) => { const [h, k] = slot(() => f); return h.slots[k] }
exports.useEffect = (f, deps) => {
  const h = H(), k = h.i++, before = h.slots[k]
  if (!before || deps.some((d, n) => d !== before[n])) { h.slots[k] = deps; h.effects.push(f) }
}
`)
  //? deadwax answering when the test says
  fs.writeFileSync(path.join(DIR, 'api/library.js'), `
exports.loadScan = (mode, etag) => new Promise((resolve, reject) => globalThis.__hook.asks.push({ mode, etag, resolve, reject }))
`)
  fs.writeFileSync(path.join(DIR, 'lib/libraryEvents.js'), `exports.onAlbumsFiled = () => () => {}\n`)
  const H = globalThis.__hook = { slots: {}, i: 0, effects: [], asks: [] }
  const { useLibrary } = require(path.join(DIR, 'hooks/useLibrary.js'))
  const render = () => { H.i = 0; const state = useLibrary(true); for (const f of H.effects.splice(0)) f(); return state }
  const body = (more) => ({
    albums: [], artists: [], queue: { total: 0, by_issue: {}, new_imports: 0, ignored_albums: 0 }, issue_types: {},
    problem: null, library_path: '/music', scan_seconds: 0, scanned_at: null, stale: false, etag: null, ...more,
  })
  const answer = async (more) => { H.asks.shift().resolve(body(more)); await settle() }

  check('before an answer: null', render().navidromeCheck, null)
  check('the first look asks for the saved scan', H.asks.map((ask) => ask.mode), ['snapshot'])
  await answer({ stale: true, navidrome_check: { state: 'unset', problem: null } })
  check('the saved scan\'s navidrome_check reaches navidromeCheck', render().navidromeCheck, { state: 'unset', problem: null })
  check('...and the disk\'s read is asked under it', H.asks.map((ask) => ask.mode), ['scan'])
  await answer({ navidrome_check: { state: 'failed', problem: 'Navidrome couldn\'t be reached' }, review_tracking_enabled: false })
  const read = render()
  check('the disk\'s replaces it', read.navidromeCheck, { state: 'failed', problem: 'Navidrome couldn\'t be reached' })
  check('review_tracking_enabled reaches reviewTracking', read.reviewTracking, false)
  const reloaded = read.reload()
  await answer({})
  await reloaded
  const older = render()
  check('an answer that says nothing of either: null, and ignores taken as kept', [older.navidromeCheck, older.reviewTracking], [null, true])
  //? (3.0.10) whether this server can check a FLAC's sound - Library care's fourth run reads it
  check('...nor of the audio check (a server before 3.0.8): null', older.audioCheck, null)
  const checking = older.reload()
  await answer({ audio_check: { available: false, missing: 'numpy, soundfile', shape: 1, flac_albums: 3, unchecked_albums: 3, unchecked_songs: 30, flagged_albums: 0, borderline_albums: 0, unreadable_songs: 0 } })
  await checking
  check('the scan\'s audio_check reaches audioCheck', [render().audioCheck.available, render().audioCheck.missing], [false, 'numpy, soundfile'])
  //? (2.0.8, UX batch 5) a read that failed keeps the failure itself, for the pages to say through lib/errorWords.ts
  const failing = older.reload()
  const boom = new TypeError('Failed to fetch')
  H.asks.shift().reject(boom)
  await settle()
  await failing
  check('a read that fails keeps the failure itself - never only its message', render().error, boom)
}

page().then(store).then(storeFailingFirst).then(libraryHook).then(() => {
  console.log(failures ? `\n${failures} FAILED` : '\nall passed')
  process.exit(failures ? 1 : 0)
})

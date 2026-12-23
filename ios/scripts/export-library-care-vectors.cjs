#!/usr/bin/env node
/**
 * Library care on the iPhone app (Phase 8, slice 7 - notes/ios-specs/phase8-managing.md 6): Rescan, the bulk runs and
 * In nobody's library - and (F3a) the fake FLAC check, lib/audioCheck.ts (AudioCheck.swift, CareRuns' `checking`) - written as a fixture the Swift port (ios/DeadwaxKit/Sources/DeadwaxCore/LibraryCare.swift and
 * Managing.swift's careParts) replays in Tests/DeadwaxCoreTests/LibraryCareVectorTests.swift.
 *
 * Compiles lib/libraryCare.ts, lib/bulkTargets.ts, lib/myLibrary.ts and lib/permissions.ts with the repo's TypeScript
 * and runs them AS THEY ARE, on inputs from the plain to the awkward: albums under folded and accented names, two
 * pressings of one album (counted once by the scan's totals), folders with and without a cover, a release, deadwax's own
 * disc pictures or a download's cd.jpg, lyrics; words typed with spaces, accents and nothing at all; runs stepped album
 * by album through runBulk itself - stopped before the first album, midway, after the last, an album that threw - and
 * every summary. And reads out of app/LibraryCare.tsx, app/useLibraryCare.ts and app/HeldByNobody.tsx what the pages
 * work out themselves - a scan to trust, Rescan's busy, the facts line, the scope's note, each kind's albums, note,
 * buttons and result, the state ladder, who sees In nobody's library; each album's step (a cover's or CD art's 404 told
 * apart, lyrics in tracks); a run's guards and what it leaves behind; a flag's name, an album's row, what Add and
 * Dismiss say - each by a pattern, compiled and run as written; and every sentence those say that the phone says too. A
 * pattern that no longer matches stops this script, naming what moved.
 * Writes ios/DeadwaxKit/Tests/DeadwaxCoreTests/Fixtures/care/library-care-vectors.json.
 *
 * The file names each source it was made from with its sha256, so ui/test/ioscare.sim.cjs - which runs this with
 * --check - fails when one changes, in what it does or only in its text, until the fixture is written again and the
 * Swift port follows. The output is plain ASCII (anything else as a \u escape), so a run on any machine writes the same
 * bytes. Never edit the fixture by hand - change the TypeScript, then run this.
 *
 *   node ios/scripts/export-library-care-vectors.cjs           write the fixture
 *   node ios/scripts/export-library-care-vectors.cjs --check   write nothing; exit 1 when the fixture differs
 *
 * Needs ui/node_modules (tsc) and a writable TMPDIR, as the sims do.
 */

'use strict'

const { execFileSync } = require('child_process')
const crypto = require('crypto')
const fs = require('fs'), os = require('os'), path = require('path')
const { caughtWords } = require('./caught-words.cjs')

const REPO = path.resolve(__dirname, '..', '..')
const UI = path.join(REPO, 'ui')
const FIXTURE = path.join(REPO, 'ios', 'DeadwaxKit', 'Tests', 'DeadwaxCoreTests', 'Fixtures', 'care', 'library-care-vectors.json')
const CHECK = process.argv.includes('--check')
const MADE_BY = 'ios/scripts/export-library-care-vectors.cjs'
const SOURCES = ['lib/libraryCare.ts', 'lib/bulkTargets.ts', 'lib/myLibrary.ts', 'lib/permissions.ts', 'lib/format.ts',
  'lib/groupAlbums.ts', 'lib/typedMatch.ts', 'lib/audioCheck.ts']
const PAGE = 'app/LibraryCare.tsx'
const RUNS = 'app/useLibraryCare.ts'
const HELD = 'app/HeldByNobody.tsx'
const ROUTES = 'lib/appRoutes.ts'

const sha256 = (body) => crypto.createHash('sha256').update(body).digest('hex')
const source = (file) => fs.readFileSync(path.join(UI, 'src', file), 'utf8')
const madeFrom = Object.fromEntries(SOURCES.map((file) => [`ui/src/${file}`, sha256(source(file))]))

/** A piece read out of a source by `pattern`: its match, hashed - the script stops when it is gone. */
function piece(file, pattern, what) {
  const found = pattern.exec(source(file))
  if (!found) throw new Error(`couldn't read ${what} out of ui/src/${file} - the web app's code moved; change this script with it`)
  madeFrom[`ui/src/${file} ${what}`] = sha256(found[0])
  return caughtWords(found, file, pattern)
}

/** A sentence the component says as written, hashed with what it is - the script stops when it is gone. */
function says(file, text, what) {
  if (!source(file).includes(text)) throw new Error(`ui/src/${file} no longer says ${JSON.stringify(text)} (${what})`)
  madeFrom[`ui/src/${file} ${what}`] = sha256(text)
  return text
}

/* ===== the web's code, compiled ===== */

const OUT = fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-library-care-vectors-'))
execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
  ...SOURCES.map((file) => `src/${file}`),
  '--rootDir', 'src', '--outDir', OUT,
  '--module', 'commonjs', '--target', 'es2022', '--skipLibCheck', '--moduleResolution', 'node', '--lib', 'es2022,dom',
], { cwd: UI, stdio: 'inherit' })

const C = require(path.join(OUT, 'lib/libraryCare.js'))
const B = require(path.join(OUT, 'lib/bulkTargets.js'))
const M = require(path.join(OUT, 'lib/myLibrary.js'))
const P = require(path.join(OUT, 'lib/permissions.js'))
const F = require(path.join(OUT, 'lib/format.js'))
const A = require(path.join(OUT, 'lib/audioCheck.js'))
const ts = require(path.join(UI, 'node_modules/typescript'))
fs.rmSync(OUT, { recursive: true, force: true })

/** A TypeScript expression or body, its types stripped by TypeScript itself, as a function of `names`. */
function compiled(names, body) {
  const js = ts.transpileModule(`module.exports = function (${names.join(', ')}) {\n${body}\n}`, {
    compilerOptions: { target: ts.ScriptTarget.ES2022, module: ts.ModuleKind.CommonJS },
  }).outputText
  const module = { exports: null }
  new Function('module', 'exports', js)(module, module.exports)
  return module.exports
}

let seed = 3557
const rand = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648
const pick = (list) => list[Math.floor(rand() * list.length)]
const between = (low, high) => low + Math.floor(rand() * (high - low + 1))
const chance = (p) => rand() < p

/* ===== LibraryCare.tsx's own, read out of it ===== */

const adminOf = compiled(['parts'], `return ${piece(PAGE, /\n\s*const admin = (parts\.shown)\n/, 'who the page is for')[1]}`)
const realOf = compiled(['library'], `return !!(${piece(PAGE, /\n\s*const real = (library\.loaded && !library\.stale)\n/, 'a scan to trust')[1]})`)
const busyOf = compiled(['rescanning', 'library'],
  `return !!(${piece(PAGE, /\n\s*const scanBusy = (rescanning \|\| \(library\.loading && !library\.stale\))\n/, 'Rescan busy')[1]})`)
says(PAGE, 'if (scanBusy || library.problem) return', 'Rescan refused while busy')
says(PAGE, 'if (albums.length) announceAlbumsFiled()', 'a rescan tells the library')
says(PAGE, 'if (!library.loading) void library.reload(false)', 'Try again, never twice')
const factsOf = compiled(['scanTotals', 'scanAge', 'library', 'rescanning'],
  `return ${piece(PAGE, /\{(\[scanTotals\(library\.albums\), scanAge\(library, rescanning\)\]\.filter\(Boolean\)\.join\(' · '\))\}/, 'the facts')[1]}`)
const scopeNoteOf = compiled(['real', 'scopeLine', 'inScope', 'library', 'care'],
  `return ${piece(PAGE, /\{(real \? scopeLine\(inScope\.length, library\.albums\.length, care\.narrow\) : 'Checking the library…')\}/, 'the scope note')[1]}`)
const inScopeOf = compiled(['narrowAlbums', 'library', 'care'],
  `return ${piece(PAGE, /\n\s*const inScope = (narrowAlbums\(library\.albums, care\.narrow\))\n/, 'the albums in scope')[1]}`)
const targetsOf = compiled(['real', 'care', 'kind', 'bulkTargets', 'inScope'],
  `return ${piece(PAGE, /\n\s*const targets = (real && !care\.behind\[kind\] \? bulkTargets\(kind, inScope\) : null)\n/, "a kind's albums")[1]}`)
//? (main's 3.0.10) each run is drawn by one function now, runSection, handed its words and counts - a Get run's are
//? read out of what the page hands it; the fake FLAC check, the card's fourth run, is read below (F3a)
const planNoteOf = compiled(['targets', 'planWords', 'kind', 'care'],
  `return ${piece(PAGE, /\n\s*plan: (targets \? planWords\(kind, targets\.length, care\.narrow\) : 'Checking the library…'),\n/, "a kind's note")[1]}`)
const stopLabelOf = compiled(['stopping', 'running'],
  `return ${piece(PAGE, /\{(stopping \? `Stopping after \$\{running\.done \+ 1\} of \$\{running\.total\}` : `Stop after this album · \$\{Math\.min\(running\.done \+ 1, running\.total\)\} of \$\{running\.total\}`)\}/, 'Stop, its words')[1]}`)
piece(PAGE, /\{running \? \(\n\s*<button[\s\S]*?\) : count !== null && count > 0 \? \(\n\s*<button/, 'Stop, else Start with albums to take')
says(PAGE, '{label} · {count}', 'Start, its words')
//? what a Get run hands runSection: the run while it runs, its stopping, its count of albums and its label
says(PAGE, 'running: run?.running ? run : null,\n                  stopping: care.stopping[kind],\n                  count: targets ? targets.length : null,\n                  label: BULK_LABELS[kind],', "a kind's run, count and label")
says(PAGE, "aria-disabled={stopping ? 'true' : undefined}", 'Stop pressed once')
const resultOf = compiled(['run', 'bulkSummary', 'kind'],
  `return ${piece(PAGE, /\n\s*result: (run && !run\.running \? bulkSummary\(kind, run\) : ''),\n/, "a kind's result")[1]}`)
const heldShownOf = compiled(['me', 'parts'],
  `return !!(${piece(PAGE, /\{(sessionMe\(\)\?\.auth === 'on' && parts\.held) && <HeldByNobody live=\{live\} \/>\}/, 'In nobody\'s library, when')[1].replace('sessionMe()', 'me')})`)
//? the ladder before the sections: LIBRARY_PATH's problem, reading, a first read failed, else the sections
piece(PAGE, /\{library\.problem \? \(\n\s*<p class="app-care-state">\{library\.problem\}<\/p>\n\s*\) : !library\.loaded \? \(\n\s*<div class="pl-spinner" aria-label="Reading the library" \/>\n\s*\) : library\.error && !library\.albums\.length \? \(/, 'the state')
const stateOf = (library) => library.problem ? 'problem' : !library.loaded ? 'reading' : library.error && !library.albums.length ? 'failed' : 'list'
says(PAGE, '{errorNote(library.error, { failed: READ_FAILED, retry: true })}', 'a first read failed')
says(PAGE, "{sayError(library.error, '', { failed: REREAD_FAILED, retry: true })}", 'a read again failed')
says(PAGE, '{parts.rescan && <section', 'Rescan, by its part')
//? (main's 3.0.10) the card is drawn for the Get runs or the fake FLAC check, each run by its own part - (F3a) the apps
//? too
says(PAGE, '{(parts.bulk || parts.audio) && <section', 'the runs, by their part')
says(PAGE, '{parts.bulk && BULK_KINDS.map((kind) => {', 'the Get runs, by their part')
says(PAGE, '<h2 id="app-care-runs" class="app-care-title">{runsTitle(parts)}</h2>', "the runs' heading, by the parts")
says(PAGE, '{careLine(parts)}', 'the line, by the parts')
says(PAGE, '<p class="app-placeholder-text">{MANAGING_ADMINS_ONLY}</p>', 'neither part')
says(PAGE, 'if (admin && live && !wasLive.current && library.loaded && !library.loading) void library.reload(false)', 'read again on showing')

/* ===== useLibraryCare.ts's own ===== */

class ApiError extends Error {
  constructor(status) { super(`status ${status}`); this.status = status }
}
const pictureOutcomeOf = compiled(['caught', 'ApiError'],
  `${piece(RUNS, /\n\s*(return caught instanceof ApiError && caught\.status === 404 \? \{ missing: 1 \} : \{ failed: 1 \})\n/, "a picture's step, failed")[1]}`)
says(RUNS, "await route(album.path)\n    return { written: 1 }", "a picture's step, written")
const lyricsOutcomeOf = compiled(['summary'],
  `${piece(RUNS, /\n\s*(return \{ written: summary\.written \+ summary\.replaced, missing: summary\.missing \+ summary\.instrumental, failed: summary\.failed \})\n/, "lyrics' step")[1]}`)
const failedAsOf = compiled(['kind'],
  `return ${piece(RUNS, /\n\s*(kind === 'lyrics' \? \(album\) => album\.track_count : undefined),\n/, "a step that threw, counted")[1]}`)
says(RUNS, 'if (kept.runs[kind]?.running || !targets.length) return', 'one run of a kind, never of none')
says(RUNS, 'if (kept.runs[kind]?.running && !kept.stopping[kind]) keep({ stopping: { ...kept.stopping, [kind]: true } })', 'Stop, once')
const behindOf = compiled(['now'], `return !!(${piece(RUNS, /behind: (now\.written > 0) \? \{ \.\.\.kept\.behind, \[kind\]: true \} : kept\.behind,/, 'a run that wrote, behind')[1]})`)
says(RUNS, '() => kept.stopping[kind] || !ticket.current(),', 'stopped, asked before each album')
says(RUNS, 'if (run.written > 0) announceAlbumsFiled()', 'a run that wrote tells the library')

/* ===== HeldByNobody.tsx's own ===== */

const heldShown = Number(piece(HELD, /export const HELD_SHOWN = (\d+)\n/, 'how many are listed')[1])
const flagNameOf = compiled(['flag'],
  `return ${piece(HELD, /const flagName = \(flag: HeldAnswer\['flags'\]\[number\]\): string => (\[flag\.album \|\| 'Unknown album', flag\.artist\]\.filter\(Boolean\)\.join\(' · '\))\n/, "a flag's name")[1]}`)
const albumNameOf = compiled(['album'],
  `return ${piece(HELD, /<span class="app-care-held-name" dir="auto">\{(\[album\.album \|\| 'Unknown album', album\.artist\]\.filter\(Boolean\)\.join\(' · '\))\}<\/span>/, "an album's name")[1]}`)
says(HELD, '<span class="app-care-held-path">{album.path}</span>', "an album's folder")
says(HELD, '<span class="app-care-held-path">{flagWords(flag)}</span>', "a flag's words")
const nameOf = compiled(['flag', 'flagName'], `return ${piece(HELD, /\n\s*const name = (flag \? flagName\(flag\) : 'The flag')\n/, 'the name said')[1]}`)
const saidOf = compiled(['how', 'users', 'name'],
  `return ${piece(HELD, /setSaid\((how === 'add' \? \(users\.length \? `\$\{name\}: given to \$\{users\.join\(', '\)\}` : `\$\{name\}: nobody to give it to`\) : `\$\{name\}: dismissed`)\)/, 'what a write says')[1]}`)
const showLabelOf = compiled(['all', 'albums'],
  `return ${piece(HELD, /\{(all \? 'Show fewer' : `Show all \$\{albums\.length\}`)\}/, 'Show all, Show fewer')[1]}`)
says(HELD, '{albums.length > HELD_SHOWN && (', 'Show all, when')
says(HELD, 'const shown = all ? albums : albums.slice(0, HELD_SHOWN)', 'the albums listed')
says(HELD, 'if (acting.current !== null) return', 'one write at a time')
says(HELD, 'load()\n    }\n    ;(how === \'add\' ? addFlagged(flagId) : dismissFlag(flagId)).then(', 'read again after each write')
says(HELD, '{answer.flags.length > 0 && (', 'the flags, when')
says(HELD, "{refused || problem ? <p class=\"app-care-problem\">{refused || problem}</p> : said && <p class=\"app-visually-hidden\">{said}</p>}", 'what is said, and what is shown')

const words = {
  title: piece(PAGE, /<h1 class="pl-large-title">([^<]+)<\/h1>/, 'the title')[1],
  reading: piece(PAGE, /<div class="pl-spinner" aria-label="([^"]+)" \/>/, 'reading')[1],
  tryAgain: piece(PAGE, /onClick=\{retry\}>\n\s*(Try again)\n/, 'try again')[1],
  rescanTitle: piece(PAGE, /<h2 id="app-care-rescan" class="app-care-title">([^<]+)<\/h2>/, "Rescan's heading")[1],
  rescan: piece(PAGE, /\{rescanning \? '[^']+' : '([^']+)'\}/, 'Rescan')[1],
  rescanning: piece(PAGE, /\{rescanning \? '([^']+)' : '[^']+'\}/, 'Rescanning')[1],
  //? (main's 3.0.10) the heading names the runs drawn (runsTitle, every case in `runsTitles`): this, the Get runs
  //? alone's - (F3a) the apps draw every case
  runsTitle: C.runsTitle({ bulk: true, audio: false }),
  narrowTo: piece(PAGE, /<span class="app-care-label">([^<]+)<\/span>/, 'Narrow to')[1],
  narrowPrompt: piece(PAGE, /placeholder="([^"]+)"/, "Narrow to's prompt")[1],
  checking: piece(PAGE, /\n\s*plan: targets \? planWords\(kind, targets\.length, care\.narrow\) : '([^']+)',\n/, 'checking')[1],
  readFailed: C.READ_FAILED,
  checkFailed: C.CHECK_FAILED,
  rereadFailed: C.REREAD_FAILED,
  careLine: C.CARE_LINE,
  rescanWords: C.RESCAN_WORDS,
  labels: C.BULK_LABELS,
  titles: C.BULK_TITLES,
  kinds: B.BULK_KINDS,
  noPermission: piece(ROUTES, /export const MANAGING_ADMINS_ONLY = (NO_PERMISSION)\n/, 'neither part, its words')[1] === 'NO_PERMISSION' ? P.NO_PERMISSION : null,
  //? In nobody's library
  heldTitle: piece(HELD, /class="app-care-title" tabIndex=\{-1\}>([^<]+)<\/h2>/, "In nobody's library")[1],
  heldLoading: piece(HELD, /<p class="app-care-note">(Loading…)<\/p>/, 'loading')[1],
  heldFailed: piece(HELD, /\{ failed: "(Couldn't read who has which albums\.)" \}/, "the list couldn't be read")[1],
  flagged: piece(HELD, /<h3 class="app-care-heading">([^<]+)<\/h3>/, 'Flagged downloads')[1],
  addForThem: piece(HELD, /onClick=\{\(\) => act\(flag\.id, 'add'\)\}>\n\s*([^\n]+)\n/, 'Add for them')[1],
  dismiss: piece(HELD, /onClick=\{\(\) => act\(flag\.id, 'dismiss'\)\}>\n\s*([^\n]+)\n/, 'Dismiss')[1],
  addFailed: piece(HELD, /how === 'add' \? "(Couldn't add it for them\.)" : "[^"]+"/, "Add, failed")[1],
  dismissFailed: piece(HELD, /how === 'add' \? "[^"]+" : "(Couldn't dismiss it\.)"/, 'Dismiss, failed')[1],
  heldShown,
}

/* ===== the cases ===== */

const ARTISTS = ['Sigur Rós', 'sigur rós', 'Björk', 'Bjork', 'Émile', 'ABBA', 'abba', 'The Beatles', '10cc', '日本', 'Ølafur',
  '', 'a', 'Σίσυφος', 'ΣΊΣΥΦΟΣ']
const TITLES = ['( )', 'Ágætis byrjun', 'Debut', 'Post', 'Été', 'Abbey Road', '', '1999', 'Æther', 'aether', 'The Slow Rush']
const EDITIONS = ['', '', 'Standard', 'Deluxe', '2011 Remaster', 'Japan']
const DISC_NAMES = [[], [], ['disc.jpg'], ['Disc2.png'], ['cd.jpg'], ['cd.jpg', 'disc1.jpg'], ['DISC.webp'], ['discography.png'], ['cover-disc.jpg']]
const MBIDS = ['', '', 'f1c3a4b2-0000-4000-8000-000000000001', 'f1c3a4b2-0000-4000-8000-000000000002', '   ']

let pathNo = 0
function album(over = {}) {
  pathNo++
  const artist = pick(ARTISTS)
  const title = pick(TITLES)
  const edition = pick(EDITIONS)
  const tracks = pick([0, 1, 2, 9, 12, 24])
  return {
    path: `${artist || 'Unknown'}/${title || 'Untitled'}${edition ? ` [${edition}]` : ''} #${pathNo}`,
    artist,
    album: title,
    edition,
    art: pick(['', '', 'file', 'embedded']),
    release_mbid: pick(MBIDS),
    disc_art: pick(DISC_NAMES),
    lyrics_count: pick([0, 0, 1, tracks]),
    track_count: tracks,
    total_size: pick([0, 1, 1048575, 1048576, 1572864, 524288000, 1073741823, 1073741824, 1610612736, 25 * 1073741824 + 123]),
    //? the rest of a LibraryAlbum that the scan's totals (groupAlbums) read
    year: '', duration: 0, formats: [], issues: [], ignored_issues: [], severity: 0, needs_attention: false, mixed_tags: false,
    ...over,
  }
}
const asPaths = (list) => list.map((each) => each.path)

//? the scan's albums, from the plain to the awkward - two pressings of one album, case and accents apart
const LIBRARIES = []
LIBRARIES.push([])
LIBRARIES.push([album({ artist: 'Sigur Rós', album: '( )', edition: '', path: 'Sigur Rós/( ) (2002)', art: '', release_mbid: MBIDS[2], disc_art: [], lyrics_count: 0, track_count: 8, total_size: 412 * 1048576 })])
LIBRARIES.push([
  album({ artist: 'Björk', album: 'Post', edition: 'Standard', path: 'Björk/Post (1995)' }),
  album({ artist: 'björk', album: 'POST', edition: 'Deluxe', path: 'Björk/Post (1995) [Deluxe]' }),
  album({ artist: 'Bjork', album: 'Post', edition: 'Japan', path: 'Bjork/Post (1995) [Japan]' }),
  album({ artist: 'ΣΊΣΥΦΟΣ', album: 'Α', path: 'Σίσυφος/Α' }),
  album({ artist: 'σίσυφος', album: 'α', path: 'Σίσυφος/α (2)' }),
])
for (let n = 0; n < 9; n++) LIBRARIES.push(Array.from({ length: between(1, 14) }, () => album()))

const TYPED = ['', ' ', '\u00a0\t', 'sigur', 'SIGUR ROS', ' sigur  rós ', 'bjork post', 'Björk Deluxe', 'Post 1995', 'japan',
  'ﬁ', 'σίσυφος', 'ΣΙΣΥΦΟΣ', 'nothing at all', '#3', '/', 'Unknown', 'é', 'e\u0301']

//? narrowing, the scope's words and line, over every library and words typed
const narrows = []
for (const [library, albums] of LIBRARIES.entries()) {
  for (const typed of TYPED) {
    const inScope = C.narrowAlbums(albums, typed)
    narrows.push({ library, typed, inScope: asPaths(inScope), scopeWords: C.scopeWords(typed),
      scopeLine: C.scopeLine(inScope.length, albums.length, typed) })
  }
}

//? what a run will do, said before it starts
const plans = []
for (const kind of B.BULK_KINDS) {
  for (const count of [0, 1, 2, 37]) {
    for (const typed of ['', '  ', 'Björk', ' sigur  rós ']) plans.push({ kind, count, typed, words: C.planWords(kind, count, typed) })
  }
}

//? which albums each kind takes, and deadwax's own disc art
const targets = []
for (const [library, albums] of LIBRARIES.entries()) {
  targets.push({ library, covers: asPaths(B.bulkTargets('covers', albums)), disc: asPaths(B.bulkTargets('disc', albums)),
    lyrics: asPaths(B.bulkTargets('lyrics', albums)) })
}
const ownDisc = []
for (const names of [...DISC_NAMES, ['Disc'], ['DİSC.jpg'], ['ＤＩＳＣ.jpg'], ['dis'], [''], ['x.jpg', 'DiSc 2.jpg']]) {
  ownDisc.push({ names, own: B.hasOwnDiscArt({ disc_art: names }) })
}
ownDisc.push({ names: null, own: B.hasOwnDiscArt({}) })

//? the scan's totals, and how old it is
const totals = LIBRARIES.map((albums, library) => ({ library, words: C.scanTotals(albums) }))
const NOW = 1763300000000
const ages = []
for (const loaded of [false, true]) {
  for (const stale of [false, true]) {
    for (const loading of [false, true]) {
      for (const scannedAt of [null, 0, NOW / 1000, NOW / 1000 - 59.4, NOW / 1000 - 59.6, NOW / 1000 - 61, NOW / 1000 - 3599,
        NOW / 1000 - 3600, NOW / 1000 - 86399, NOW / 1000 - 86400, NOW / 1000 - 2 * 86400 - 5, NOW / 1000 + 30]) {
        for (const scanSeconds of [0, 4, 12.347]) {
          for (const rescanning of [false, true]) {
            ages.push({ scan: { loaded, stale, loading, scannedAt, scanSeconds }, rescanning, now: NOW,
              words: C.scanAge({ loaded, stale, loading, scannedAt, scanSeconds }, rescanning, NOW) })
          }
        }
      }
    }
  }
}
const formatAges = []
for (const unix of [null, 0, NOW / 1000, NOW / 1000 - 0.4, NOW / 1000 - 0.5, NOW / 1000 - 30, NOW / 1000 - 59.5, NOW / 1000 - 60,
  NOW / 1000 - 119, NOW / 1000 - 3600, NOW / 1000 - 7199.5, NOW / 1000 - 86400, NOW / 1000 - 172799, NOW / 1000 - 172800,
  NOW / 1000 - 400 * 86400, NOW / 1000 + 5000]) {
  formatAges.push({ unix, now: NOW, words: F.formatAge(unix, NOW) })
}
const sizes = []
for (const bytes of [0, 1, 524287, 524288, 1048576, 1073217535, 1073217536, 1073741824, 1127428915.2, 1181116006, 1288490188.8,
  25 * 1073741824 + 123, 1099511627776]) {
  sizes.push({ bytes, words: F.formatSize(bytes) })
}

//? what the page says it is for, by the parts drawn - (main's 3.0.10) and with the fake FLAC check or without; and the
//? runs' heading the same way
const careLines = []
for (const rescan of [false, true]) {
  for (const bulk of [false, true]) {
    for (const audio of [false, true]) careLines.push({ rescan, bulk, audio, words: C.careLine({ rescan, bulk, audio }) })
  }
}
const runsTitles = []
for (const bulk of [false, true]) for (const audio of [false, true]) runsTitles.push({ bulk, audio, words: C.runsTitle({ bulk, audio }) })

//? a run's summary, over runs of every shape
const summaries = []
const shapes = [
  { total: 0, done: 0, written: 0, missing: 0, failed: 0 },
  { total: 1, done: 1, written: 1, missing: 0, failed: 0 },
  { total: 1, done: 0, written: 0, missing: 0, failed: 0 },
  { total: 2, done: 2, written: 0, missing: 1, failed: 1 },
  { total: 3, done: 3, written: 2, missing: 2, failed: 2 },
  { total: 60, done: 14, written: 13, missing: 1, failed: 0 },
  { total: 60, done: 14, written: 0, missing: 0, failed: 1 },
  { total: 5, done: 5, written: 0, missing: 0, failed: 0 },
]
for (let n = 0; n < 16; n++) {
  const total = between(1, 40)
  const done = chance(0.5) ? total : between(0, total)
  shapes.push({ total, done, written: between(0, 30), missing: pick([0, 0, 1, between(2, 12)]), failed: pick([0, 0, 1, between(2, 9)]) })
}
for (const kind of B.BULK_KINDS) {
  for (const shape of shapes) summaries.push({ kind, run: { ...shape, running: false }, words: B.bulkSummary(kind, { ...shape, running: false }) })
}

//? runs through runBulk itself: each album's outcome (or a throw), Stop asked before each album
async function runs() {
  const out = []
  const OUTCOMES = [{ written: 1 }, { missing: 1 }, { failed: 1 }, {}, { written: 3, missing: 2, failed: 1 }, 'throw']
  const cases = [
    { kind: 'covers', tracks: [12, 9, 1], outcomes: [{ written: 1 }, { missing: 1 }, { failed: 1 }], stopBefore: null },
    { kind: 'covers', tracks: [12, 9, 1], outcomes: [{ written: 1 }, 'throw', { written: 1 }], stopBefore: 0 },
    { kind: 'disc', tracks: [12, 9, 1], outcomes: [{ written: 1 }, 'throw', { written: 1 }], stopBefore: 2 },
    { kind: 'lyrics', tracks: [12, 9, 1], outcomes: [{ written: 10, missing: 2 }, 'throw', { failed: 1 }], stopBefore: null },
    { kind: 'lyrics', tracks: [0, 24], outcomes: ['throw', 'throw'], stopBefore: 1 },
    { kind: 'covers', tracks: [5], outcomes: [{ written: 1 }], stopBefore: 1 },
  ]
  for (let n = 0; n < 24; n++) {
    const length = between(1, 9)
    cases.push({ kind: pick(B.BULK_KINDS), tracks: Array.from({ length }, () => pick([0, 1, 7, 12])),
      outcomes: Array.from({ length }, () => pick(OUTCOMES)), stopBefore: chance(0.5) ? null : between(0, length) })
  }
  for (const each of cases) {
    const albums = each.tracks.map((tracks, at) => ({ path: `album ${at}`, track_count: tracks }))
    const progress = []
    let asked = 0
    const final = await B.runBulk(
      albums,
      async (album) => {
        const outcome = each.outcomes[albums.indexOf(album)]
        if (outcome === 'throw') throw new Error('no answer')
        return outcome
      },
      (run) => progress.push({ ...run }),
      () => asked++ >= (each.stopBefore ?? Infinity),
      failedAsOf(each.kind),
    )
    out.push({ ...each, progress, final, summary: B.bulkSummary(each.kind, final), behind: behindOf(final), result: resultOf(final, B.bulkSummary, each.kind) })
  }
  return out
}

//? each album's step: a picture's answer or refusal, lyrics' summary or refusal
const steps = []
for (const status of [404, 400, 403, 409, 422, 500, 502, 503, null]) {
  const caught = status === null ? new TypeError('Failed to fetch') : new ApiError(status)
  steps.push({ kind: 'picture', status, outcome: pictureOutcomeOf(caught, ApiError) })
}
for (const summary of [
  { written: 3, replaced: 1, missing: 2, instrumental: 1, failed: 0 },
  { written: 0, replaced: 0, missing: 0, instrumental: 0, failed: 0 },
  { written: 0, replaced: 0, missing: 0, instrumental: 4, failed: 2 },
]) {
  steps.push({ kind: 'lyrics', summary, outcome: lyricsOutcomeOf(summary) })
}
const failedAs = []
for (const kind of B.BULK_KINDS) {
  const as = failedAsOf(kind)
  for (const tracks of [0, 1, 12]) failedAs.push({ kind, tracks, failed: as ? as({ track_count: tracks }) : 1 })
}

//? the page as drawn: a scan to trust, Rescan's busy, the facts, the scope, each kind's albums, note, button and result
const pages = []
for (let n = 0; n < 60; n++) {
  const index = between(0, LIBRARIES.length - 1)
  const albums = LIBRARIES[index]
  const library = {
    loaded: chance(0.85), stale: chance(0.25), loading: chance(0.3), albums, problem: chance(0.08) ? 'LIBRARY_PATH is not set' : null,
    error: chance(0.15) ? 'boom' : null, scannedAt: pick([null, NOW / 1000 - 30, NOW / 1000 - 4000]), scanSeconds: pick([0, 3.2]),
  }
  const rescanning = chance(0.2)
  const care = { narrow: pick(TYPED), behind: { covers: chance(0.2), disc: chance(0.2), lyrics: chance(0.2) } }
  const real = realOf(library)
  const inScope = inScopeOf(C.narrowAlbums, library, care)
  const kinds = {}
  for (const kind of B.BULK_KINDS) {
    const found = targetsOf(real, care, kind, B.bulkTargets, inScope)
    const run = pick([null, null, { total: 7, done: 3, written: 2, missing: 1, failed: 0, running: true },
      { total: 7, done: 7, written: 5, missing: 1, failed: 1, running: false }])
    const stopping = !!(run && run.running && chance(0.5))
    kinds[kind] = {
      targets: found === null ? null : asPaths(found),
      note: planNoteOf(found, C.planWords, kind, care),
      run, stopping,
      stop: run && run.running ? stopLabelOf(stopping, run) : null,
      start: !(run && run.running) && found && found.length > 0 ? `${C.BULK_LABELS[kind]} · ${found.length}` : null,
      result: resultOf(run, B.bulkSummary, kind),
    }
  }
  pages.push({
    library: { ...library, albums: index }, rescanning, care, now: NOW,
    state: stateOf(library), real, busy: busyOf(rescanning, library),
    facts: factsOf(C.scanTotals, (scan, busy) => C.scanAge(scan, busy, NOW), library, rescanning),
    inScope: asPaths(inScope), scopeNote: scopeNoteOf(real, C.scopeLine, inScope, library, care), kinds,
  })
}

//? who sees what: every set of permissions, with logins on and off
const permissions = []
for (let bits = 0; bits < 64; bits++) {
  const list = P.PERMISSIONS.filter((_, at) => bits & (1 << at))
  const perms = new Set(list)
  const parts = P.careParts(perms)
  permissions.push({ permissions: list, parts, shown: adminOf(parts), care: P.managing(perms, true).care,
    heldOn: heldShownOf({ auth: 'on' }, parts), heldOff: heldShownOf({ auth: 'off' }, parts), heldNone: heldShownOf(undefined, parts) })
}

//? In nobody's library: its line, a flag's words and name, an album's name, what Add and Dismiss say, Show all
const held = { lines: [], flags: [], albums: [], said: [], show: [] }
for (const count of [0, 1, 2, 21, 1000]) held.lines.push({ count, words: M.heldByNobodyLine(count) })
for (const users of [[], ['ana'], ['ana', 'ben'], ['ana', 'ben', 'cy'], ['ana', 'ben', 'cy', 'dee']]) {
  for (const flagPath of [null, '', 'Björk/Post (1995)']) {
    for (const [album, artist] of [[null, null], ['', ''], ['Post', null], [null, 'Björk'], ['Post', 'Björk'], ['', 'Björk']]) {
      const flag = { id: 7, album_id: 3, artist, album, path: flagPath, release_mbid: null, users, created_at: 1763300000 }
      held.flags.push({ flag, words: M.flagWords(flag), name: flagNameOf(flag), said: nameOf(flag, flagNameOf) })
    }
  }
}
held.flags.push({ flag: null, name: null, said: nameOf(undefined, flagNameOf) })
for (const [albumTitle, artist] of [['', ''], ['Post', ''], ['', 'Björk'], ['Post', 'Björk']]) {
  held.albums.push({ album: albumTitle, artist, name: albumNameOf({ album: albumTitle, artist }) })
}
for (const how of ['add', 'dismiss']) {
  for (const users of [[], ['ana'], ['ana', 'ben', 'cy']]) {
    for (const name of ['Post · Björk', 'The flag']) held.said.push({ how, users, name, words: saidOf(how, users, name) })
  }
}
for (const all of [false, true]) for (const count of [21, 300]) held.show.push({ all, count, words: showLabelOf(all, { length: count }) })

/* ===== the fake FLAC check (F3a): lib/audioCheck.ts run as it is, and the page's and the store's own rules ===== */

//? its own seed, after every case above: the Get runs' cases stay the very ones they were
let checkSeed = 9187
const crand = () => (checkSeed = (checkSeed * 1103515245 + 12345) % 2147483648) / 2147483648
const cpick = (list) => list[Math.floor(crand() * list.length)]
const cbetween = (low, high) => low + Math.floor(crand() * (high - low + 1))
const cchance = (p) => crand() < p

//? the page: the check drawn by its part, offered from a real scan, not while it is behind, never on a server that can't
says(PAGE, '{parts.audio && runSection({', 'the check, by its part')
const cannotCheckOf = compiled(['library'],
  `return ${piece(PAGE, /\n\s*const cannotCheck = (library\.audioCheck\?\.available === false)\n/, 'a server that can check nothing')[1]}`)
const checkTargetsOf = compiled(['real', 'care', 'cannotCheck', 'audioTargets', 'inScope'],
  `return ${piece(PAGE, /\n\s*const checkTargets = (real && !care\.checkBehind && !cannotCheck \? audioTargets\(inScope\) : null)\n/, "the check's albums")[1]}`)
const checkPlanOf = compiled(['cannotCheck', 'cannotCheckWords', 'library', 'seesDetail', 'accessNow', 'checkTargets', 'checkPlanWords', 'care', 'inScope'],
  `return ${piece(PAGE, /\n\s*plan: (cannotCheck\n\s*\? cannotCheckWords\(library\.audioCheck\?\.missing, seesDetail\(accessNow\(\)\)\)\n\s*: checkTargets \? checkPlanWords\(checkTargets\.length, care\.narrow, inScope\.filter\(\(album\) => album\.audio_check\)\.length\) : 'Checking the library…'),\n/, "the check's note")[1]}`)
says(PAGE, 'count: checkTargets ? checkTargets.length : null,', "the check's count")
const checkResultOf = compiled(['check', 'checkSummary'],
  `return ${piece(PAGE, /\n\s*result: (check && !check\.running \? checkSummary\(check\) : ''),\n/, "the check's result")[1]}`)
says(PAGE, "children: check && !check.running ? FOUND_GROUPS.filter((group) => check.found[group].length > 0).map((group) => (", 'the lists, once it is over')
says(PAGE, '{FOUND_TITLES[group]} · {check.found[group].length}', "a group's heading")
says(PAGE, '{row.deleted && <span class="app-care-found-mark">{MARK_WORDS.deleted}</span>}', 'a deleted row, marked')
says(PAGE, "{...(row.deleted && !current ? { 'aria-disabled': 'true' as const } : {})}", 'a deleted row opens nothing')
const heardOf = compiled(['change'],
  `${piece(PAGE, /\n\s*(const to = change\.deleted \? null : change\.album\?\.path \?\? change\.from\n\s*if \(to === change\.from\) return)\n/, 'an edit heard')[1]}\n  return { to }`)
//? the store: an answer with no album is none; a 503 ends the run; never answered counts toward its end
says(RUNS, 'return answer?.album && Array.isArray(answer.songs) ? { answer } : { failed: CHECK_CALL_FAILED }', 'an answer with no album')
const checkCaughtOf = compiled(['caught', 'sayError', 'CHECK_CALL_FAILED', 'asSentence', 'ApiError', 'errorKind'],
  piece(RUNS, /\n\s*(const said = sayError\(caught, '', \{ failed: CHECK_CALL_FAILED, retry: true \}\)\n\s*const words = said\.endsWith\('\)'\) \? said : asSentence\(said\)\n\s*if \(caught instanceof ApiError && caught\.status === 503\) return \{ cannot: words \}\n[\s\S]*?\n\s*const kind = errorKind\(caught\)\n\s*return \{ failed: words, away: kind === 'offline' \|\| kind === 'timeout' \|\| kind === 'unreachable' \})\n/, 'a failed call, counted')[1])
says(RUNS, 'if (kept.check?.running || !targets.length) return', 'one check at a time, never of none')
says(RUNS, 'if (kept.check?.running && !kept.checkStopping) keep({ checkStopping: true })', 'Stop the check, once')
says(RUNS, "else keep({ check: now, checkStopping: false, checkBehind: now.answered > 0 ? true : kept.checkBehind })", 'a check that answered, behind')
says(RUNS, '() => kept.checkStopping || !ticket.current(),', 'the check stopped, asked before each album')
says(RUNS, 'if (run.measured > 0) announceAlbumsFiled()', 'a check that measured tells the library')
says(RUNS, 'if (!run || run.running) return\n  const next = foundMoved(run, from, to)', 'an edit heard, never while it runs')

const checkWords = {
  label: A.CHECK_LABEL, title: A.CHECK_TITLE, groups: A.FOUND_GROUPS, titles: A.FOUND_TITLES,
  awayLimit: A.AWAY_LIMIT, away: A.CHECK_AWAY, callFailed: A.CHECK_CALL_FAILED,
  //? what the page says while the scan in hand isn't one to trust
  checking: piece(PAGE, /: checkTargets \? checkPlanWords\(checkTargets\.length, care\.narrow, inScope\.filter\(\(album\) => album\.audio_check\)\.length\) : '([^']+)',\n/, "the check's checking")[1],
}

//? what the check will do, said before it starts - and what the page says on a server that can check nothing
const checkPlans = []
for (const count of [0, 1, 2, 212]) {
  for (const typed of ['', '  ', 'Björk', ' sigur  rós ']) {
    for (const withFlacs of [0, 1, 7]) checkPlans.push({ count, typed, withFlacs, words: A.checkPlanWords(count, typed, withFlacs) })
  }
}
const cannotWords = []
for (const missing of [null, '', 'numpy', 'soundfile', 'numpy, soundfile', ' numpy ,soundfile ', ',', ' , ', 'numpy,,soundfile']) {
  for (const detail of [false, true]) cannotWords.push({ missing, detail, words: A.cannotCheckWords(missing, detail) })
}

//? albums' answers, from the plain to the awkward: every state and verdict, songs cut off at a tie of the tenths, the
//? songs the album counts left out of its list, a flag with an issue the evidence doesn't say
const KHZ = [null, 16, 16.05, 16.15, 16.25, 15.95, 19.55, 19.6, 20.25, 20.35, 20.6, 21.05, 15.999, 0.05, 22.05]
const VERDICTS = ['lossy', 'borderline', 'padded', 'upsampled', 'nothing', 'nothing', 'borderline']
const SONG_WORDS = ['', 'Its sound stops at 16.0 kHz, as an MP3 does.', 'It uses 16 of its 24 bits.',
  'Nothing above 22 kHz at 96 kHz.', "It's in a bit depth deadwax can't read.", "Couldn't be checked: it went away.",
  'Ölafur’s “song” stops at 19.6 kHz.']
const ISSUES = ['looks_lossy', 'padded_24bit', 'looks_upsampled', 'mixed_quality']
const EVIDENCE = {
  looks_lossy: '7 of 12 songs stop at 16.0–16.2 kHz, as a lossy copy does.',
  padded_24bit: 'Every song uses 16 of its 24 bits.',
  looks_upsampled: '9 of 9 songs have nothing above 22 kHz at 96 kHz.',
}
function checkSong(file) {
  const state = cpick(['checked', 'checked', 'checked', 'checked', 'unreadable', 'failed'])
  if (state !== 'checked') {
    return { file, state, fresh: state === 'unreadable' && cchance(0.5), verdict: state === 'unreadable' ? 'unreadable' : null,
      findings: [], borderline: false, khz: null, fall_db: null, over_db: null, rate: null, bits: null, bits_used: null,
      words: cpick([SONG_WORDS[4], SONG_WORDS[5], '']), why: state === 'failed' ? 'it went away' : null }
  }
  const verdict = cpick(VERDICTS)
  const findings = verdict === 'lossy' ? ['lossy'] : verdict === 'padded' ? ['padded'] : verdict === 'upsampled' ? ['upsampled']
    : verdict === 'nothing' && cchance(0.1) ? ['upsampled'] : []
  return { file, state, fresh: cchance(0.6), verdict, findings, borderline: verdict === 'borderline', khz: cpick(KHZ),
    fall_db: cpick([null, 42.5]), over_db: cpick([null, 3.1]), rate: cpick([44100, 96000]), bits: cpick([16, 24]),
    bits_used: cpick([16, 24]), words: cpick(SONG_WORDS), why: null }
}
function checkAnswer(path) {
  const songs = Array.from({ length: cbetween(0, 7) }, (_, at) => checkSong(`${String(at + 1).padStart(2, '0')}.flac`))
  const checked = songs.filter((song) => song.state === 'checked')
  const flagged = cchance(0.35)
  const issues = flagged ? [...new Set(Array.from({ length: cbetween(1, 3) }, () => cpick(ISSUES)))] : []
  //? now and then the album's own counts aren't the list's (an answer read only for what is kept, an older shape)
  const skew = cchance(0.2) ? cbetween(1, 4) : 0
  const flacs = songs.length + (cchance(0.25) ? cbetween(1, 3) : 0)
  const album = {
    flacs, checked: checked.length, unchecked: flacs - songs.length, judged: cchance(0.15) ? flacs : checked.length,
    unreadable: songs.filter((song) => song.state === 'unreadable').length + (skew && cchance(0.5) ? 1 : 0),
    lossy: checked.filter((song) => song.verdict === 'lossy').length, padded: checked.filter((song) => song.verdict === 'padded').length,
    upsampled: checked.filter((song) => song.verdict === 'upsampled').length,
    suspect: checked.filter((song) => song.findings.length > 0).length + (skew && cchance(0.5) ? skew : 0),
    borderline: checked.filter((song) => song.verdict === 'borderline').length + (skew && cchance(0.5) ? skew : 0),
    flagged, issues, evidence: Object.fromEntries(issues.filter((code) => EVIDENCE[code]).map((code) => [code, EVIDENCE[code]])),
  }
  return { album_path: path, shape: 3, measured: songs.filter((song) => song.fresh).length, songs, album }
}
const CHECK_NAMES = [
  { path: 'Björk/Post (1995)', artist: 'Björk', album: 'Post', edition: '', disc_label: null },
  { path: 'Björk/Post (1995) [Deluxe]', artist: 'Björk', album: 'Post', edition: 'Deluxe', disc_label: '' },
  { path: 'Sigur Rós/( ) (2002) [CD 2]', artist: 'Sigur Rós', album: '( )', edition: 'Deluxe', disc_label: 'CD 2' },
  { path: 'Unknown/Untitled #4', artist: '', album: '', edition: '', disc_label: null },
  { path: 'Unknown/Untitled #5', artist: '', album: 'Untitled', edition: 'Japan' },
  { path: 'ABBA/x', artist: 'ABBA', album: '', edition: '', disc_label: 'Discs 1-2' },
]
const checkNames = CHECK_NAMES.map((album) => ({ album, name: A.foundName(album) }))
const checkAnswers = []
for (let n = 0; n < 64; n++) {
  const answer = checkAnswer(`Album ${n}`)
  const groups = A.groupsOf(answer)
  checkAnswers.push({ answer, groups, lines: Object.fromEntries(A.FOUND_GROUPS.map((group) => [group, A.foundLine(group, answer)])) })
}
//? the borderline line over every cut-off figure alone, and over two: the halves of the tenths to the even digit
for (const khz of KHZ) {
  for (const second of [undefined, 16.05, 20.6]) {
    const songs = [khz, ...(second === undefined ? [] : [second])].map((value, at) => ({ file: `${at}.flac`, state: 'checked',
      fresh: true, verdict: 'borderline', findings: [], borderline: true, khz: value, fall_db: null, over_db: null, rate: 44100,
      bits: 16, bits_used: 16, words: '', why: null }))
    const answer = { album_path: 'x', shape: 3, measured: songs.length, songs, album: { flacs: 12, checked: 12, unchecked: 0, judged: 12,
      unreadable: 0, lossy: 0, padded: 0, upsampled: 0, suspect: 0, borderline: songs.length, flagged: false, issues: [], evidence: {} } }
    checkAnswers.push({ answer, groups: A.groupsOf(answer), lines: Object.fromEntries(A.FOUND_GROUPS.map((group) => [group, A.foundLine(group, answer)])) })
  }
}

//? the check through runCheck itself: each album's outcome (an answer, a failure, one never answered, a 503, a throw),
//? Stop asked before each album
async function checkRuns() {
  const out = []
  const cases = [
    { outcomes: ['answer', 'answer', 'answer'], stopBefore: null },
    { outcomes: ['answer', 'failed', 'answer'], stopBefore: 0 },
    { outcomes: ['answer', 'throw', 'answer'], stopBefore: 2 },
    { outcomes: ['away', 'away', 'away', 'answer'], stopBefore: null },
    { outcomes: ['away', 'away', 'away'], stopBefore: null },
    { outcomes: ['away', 'away', 'answer', 'away', 'away', 'away', 'answer'], stopBefore: null },
    { outcomes: ['away', 'failed', 'away', 'away', 'answer'], stopBefore: null },
    { outcomes: ['answer', 'cannot', 'answer'], stopBefore: null },
    { outcomes: ['cannot', 'answer'], stopBefore: null },
    { outcomes: ['answer'], stopBefore: 1 },
  ]
  for (let n = 0; n < 24; n++) {
    const length = cbetween(1, 8)
    cases.push({ outcomes: Array.from({ length }, () => cpick(['answer', 'answer', 'answer', 'failed', 'away', 'throw', 'cannot'])),
      stopBefore: cchance(0.6) ? null : cbetween(0, length) })
  }
  for (const each of cases) {
    const albums = each.outcomes.map((_, at) => ({ ...cpick(CHECK_NAMES), path: `Folder ${at}`, audio_check: { unchecked: cbetween(1, 30) } }))
    const answers = each.outcomes.map((outcome, at) => outcome === 'answer' ? checkAnswer(`Folder ${at}`) : null)
    const progress = []
    let asked = 0
    const final = await A.runCheck(
      albums,
      async (album) => {
        const at = albums.indexOf(album)
        const outcome = each.outcomes[at]
        if (outcome === 'throw') throw new Error('no answer')
        if (outcome === 'answer') return { answer: answers[at] }
        if (outcome === 'cannot') return { cannot: "This server can't check FLAC files (deadwax is running without numpy)." }
        return { failed: outcome === 'away' ? "deadwax isn't answering." : 'That album is not inside the library.', away: outcome === 'away' }
      },
      //? each step's counts - its lists are the final's
      (run) => progress.push({ done: run.done, running: run.running, answered: run.answered, measured: run.measured, tally: { ...run.tally },
        cannot: run.cannot }),
      () => asked++ >= (each.stopBefore ?? Infinity),
    )
    out.push({ ...each, albums, answers, progress, final, summary: A.checkSummary(final), result: checkResultOf(final, A.checkSummary) })
  }
  return out
}

//? the summary over runs of every shape
const checkSummaries = []
for (let n = 0; n < 40; n++) {
  const total = cbetween(0, 300)
  const done = cchance(0.6) ? total : cbetween(0, total)
  const tally = {}
  for (const key of ['lossy', 'padded', 'upsampled', 'borderline', 'odd', 'unreadable', 'failed']) tally[key] = cpick([0, 0, 0, 1, 2, cbetween(3, 40)])
  const run = { ...A.startCheck(total), done, running: false, answered: cpick([0, done, Math.max(0, done - tally.failed)]),
    measured: cpick([0, 12]), tally, cannot: cpick([null, null, A.CHECK_AWAY, 'deadwax is running without numpy.']) }
  checkSummaries.push({ run, words: A.checkSummary(run) })
}
for (const tally of [{}, { lossy: 1 }, { padded: 1 }, { upsampled: 2 }, { failed: 1 }, { failed: 2 }, { borderline: 1, odd: 1, unreadable: 1 }]) {
  for (const answered of [0, 1, 2]) {
    const run = { ...A.startCheck(2), done: 2, running: false, answered, tally: { ...A.startCheck(0).tally, ...tally } }
    checkSummaries.push({ run, words: A.checkSummary(run) })
  }
}

//? what an edit does to the last run's lists: a rename followed, a delete marked, a folder it doesn't list left alone -
//? and what the page makes of what it heard
const movedRun = (() => {
  let run = A.startCheck(4)
  const folders = ['Björk/Post (1995)', 'Björk/Post (1995) [Deluxe]', 'Sigur Rós/( )', 'Bjo\u0308rk/Post (1995)']
  for (const [at, path] of folders.entries()) {
    const answer = checkAnswer(path)
    answer.album = { ...answer.album, flagged: true, issues: ['looks_lossy'], evidence: { looks_lossy: EVIDENCE.looks_lossy }, unreadable: at % 2 }
    run = A.addChecked(run, { ...CHECK_NAMES[at], path }, answer)
  }
  return { ...run, running: false }
})()
const checkMoved = []
for (const [from, to] of [['Björk/Post (1995)', 'Björk/Post (1995) [Japan]'], ['Björk/Post (1995)', null], ['Sigur Rós/( )', null],
  ['Nobody/Listed', 'Nobody/Else'], ['Bjo\u0308rk/Post (1995)', 'B/P'], ['björk/post (1995)', null]]) {
  const next = A.foundMoved(movedRun, from, to)
  checkMoved.push({ run: movedRun, from, to, moved: next, same: next === movedRun })
}
const checkHeard = []
for (const change of [
  { from: 'a/b', album: { path: 'a/c' }, deleted: false }, { from: 'a/b', album: { path: 'a/b' }, deleted: false },
  { from: 'a/b', album: null, deleted: false }, { from: 'a/b', album: null, deleted: true },
  { from: 'a/b', album: { path: 'a/c' }, deleted: true }, { from: 'a/b', deleted: false },
]) {
  checkHeard.push({ change, heard: heardOf(change) ?? { to: 'unheard' } })
}

//? a failed call, counted: a 503 ends the run; never answered, timed out or unreachable counts toward its end - the
//? words are lib/errorWords.ts's (held elsewhere), stood in for here by what the error was
const checkSteps = []
for (const [status, kind] of [[503, 'unreachable'], [503, 'refused'], [500, 'other'], [400, 'refused'], [403, 'not-allowed'],
  [401, 'not-allowed'], [404, 'not-found'], [502, 'unreachable'], [504, 'timeout'], [null, 'offline'], [null, 'timeout'], [null, 'other']]) {
  for (const said of ['Something went wrong.', 'deadwax said no (that album is not inside the library)']) {
    const caught = status === null ? new TypeError('Failed to fetch') : new ApiError(status)
    const outcome = checkCaughtOf(caught, () => said, A.CHECK_CALL_FAILED, (text) => `[${text}]`, ApiError, () => kind)
    checkSteps.push({ status, kind, said, outcome })
  }
}

//? the page's check as drawn: from a real scan or not, behind or not, a server that can check or not, over albums with
//? FLACs checked, unchecked and none
const CHECK_LIBRARIES = []
for (let n = 0; n < 8; n++) {
  CHECK_LIBRARIES.push(Array.from({ length: cbetween(0, 12) }, (_, at) => ({
    ...cpick(CHECK_NAMES), path: `${cpick(['Björk', 'Sigur Rós', 'ABBA', 'abba'])}/${cpick(['Post', 'Debut', '( )'])} #${n}.${at}`,
    audio_check: cchance(0.25) ? null : { unchecked: cpick([0, 0, 1, 12]), flacs: 12 },
  })))
}
const checkPages = []
for (let n = 0; n < 48; n++) {
  const library = cbetween(0, CHECK_LIBRARIES.length - 1)
  const albums = CHECK_LIBRARIES[library]
  const real = cchance(0.8)
  const care = { narrow: cpick(['', ' ', 'björk', 'SIGUR ROS', 'abba debut', 'nothing at all']), checkBehind: cchance(0.2) }
  const audioCheck = cpick([undefined, { available: true, missing: null }, { available: false, missing: 'numpy' },
    { available: false, missing: 'numpy, soundfile' }, { available: false, missing: null }])
  const detail = cchance(0.5)
  const cannotCheck = cannotCheckOf({ audioCheck })
  const inScope = C.narrowAlbums(albums, care.narrow)
  const found = checkTargetsOf(real, care, cannotCheck, A.audioTargets, inScope)
  checkPages.push({ library, real, care, audioCheck: audioCheck ?? null, detail, cannot: cannotCheck,
    targets: found === null ? null : found.map((album) => album.path),
    plan: checkPlanOf(cannotCheck, A.cannotCheckWords, { audioCheck }, (access) => access, () => detail, found, A.checkPlanWords, care, inScope) })
}

/* ===== output: plain ASCII ===== */

const BACKSLASH = String.fromCharCode(92)
function ascii(json) {
  let out = ''
  for (let i = 0; i < json.length; i++) {
    const unit = json.charCodeAt(i)
    out += unit < 0x7f ? json[i] : BACKSLASH + 'u' + unit.toString(16).padStart(4, '0')
  }
  return out
}
const flat = (value) => ascii(JSON.stringify(value))

async function main() {
  const ran = await runs()
  const checked = await checkRuns()
  const fixture = {
    about: "Library care (lib/libraryCare.ts, lib/bulkTargets.ts, lib/myLibrary.ts, lib/permissions.ts, lib/format.ts and lib/audioCheck.ts run as they are; app/LibraryCare.tsx's page, app/useLibraryCare.ts's steps and runs and app/HeldByNobody.tsx's words, read out of their source).",
    made_by: MADE_BY,
    made_from: Object.fromEntries(Object.keys(madeFrom).sort().map((key) => [key, madeFrom[key]])),
    words,
    libraries: LIBRARIES,
    narrows,
    plans,
    targets,
    ownDisc,
    totals,
    ages,
    formatAges,
    sizes,
    careLines,
    runsTitles,
    summaries,
    runs: ran,
    steps,
    failedAs,
    pages,
    permissions,
    held: [held],
    checkWords,
    checkPlans,
    cannotWords,
    checkNames,
    checkAnswers,
    checkRuns: checked,
    checkSummaries,
    checkMoved,
    checkHeard,
    checkSteps,
    checkLibraries: CHECK_LIBRARIES,
    checkPages,
  }
  const listedKeys = new Set(['libraries', 'narrows', 'plans', 'targets', 'ownDisc', 'totals', 'ages', 'formatAges', 'sizes', 'careLines',
    'runsTitles', 'summaries', 'runs', 'steps', 'failedAs', 'pages', 'permissions', 'held', 'checkPlans', 'cannotWords', 'checkNames',
    'checkAnswers', 'checkRuns', 'checkSummaries', 'checkMoved', 'checkHeard', 'checkSteps', 'checkLibraries', 'checkPages'])
  const body = [
    '{',
    Object.entries(fixture).map(([key, value]) => listedKeys.has(key)
      ? `  ${flat(key)}: [\n${value.map((row) => `    ${flat(row)}`).join(',\n')}\n  ]`
      : `  ${flat(key)}: ${flat(value)}`).join(',\n'),
    '}',
    '',
  ].join('\n')

  const counted = `${narrows.length} narrowings, ${ran.length} runs, ${summaries.length} summaries, ${pages.length} pages; `
    + `the check's ${checkAnswers.length} answers, ${checked.length} runs and ${checkPages.length} pages`
  if (CHECK) {
    if (!fs.existsSync(FIXTURE) || fs.readFileSync(FIXTURE, 'utf8') !== body) {
      console.log(`Library care's fixture differs from what the web app's TypeScript answers now: ${path.relative(REPO, FIXTURE)}.`)
      console.log(`Run node ${MADE_BY}, and see what the Swift port must follow.`)
      process.exit(1)
    }
    console.log(`Library care's fixture matches the web app's TypeScript (${counted}).`)
  } else {
    fs.mkdirSync(path.dirname(FIXTURE), { recursive: true })
    fs.writeFileSync(FIXTURE, body)
    console.log(`Wrote ${path.relative(REPO, FIXTURE)}: ${counted}, ${Math.round(body.length / 1024)} KB`)
  }
}

main().catch((error) => {
  console.error(error)
  process.exit(1)
})

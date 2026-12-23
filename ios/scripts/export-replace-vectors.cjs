#!/usr/bin/env node
/**
 * Find another copy, for the apps (F4c - notes/ios.md "Find Another Copy in the apps' Requests (F4c, 23 Dec)"): what the
 * web app's own TypeScript answers, written as a fixture for the Swift port in
 * ios/DeadwaxKit/Sources/DeadwaxCore/ReplaceCopy.swift - and for the rows, the board, the overlays and what is announced
 * of a download that replaces a copy (Requests.swift, RequestOverlays.swift, RequestsWatch.swift) - to replay
 * (Tests/DeadwaxCoreTests/ReplaceVectorTests.swift).
 *
 * Compiles lib/replaceCopy.ts, lib/requestsView.ts, lib/downloadOverlay.ts and lib/songs.ts with what they import, and
 * app/pressingLists.ts alone (its one import of a component is a type), and runs them as they are. Writes ios/DeadwaxKit/Tests/DeadwaxCoreTests/Fixtures/requests/replace-vectors.json:
 *
 *   words       every sentence and label of replaceCopy.ts
 *   labels, heads, leftOut, offers, qualities, confirms
 *               the ask's rules over their inputs: who is offered it, Sources' lines, the question before a Get (drawn by
 *               the apps' next slice)
 *   anothers    app/pressingLists.ts anotherGet over real pressings (tests/fixtures/pressings/): the album's own pressing
 *               and the body a search for another copy of it sends - and none for a list broken off, a pressing not in it
 *               and an album with no release group
 *   folders     whether the folder a question named is the one its search was for (useCandidateSearch.ts `download`'s own
 *               comparison): the same accent spelled two ways is two folders
 *   states      each state deadwax sends, and one it doesn't: its heading, its tone, whether Clear done leaves it, what a
 *               settled row says with no sentence
 *   buttons     the answers' buttons, each state over lists of answers
 *   counts      a held copy's counts
 *   refusals    whether the check refused the copy a row is at
 *   answered    whether an answer pressed has been acted on
 *   notices     a refused copy's notice: its text, whether it is the error, and the reason then
 *   rows        one download at a time, in deadwax's own words, through the whole board
 *   boards      seeded boards of replaces among ordinary downloads: every row, the notice and the replace's own part
 *               included, what is arriving, clearable, the old badge's count and what Clear done takes
 *   changes     runs of such boards: what a screen reader hears
 *
 * The ordinary board's vectors are export-requests-vectors.cjs's, and none of theirs changed for this: a download that
 * replaces nothing is drawn as it was.
 *
 * Every random choice is seeded, and the output is plain ASCII, so a run on any machine writes the same bytes. Never edit
 * the fixture by hand - change the TypeScript, then run this.
 *
 *   node ios/scripts/export-replace-vectors.cjs           write the fixture
 *   node ios/scripts/export-replace-vectors.cjs --check   write nothing; exit 1 when the fixture differs
 *
 * Needs ui/node_modules (tsc) and a writable TMPDIR, as the sims do.
 */

const { execFileSync } = require('child_process')
const fs = require('fs'), os = require('os'), path = require('path')

const REPO = path.resolve(__dirname, '..', '..')
const UI = path.join(REPO, 'ui')
const FIXTURE = path.join(REPO, 'ios', 'DeadwaxKit', 'Tests', 'DeadwaxCoreTests', 'Fixtures', 'requests', 'replace-vectors.json')
const CHECK = process.argv.includes('--check')
const OUT = fs.mkdtempSync(path.join(os.tmpdir(), 'deadwax-replace-vectors-'))

execFileSync(path.join(UI, 'node_modules/.bin/tsc'), [
  'src/lib/replaceCopy.ts', 'src/lib/requestsView.ts', 'src/lib/downloadOverlay.ts',
  //? what app/pressingLists.ts imports
  'src/lib/pressings.ts', 'src/lib/releasePayload.ts', 'src/lib/songs.ts',
  '--rootDir', 'src', '--outDir', OUT, '--module', 'commonjs', '--target', 'es2022',
  '--skipLibCheck', '--moduleResolution', 'node', '--lib', 'es2022,dom',
], { cwd: UI, stdio: 'inherit' })

const R = require(path.join(OUT, 'lib/replaceCopy.js'))
const V = require(path.join(OUT, 'lib/requestsView.js'))
const O = require(path.join(OUT, 'lib/downloadOverlay.js'))
const A = require(path.join(OUT, 'lib/audioCheck.js'))

/** app/pressingLists.ts, compiled by itself: no component comes with it. */
function pressingLists() {
  const ts = require(path.join(UI, 'node_modules/typescript'))
  const js = ts.transpileModule(fs.readFileSync(path.join(UI, 'src/app/pressingLists.ts'), 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 },
  }).outputText
  fs.mkdirSync(path.join(OUT, 'app'), { recursive: true })
  fs.writeFileSync(path.join(OUT, 'app/pressingLists.js'), js)
  return require(path.join(OUT, 'app/pressingLists.js'))
}
const L = pressingLists()

/** Whether a component's source still says `words` - for the words it builds inline. */
function sourceHas(file, words) {
  if (!fs.readFileSync(path.join(UI, file), 'utf8').includes(words)) throw new Error(`${file} no longer says ${words}`)
  return words
}

/* ===== seeded randomness ===== */

let seed = 41201
const rand = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648
const pick = (list) => list[Math.floor(rand() * list.length)]
const between = (low, high) => low + Math.floor(rand() * (high - low + 1))
const chance = (p) => rand() < p

const NOW = 1798000000000
const plusZero = (ms) => new Date(ms).toISOString().replace('.000Z', '+00:00')

/** Undefined fields left out, as JSON leaves them. */
function clean(object) {
  return Object.fromEntries(Object.entries(object).filter(([, value]) => value !== undefined))
}

/* ===== the words ===== */

function words() {
  //? JobCard.tsx names the question for a screen reader inline
  sourceHas('src/app/JobCard.tsx', 'aria-label={`Replace ${row.title}?`}')
  return {
    findAnother: R.FIND_ANOTHER, finding: R.FINDING, applyFirst: R.APPLY_FIRST,
    notFound: R.NOT_FOUND, listBroken: R.LIST_BROKEN, askFailed: R.ASK_FAILED,
    sourcesTitle: R.SOURCES_TITLE, flacOnly: R.FLAC_ONLY,
    confirmAction: R.CONFIRM_ACTION, confirmCancel: R.CONFIRM_CANCEL,
    toReplace: R.TO_REPLACE, askingNext: R.ASKING_NEXT,
    checking: R.CHECKING, replacing: R.REPLACING, checkingBrief: R.CHECKING_BRIEF, replacingBrief: R.REPLACING_BRIEF,
    replaceOff: R.REPLACE_OFF, notAsked: R.NOT_ASKED, noFolderWhy: R.NO_FOLDER_WHY, otherSearchWhy: R.OTHER_SEARCH_WHY,
    replaceAnywayQuestion: R.REPLACE_ANYWAY_QUESTION, notNow: R.NOT_NOW, questionLabel: 'Replace Dummy?',
    issues: A.AUDIO_ISSUES,
  }
}

/* ===== the ask: who is offered it, Sources' lines, the question before a Get ===== */

const labels = () => ['Moon Safari', ' Moon Safari ', '', '  '].map((name) => ({ name, said: R.findAnotherLabel(name) }))

const UNKNOWN_SOURCE = "deadwax doesn't know who this copy came from, so nobody is left out."

const heads = () => [null, { words: null }, { words: '' }, { words: ` ${UNKNOWN_SOURCE} ` }, { words: UNKNOWN_SOURCE }]
  .map((replaces) => ({ replaces: replaces && { path: 'Air/Moon Safari (1998)', known: replaces.words === null, people: [], ...replaces }, lines: R.sourcesHead(replaces) }))

const leftOut = () => [
  null,
  { reason: 'source', why: null, words: 'The copy you have came from here', at: null },
  { reason: 'refused', why: 'lossy', words: 'Their copy looked lossy, 20 Dec', at: '2026-12-20T10:00:00+00:00' },
  { reason: 'refused', why: 'new', words: '  ', at: null },
].map((each) => ({ leftOut: each, said: R.leftOutWords({ left_out: each }) }))

function offers() {
  const RELEASE = '76df3287-6cda-33eb-8e9a-044b5e15ffdd', GROUP = 'ad44f6e1-0a7c-31b0-9e1d-2f0b2b0c4a3d'
  const out = []
  for (const permissions of [['request', 'library'], ['request'], ['library'], [], ['request', 'edit', 'library', 'downloads', 'server', 'people']]) {
    for (const outstanding of [[], ['looks_lossy'], ['padded_24bit'], ['missing_art', 'looks_upsampled'], ['missing_art'], ['no_release']]) {
      for (const [release_mbid, release_group_mbid] of [[RELEASE, GROUP], [RELEASE, ''], ['', GROUP], [null, null], [' ', GROUP], [` ${RELEASE} `, GROUP]]) {
        for (const checks of [true, false]) {
          out.push({
            permissions, outstanding, release: release_mbid, group: release_group_mbid, checks,
            offer: R.offerFor({ release_mbid, release_group_mbid }, outstanding, new Set(permissions), checks),
          })
        }
      }
    }
  }
  return out
}

function qualities() {
  const file = (bits_per_sample, sample_rate, format = 'flac') => clean({ filename: 'a', format, bits_per_sample, sample_rate })
  const FILES = [
    null, [], [file(16, 44100), file(16, 44100)], [file(24, 96000)], [file(16, 44100), file(24, 96000)], [file(24, 88200)],
    [file(24, 176400), file(24, 192000)], [file(null, null)], [file(undefined, 44100)], [file(16, undefined)], [file(0, 0)],
    [file(16, 44100), file(undefined, 48000, 'mp3')], [file(16, 44100, '')], [file(24, 44056)],
  ]
  const ALBUMS = [
    { formats: ['flac'], total_size: 412 * 1024 * 1024 }, { formats: [], total_size: 0 }, { formats: ['flac', 'mp3'], total_size: 1.3 * 1024 ** 3 },
    { formats: ['', 'flac'], total_size: 1 }, {},
  ]
  const out = []
  for (const files of FILES) for (const album of ALBUMS) out.push({ files, album, said: R.oldQuality(files, album) })
  return out
}

const confirms = () => [
  { album: 'Moon Safari', artist: 'Air', songs: 10, path: 'Air/Moon Safari (1998)', has: 'FLAC 16/44.1', gets: 'FLAC 24/96', from: 'bob' },
  { album: 'Moon Safari', artist: '', songs: 1, path: 'Air/Moon Safari (1998)', has: 'FLAC · 412 MB', gets: 'FLAC', from: 'bob' },
  { album: ' ', artist: 'Air', songs: 0, path: 'Air', has: 'FLAC', gets: 'FLAC 16/44.1', from: 'vinyl head' },
  { album: ' Björk ', artist: ' Björk ', songs: 12, path: 'Björk/Björk', has: 'FLAC 16-24/44.1-96', gets: 'FLAC 16/44.1', from: 'b' },
].map((input) => ({ input, said: R.confirmWords(input) }))

/* ===== the album's own pressing, and which folder a search was for ===== */

function anothers() {
  const read = (name) => JSON.parse(fs.readFileSync(path.join(REPO, 'tests/fixtures/pressings', `${name}.json`), 'utf8'))
  const third = read('third'), wish = read('wish-you-were-here-experience')
  //? MusicBrainz's own answer names the group on each release; the fixtures keep it once, at the top
  const group = (from, credit) => ({ id: from.group.id, title: from.group.title, 'first-release-date': '2008-04-08', 'artist-credit': credit })
  const PORTISHEAD = [{ name: 'Portishead', joinphrase: '', artist: { id: '8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11', name: 'Portishead' } }]
  const lists = {
    third: { releases: third.releases.slice(0, 5) },
    'third, its group on each': { releases: third.releases.slice(0, 5).map((release) => ({ ...release, 'release-group': group(third, PORTISHEAD) })) },
    'third, broken off': { releases: third.releases.slice(0, 2), problem: 'MusicBrainz stopped part way.' },
    wish: { releases: wish.releases },
    none: { releases: [] },
  }
  const album = (more) => ({
    path: 'Portishead/Third (2008)', artist: 'Portishead', album: 'Third', release_mbid: third.releases[2].id, release_group_mbid: third.group.id,
    track_count: 11, formats: ['flac'], total_size: 312475648, ...more,
  })
  const cases = [
    //? the third of the list, never its first nor the usual one
    ['its own pressing', 'third', album()],
    ['its own pressing, the group with it', 'third, its group on each', album()],
    ['another of them', 'third, its group on each', album({ release_mbid: third.releases[4].id })],
    ['the scan has no name for the album', 'third, its group on each', album({ album: '' })],
    ['its ids in white space', 'third', album({ release_group_mbid: ` ${third.group.id} ` })],
    ['the release in white space is no release of the list', 'third', album({ release_mbid: ` ${third.releases[2].id} ` })],
    ['not among them', 'third', album({ release_mbid: '00000000-0000-4000-8000-000000000000' })],
    ['no release named', 'third', album({ release_mbid: '' })],
    ['no release group', 'third', album({ release_group_mbid: '' })],
    ['a list broken off, the pressing in it', 'third, broken off', album({ release_mbid: third.releases[0].id })],
    ['no pressings at all', 'none', album()],
    ['another album', 'wish', album({ path: 'Pink Floyd/Wish You Were Here (1975)', artist: 'Pink Floyd', album: 'Wish You Were Here', release_mbid: wish.releases[0].id, release_group_mbid: wish.group.id })],
  ]
  return {
    lists: Object.entries(lists).map(([name, list]) => ({ name, answer: { id: name, ...list } })),
    cases: cases.map(([about, list, from]) => ({ about, list, album: from, request: L.anotherGet(from, lists[list]) })),
  }
}

/** The comparison is the hook's own line (`named !== search.replaces`), which no script can compile. */
function folders() {
  sourceHas('src/hooks/useCandidateSearch.ts', 'if (named === undefined || named !== search.replaces) return false')
  const composed = 'Bj\u00f6rk/Debut (1993)', decomposed = 'Bjo\u0308rk/Debut (1993)'
  const same = (named, searched) => named === searched
  return [
    ['Portishead/Dummy (1994)', 'Portishead/Dummy (1994)'], ['Portishead/Dummy (1994)', 'Portishead/Third (2008)'],
    ['Portishead/Dummy (1994)', 'portishead/dummy (1994)'], ['Portishead/Dummy (1994)', 'Portishead/Dummy (1994) '],
    [composed, composed], [decomposed, decomposed], [composed, decomposed], [decomposed, composed],
  ].map(([named, searched]) => ({ named, searched, same: same(named, searched) }))
}

/* ===== the replace's own rules ===== */

//? every state deadwax sends (src/replace_copy.py row_state), and one no server sends
const STATES = ['coming', 'checking', 'replacing', 'held', 'paused', 'stopped', 'moving', 'failed', 'cancelled', 'replaced', 'kept', 'ended']
const UNKNOWN = 'weighing'

const states = () => [...STATES, UNKNOWN].map((state) => ({
  state, section: R.replaceSection(state), tone: R.replaceTone(state), stays: R.staysListed({ replaces: { state } }),
  fallback: R.DONE_FALLBACK[state] ?? null,
}))

const ANSWERS = [
  [], ['replace', 'another', 'keep'], ['replace', 'keep'], ['another'], ['finish'], ['keep', 'another', 'replace'], ['another', 'keep'],
  ['keep'], ['undo'], ['undo', 'another'], ['finish', 'keep'],
]

function buttons() {
  const out = []
  for (const state of [...STATES, UNKNOWN]) for (const answers of ANSWERS) out.push({ state, answers, buttons: R.replaceButtons({ state, answers }) })
  return out
}

const SUMMARY = { flacs: 10, checked: 9, unchecked: 1, judged: 9, unreadable: 0, lossy: 1, padded: 0, upsampled: 0, suspect: 1, borderline: 2, flagged: false, issues: [], evidence: {} }
const EVIDENCES = [
  null, SUMMARY, { flacs: 1, judged: 0, unreadable: 1 }, { flacs: 11, judged: 9, lossy: 2, borderline: 3, padded: 1, upsampled: 1, unreadable: 1 },
  { flacs: 10, judged: 10 }, { flacs: 0 }, {}, { flacs: 12, judged: 12, padded: 2, upsampled: 3 }, { flacs: 3, judged: 4 }, { flacs: 2 },
]
const counts = () => EVIDENCES.map((evidence) => ({ evidence, said: R.countsLine(evidence) }))

/* ===== deadwax's own sentences, as GET /download/jobs sends them (src/replace_copy.py row, src/poller.py) ===== */

const HELD_WORDS = 'This copy is waiting for you: 1 of its 10 songs looks like a fake FLAC, too few to refuse it.'
const PAUSED_WORDS = "This copy is downloaded, but it couldn't be put in place yet. There isn't enough room beside the album for the new songs."
const PAUSED_DETAIL = 'the new songs need 342 MB beside the old ones until they are swapped, and the library has 96 MB free'
const STOPPED_WORDS = "The replace didn't finish. 4 of this album's 10 songs are the new copy's and the rest are as they were. Something went wrong that deadwax didn't expect. Finish replacing to do the rest."
const EVIDENCE = "7 of 10 songs have nothing above 16.0 kHz. An MP3 of about 128 kbps stops there; a CD rip doesn't."
const SAID = `The copy from bob looks lossy (${EVIDENCE.replace(/\.$/, '')})`
const THREE_TRIED = 'Three copies were tried and none could replace yours. Your album is unchanged.'
const DAMAGED = 'The copy from bob was damaged (extra data after the end of 3 of 10 songs)'
//? (3.0.17) how a refused copy's sentence ends where the ask stopped short: `replaces.words` carries the error's own ending
const NO_OTHER = `${SAID} and there is no other source.`
const NONE_WOULD = `${SAID} and no other source would send it.`
const NOT_AGAIN = `${SAID}, and it wasn't tried again.`
const NOT_AGAIN_WHY = `${SAID}, and it wasn't tried again: already in your library: Air/Moon Safari (1998).`
//? ...and the server's own example of it: nothing the check found, so no evidence in it
const SAME = 'The copy from bob is the same copy you have and there is no other source.'
const REPLACED_WORDS = 'Replaced 10 songs with the copy from bob.'
const KEPT_WORDS = 'You kept the copy you have.'
const ENDED_WORDS = "Nothing was replaced. This album isn't as it was when you asked."

const refused = (text, more = {}) => clean({ kind: 'refused', text, said: SAID, from: 'bob', to: null, reason: EVIDENCE, ...more })
const damaged = (text, more = {}) => clean({ kind: 'damaged', text, said: DAMAGED, from: 'bob', to: null, reason: 'extra data after the end of 3 of 10 songs', ...more })
const replaces = (state, more = {}) => ({ path: 'Air/Moon Safari (1998)', state, why: null, evidence: null, words: null, answers: [], sources_left: 2, ...more })

const RELEASE = '76df3287-6cda-33eb-8e9a-044b5e15ffdd'
const job = (id, status, more = {}) => clean({
  id, artist: 'Air', album: 'Moon Safari', year: '1998', username: 'bob', directory: 'd', status, error: null, created_at: plusZero(NOW - 3600000),
  queue_position: null, progress: 0, state: null, speed: 0, bytes_transferred: 0, files_done: 0, files_total: 10, matched: true, attempt: 1,
  release_mbid: RELEASE, release_group_mbid: 'ad44f6e1-0a7c-31b0-9e1d-2f0b2b0c4a3d', edition: null, updated_at: plusZero(NOW - 60000), outcome: null, ...more,
})

const refusals = () => [
  { username: 'bob', notice: null }, { username: 'bob', notice: refused(`${SAID}.`) }, { username: 'vinylhead', notice: refused(`${SAID}.`) },
  { username: 'bob', notice: damaged(`${DAMAGED}.`) }, { username: '', notice: refused(`${SAID}.`, { from: '' }) },
].map((each) => ({ ...each, refused: R.checkRefused(each) }))

function answered() {
  const out = []
  for (const pressed of [{ answer: 'replace', state: 'held' }, { answer: 'keep', state: 'held' }, { answer: 'finish', state: 'stopped' }, { answer: 'another', state: 'failed' }]) {
    for (const now of [null, replaces('held', { answers: ['replace', 'another', 'keep'] }), replaces('held', { answers: ['another'] }), replaces('replacing'),
      replaces('stopped', { answers: ['finish'] }), replaces('failed', { answers: ['another'] }), replaces('failed'), replaces('kept')]) {
      out.push({ pressed, replaces: now, taken: R.answered(pressed, now) })
    }
  }
  return out
}

/** The copy a press is about, and whether a question asked over one still stands: the same download as it may be now. */
function questions() {
  const all = ['replace', 'another', 'keep']
  const held = replaces('held', { answers: all })
  const ASKED = [null, { answer: 'replace', seen: { state: 'held', peer: 'bob' } }, { answer: 'replace', seen: { state: 'held', peer: '' } },
    { answer: 'keep', seen: { state: 'held', peer: 'bob' } }, { answer: 'replace', seen: { state: 'paused', peer: 'bob' } }]
  const NOW_AT = [
    { about: 'as it was asked', username: 'bob', replaces: held }, { about: "another peer's copy, held too", username: 'sofaking', replaces: held },
    { about: 'the peer in other letters', username: 'Bob', replaces: held }, { about: 'no peer', username: null, replaces: held },
    { about: 'the state changed', username: 'bob', replaces: replaces('paused', { answers: all }) },
    { about: 'being put in place', username: 'bob', replaces: replaces('replacing') },
    { about: 'the answer no longer offered', username: 'bob', replaces: replaces('held', { answers: ['another', 'keep'] }) },
    { about: 'a state no server sends', username: 'bob', replaces: replaces(UNKNOWN, { answers: all }) },
    { about: 'no longer a replace', username: 'bob', replaces: null },
  ]
  const out = []
  for (const now of NOW_AT) {
    const row = R.replaceRow({ username: now.username, notice: null, replaces: now.replaces })
    for (const asked of ASKED) out.push({ ...now, asked, seen: row && R.seenCopy(row), stands: R.questionStands(asked, row) })
  }
  return out
}

function notices() {
  const SHOUTED = SAID.replace('bob', 'FLAC_HUNTER')
  const DOWN = `${SAID}. slskd couldn't be reached to ask the next source; it asks again shortly.`
  return [
    { status: 'failed', error: null, notice: null },
    { status: 'failed', error: `${SAID}.`, notice: refused(`${SAID}.`, { moving: true }) },
    { status: 'failed', error: `${SAID}.`, notice: refused(`${SAID}, and the sources asked next wouldn't send it; asking the next.`, { moving: true }) },
    { status: 'failed', error: `${SAID}.`, notice: refused(DOWN, { moving: true }) },
    { status: 'failed', error: NO_OTHER, notice: refused(NO_OTHER) },
    { status: 'failed', error: NOT_AGAIN_WHY, notice: refused(NOT_AGAIN_WHY) },
    { status: 'downloading', error: null, notice: refused(`${SAID}. Now coming from vinylhead.`, { to: 'vinylhead' }) },
    { status: 'downloading', error: null, notice: refused(`${SHOUTED}. Now coming from slskd_fan.`, { from: 'FLAC_HUNTER', to: 'slskd_fan' }) },
    { status: 'downloading', error: null, notice: refused('ENOENT: /music/x', { kind: 'other' }) },
    { status: 'organized', error: null, notice: refused(`${SAID}. Now coming from vinylhead.`, { to: 'vinylhead' }) },
  ].map((each) => ({ ...each, text: V.noticeText(each.notice), words: V.noticeWords(each), isError: V.noticeIsError(each), reason: V.noticeReason(each) }))
}

/* ===== the board ===== */

/** The input as requestsView takes it. */
function webInput(input) {
  return {
    jobs: input.jobs, pending: input.pending, speeds: new Map(input.speeds), cancelling: new Set(input.cancelling),
    retrying: new Set(input.retrying), retryingSame: new Set(input.retryingSame), retryProblems: new Map(input.retryProblems),
    personal: input.personal, answering: new Map(input.answering),
  }
}

function boardOut(view) {
  return {
    sections: Object.fromEntries(V.SECTIONS.map((section) => [section, view.sections[section]])),
    arriving: view.arriving.map((row) => row.key), clearable: view.clearable, empty: view.empty,
  }
}

const quiet = (jobs, more = {}) => ({ jobs, pending: [], speeds: [], cancelling: [], retrying: [], retryingSame: [], retryProblems: [], personal: false, answering: [], ...more })

/** A board, and what the overlays beside it say: the old badge's count, and what Clear done takes. */
function drawn(input, now, about) {
  const overlays = { cancelling: new Set(input.cancelling), cleared: new Set(), pending: input.pending, retrying: new Set(input.retrying) }
  return clean({
    about, input, now, board: boardOut(V.requestsView(webInput(input), now)), activeCount: O.activeCount(input.jobs, overlays),
    finishedIds: O.finishedIds(input.jobs),
  })
}

const HELD = replaces('held', { why: 'findings', words: HELD_WORDS, answers: ['replace', 'another', 'keep'], evidence: SUMMARY })
const PAUSED = replaces('paused', { words: PAUSED_WORDS, detail: PAUSED_DETAIL, answers: ['replace', 'another', 'keep'] })
const STOPPED = replaces('stopped', { words: STOPPED_WORDS, answers: ['finish'], sources_left: 0 })

function rows() {
  const REFUSED = `${SAID}.`
  const three = `${REFUSED} ${THREE_TRIED}`
  const settled = (state, words, more = {}) => job(1, 'complete', { files_done: 10, replaces: replaces(state, { words }), ...more })
  const failed = (words, more = {}) => job(1, 'failed', { error: words, alternatives_left: 2, notice: refused(words), replaces: replaces('failed', { words, answers: ['another'], sources_left: 1 }), ...more })
  const one = (about, one, more = {}) => drawn(quiet([one], more), NOW, about)
  return [
    one('coming, queued', job(1, 'queued', { queue_position: 4, replaces: replaces('coming') })),
    one('coming, downloading', job(1, 'downloading', { files_done: 3, progress: 30, replaces: replaces('coming') }), { speeds: [[1, 1887436.8]] }),
    one('coming, being cancelled', job(1, 'downloading', { files_done: 3, progress: 30, replaces: replaces('coming') }), { cancelling: [1] }),
    one('coming, from the next source after a refusal', job(1, 'downloading', { username: 'vinylhead', attempt: 2, replaces: replaces('coming'), notice: refused(`${REFUSED.replace(/\.$/, '')}. Now coming from vinylhead.`, { to: 'vinylhead' }), earlier_sources: [{ username: 'bob', directory: 'd', refused: EVIDENCE }] })),
    one('being checked', job(1, 'organizing', { files_done: 10, progress: 100, replaces: replaces('checking') })),
    one('being checked, the job no longer active', job(1, 'complete', { files_done: 10, replaces: replaces('checking') })),
    one('being put in place', job(1, 'organizing', { files_done: 10, progress: 100, replaces: replaces('replacing') })),
    one('held', job(1, 'complete', { files_done: 10, replaces: HELD })),
    one('held, no source left', job(1, 'complete', { replaces: { ...HELD, answers: ['replace', 'keep'], sources_left: 0 } })),
    one('held, an answer on its way', job(1, 'complete', { replaces: HELD }), { answering: [[1, { answer: 'keep', state: 'held' }]] }),
    one('held, an answer refused', job(1, 'complete', { replaces: HELD }), { retryProblems: [[1, { text: "That answer isn't open for this download as it stands now. Look at it again.", detail: null }]] }),
    one('held, an earlier copy refused', job(1, 'complete', { username: 'vinylhead', replaces: HELD, notice: refused(`${REFUSED.replace(/\.$/, '')}. Now coming from vinylhead.`, { to: 'vinylhead' }) })),
    one('paused, for whoever runs deadwax', job(1, 'complete', { replaces: PAUSED })),
    one('paused, for anyone else', job(1, 'complete', { replaces: clean({ ...PAUSED, detail: undefined }) })),
    one('paused, its answer on its way', job(1, 'complete', { replaces: PAUSED }), { answering: [[1, { answer: 'replace', state: 'paused' }]] }),
    one('stopped part way', job(1, 'complete', { replaces: STOPPED })),
    one('refused, the next source being asked', job(1, 'failed', { error: REFUSED, notice: refused(REFUSED, { moving: true }), replaces: replaces('moving', { words: REFUSED }) })),
    one("refused, and the sources asked next wouldn't send it", job(1, 'failed', { error: REFUSED, notice: refused(`${SAID}, and the sources asked next wouldn't send it; asking the next.`, { moving: true }), replaces: replaces('moving', { words: REFUSED }) })),
    one('refused, three tried', failed(three)),
    one('refused, and there is no other source (3.0.17)', failed(NO_OTHER, { alternatives_left: 0, replaces: replaces('failed', { words: NO_OTHER, sources_left: 0 }) })),
    one('refused, and no other source would send it (3.0.17)', failed(NONE_WOULD)),
    one("refused, and it wasn't tried again (3.0.17)", failed(NOT_AGAIN_WHY, { replaces: replaces('failed', { words: NOT_AGAIN, answers: ['another'], sources_left: 1 }) })),
    one('refused as the copy you have, and there is no other source (3.0.17)', failed(SAME, { alternatives_left: 0, replaces: replaces('failed', { words: SAME, sources_left: 0 }) })),
    one('refused, its notice another sentence', failed(three, { error: null, notice: refused('Something else happened.') })),
    one('damaged, and no other source', job(1, 'failed', { error: `${DAMAGED}.`, notice: damaged(`${DAMAGED}.`), replaces: replaces('failed', { words: `${DAMAGED}.`, sources_left: 0 }) })),
    one('failed as any download does', job(1, 'failed', { error: 'the transfer errored', state: 'Completed, Errored', alternatives_left: 2, next_source: { lead: 'Next: x', summary: 'y' }, replaces: replaces('failed', { answers: ['another'] }) })),
    one('failed, the same source being asked again', job(1, 'failed', { error: 'the transfer errored', replaces: replaces('failed', { answers: ['another'] }) }), { retrying: [1], retryingSame: [1] }),
    one('failed, the next source being asked', job(1, 'failed', { error: 'the transfer errored', replaces: replaces('failed', { answers: ['another'] }) }), { answering: [[1, { answer: 'another', state: 'failed' }]] }),
    one('cancelled', job(1, 'cancelled', { replaces: replaces('cancelled', { answers: ['another'] }) })),
    one('a state no server sends', job(1, 'complete', { replaces: replaces(UNKNOWN, { words: 'Something new.', answers: ['keep'] }) })),
    one('replaced', settled('replaced', REPLACED_WORDS, { status: 'organized', outcome: 'filed' })),
    one('replaced, and no sentence', settled('replaced', null, { status: 'organized', outcome: 'filed' })),
    one('kept', settled('kept', KEPT_WORDS)),
    one('ended', settled('ended', ENDED_WORDS)),
    one('ended, whatever its outcome says', job(1, 'organized', { outcome: 'filed', replaces: replaces('ended', { words: ENDED_WORDS, detail: 'the old songs changed: 03 All I Need.flac' }) })),
    one('ended, and no sentence', settled('ended', null)),
    one('a server from before 3.0.14: no replaces at all', job(1, 'failed', { error: 'the transfer errored', alternatives_left: 2 })),
    drawn(quiet([job(1, 'complete', { replaces: HELD }), job(2, 'complete', { replaces: PAUSED }), job(3, 'failed', { error: 'x', alternatives_left: 2 })]), NOW, 'one solid button: the first replace'),
    drawn(quiet([job(3, 'failed', { error: 'x', alternatives_left: 2 }), job(1, 'complete', { replaces: HELD })]), NOW, 'one solid button: the first Another source'),
    drawn(quiet([job(1, 'failed', { replaces: replaces('moving', { words: REFUSED }) }), job(2, 'complete', { replaces: STOPPED })]), NOW, 'one solid button: past a row with nothing to press'),
  ]
}

/* ===== seeded boards ===== */

const WORDS = {
  held: [HELD_WORDS, "This copy is waiting for you: 2 of its 10 songs couldn't be checked."], paused: [PAUSED_WORDS], stopped: [STOPPED_WORDS],
  moving: [`${SAID}.`], failed: [null, null, `${SAID}. ${THREE_TRIED}`, NO_OTHER, NONE_WOULD, NOT_AGAIN, `${DAMAGED}.`], cancelled: [null],
  replaced: [REPLACED_WORDS, 'Replaced 9 songs with the copy from bob, and added 1 your copy lacked.', null], kept: [KEPT_WORDS, null], ended: [ENDED_WORDS, null],
}
const TAKES = {
  held: [['replace', 'another', 'keep'], ['replace', 'keep']], paused: [['replace', 'another', 'keep'], ['replace', 'keep']], stopped: [['finish']],
  failed: [['another'], []], cancelled: [['another'], []],
}
const STATUS = {
  coming: ['queued', 'downloading'], checking: ['organizing', 'complete'], replacing: ['organizing'], held: ['complete'], paused: ['complete'], stopped: ['complete'],
  moving: ['failed'], failed: ['failed'], cancelled: ['cancelled'], replaced: ['organized'], kept: ['complete'], ended: ['complete', 'organized'],
}

function seededJob(id) {
  const plain = chance(0.3)
  const state = pick(STATES)
  const status = plain ? pick(['queued', 'downloading', 'organizing', 'organized', 'complete', 'failed', 'cancelled']) : pick(STATUS[state])
  const words = plain ? null : pick(WORDS[state] ?? [null])
  const error = status === 'failed' ? words ?? pick(['the transfer errored', null]) : null
  const kind = words && words.startsWith(DAMAGED) ? damaged : refused
  const notice = status === 'failed' && words ? kind(words, state === 'moving' ? { moving: true } : {})
    : chance(0.2) ? refused(`${SAID}. Now coming from vinylhead.`, { to: 'vinylhead' }) : null
  return job(id, status, {
    album: pick(['Moon Safari', 'Dummy', '']), username: pick(['bob', 'bob', 'vinylhead', '']), edition: pick([null, 'Deluxe']),
    progress: pick([0, 12.5, 100]), files_done: between(0, 10), queue_position: pick([null, 4]), attempt: pick([1, 1, 2]), error, notice,
    alternatives_left: pick([0, 0, 2]), updated_at: plusZero(NOW - between(0, 300000) * 1000),
    outcome: status === 'organized' ? pick(['filed', 'already_there', 'partly_filed']) : pick([null, null, 'not_filed']),
    release_mbid: pick([RELEASE, RELEASE, null]), mine: pick([undefined, undefined, true, false]),
    replaces: plain ? undefined : clean(replaces(state, {
      words, answers: pick(TAKES[state] ?? [[]]), evidence: state === 'held' ? pick(EVIDENCES) : null,
      detail: chance(0.3) && words ? PAUSED_DETAIL : undefined,
    })),
  })
}

const subset = (ids, p) => ids.filter(() => chance(p))

/** The answers on their way in a look: one the row takes, pressed in the state it is in. */
function seededAnswers(jobs, p) {
  const takes = jobs.filter((each) => each.replaces && each.replaces.answers.length)
  return takes.filter(() => chance(p)).map((each) => [each.id, { answer: pick(each.replaces.answers), state: each.replaces.state }])
}

function seededInput() {
  const count = pick([1, 2, 3, 5, 8])
  const jobs = [...Array(count).keys()].map((at) => seededJob(at * 3 + between(1, 3)))
  const ids = jobs.map((each) => each.id)
  return quiet(jobs, {
    pending: chance(0.2) ? [clean({ key: 'pending-1', artist: 'Air', album: 'Moon Safari', username: 'bob', error: chance(0.5) ? "That didn't work." : undefined })] : [],
    speeds: subset(ids, 0.3).map((id) => [id, 524288]), cancelling: subset(ids, 0.1), retrying: subset(ids, 0.15), retryingSame: subset(ids, 0.4),
    retryProblems: subset(ids, 0.15).map((id) => [id, { text: "That didn't work.", detail: pick([null, 'POST failed']) }]),
    answering: seededAnswers(jobs, 0.3), personal: chance(0.3),
  })
}

function boards() {
  const out = []
  for (let number = 0; number < 80; number++) out.push(drawn(seededInput(), NOW + between(0, 100) * 1000))
  return out
}

/** The next look at the same downloads: some moved on, some gone, an answer pressed or taken, a refusal. */
function nextInput(input) {
  const jobs = []
  for (const each of input.jobs) {
    if (chance(0.1)) continue
    jobs.push(chance(0.35) ? { ...seededJob(each.id), album: each.album, edition: each.edition } : each)
  }
  const ids = jobs.map((each) => each.id)
  const kept = input.answering.filter(([id, pressed]) => {
    const now = jobs.find((each) => each.id === id)
    return now && !R.answered(pressed, now.replaces)
  })
  const fresh = seededAnswers(jobs, 0.3).filter(([id]) => !kept.some(([other]) => other === id))
  return {
    ...input, jobs, speeds: input.speeds.filter(([id]) => ids.includes(id)), cancelling: subset(ids, 0.15), retrying: subset(ids, 0.15), retryingSame: subset(ids, 0.4),
    retryProblems: subset(ids, 0.15).map((id) => [id, { text: "That didn't work.", detail: null }]), answering: [...kept, ...fresh],
  }
}

function changes() {
  const out = []
  for (let run = 0; run < 25; run++) {
    const inputs = [seededInput()]
    for (let step = 0; step < 4; step++) inputs.push(nextInput(inputs[inputs.length - 1]))
    const now = NOW + run * 1000
    const views = inputs.map((input) => V.requestsView(webInput(input), now))
    const steps = views.map((view, at) => {
      const said = V.changes(at === 0 ? null : views[at - 1], view)
      return { said: said.said, moved: said.moved, gone: [...said.gone] }
    })
    out.push({ now, inputs, steps })
  }
  return out
}

/* ===== out ===== */

function vectors() {
  return {
    words: words(), labels: labels(), heads: heads(), leftOut: leftOut(), offers: offers(), qualities: qualities(), confirms: confirms(),
    states: states(), buttons: buttons(), counts: counts(), refusals: refusals(), answered: answered(), questions: questions(), notices: notices(),
    rows: rows(), boards: boards(), changes: changes(),
    //? last, so no seeded board above changed
    anothers: anothers(), folders: folders(),
  }
}

/** JSON with every character outside printable ASCII as an escape, so the file holds none raw. */
const say = (value) => JSON.stringify(value, null, 1).replace(/[^\n -~]/g, (c) => `\\u${c.charCodeAt(0).toString(16).padStart(4, '0')}`) + '\n'

const made = say(vectors())
if (CHECK) {
  const committed = fs.existsSync(FIXTURE) ? fs.readFileSync(FIXTURE, 'utf8') : null
  if (committed !== made) {
    console.error(`  FAIL  ${path.relative(REPO, FIXTURE)} isn't what the web's TypeScript answers today - run node ios/scripts/export-replace-vectors.cjs, then port the change to DeadwaxCore and see ReplaceVectorTests pass`)
    process.exit(1)
  }
  console.log(`${path.relative(REPO, FIXTURE)} is what the web's TypeScript answers today`)
} else {
  fs.mkdirSync(path.dirname(FIXTURE), { recursive: true })
  fs.writeFileSync(FIXTURE, made)
  console.log(`wrote ${path.relative(REPO, FIXTURE)}`)
}

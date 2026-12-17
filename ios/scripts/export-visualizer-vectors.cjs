#!/usr/bin/env node
/**
 * The Mac visualizers' reading, V2a (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): what the approved
 * prototype's own analysis answers, written as vectors the Swift port (DeadwaxCore's SoundBands, SoundFeatures and
 * TempoFinder) replays in Tests/DeadwaxCoreTests/VisualVectorTests.swift - values within a tolerance, decisions equal.
 *
 * The prototype is a page outside the repo (deadwax-plans/visualizers/index.html, artifact version 1797289853-b051, all
 * five approved): App Design's ruling keeps it out, so this takes its path as an argument and refuses any page but the
 * approved one, by its sha256. Nothing of it is compiled or run whole. The pieces the reading ports - `clamp`, the band
 * and tempo state, `buildBands`, `analyse`, `resetTempo` and `findTempo` - are read out of its script by a pattern and
 * evaluated as written in a `vm` context, over EXPLICIT inputs: no AnalyserNode and no frame timing.
 *
 *   - bands: `buildBands`' 41 edges at each size the Swift uses (the analyser's size stubbed to it).
 *   - features: `analyse` frame by frame over made dB spectra (an integer recipe the Swift makes too: a seeded LCG,
 *     scenes of noise, a tone, kicks, a pink staircase, silence) - each band's dB, the flux (read through `odfMean`, set
 *     to 0 before each frame: flux = odfMean / 0.05), F and the rings.
 *   - tempo: `findTempo` every 50 slots over made onset curves (clicks at 90-180, the demo's dotted bass, random
 *     onsets, silence, a change of tempo), T after each call; T.beat set by a recipe before each.
 *   - punch: `analyse` at an exact 60 fps over a made kick (the demo's, 160 to 45 Hz) on low noise, its spectra from a
 *     stand-in analyser written to the Web Audio spec's formulas (Blackman, a plain DFT, 1/N, dB): each kick's punch
 *     peak, at eight placings of the frames against the kicks. The Swift reading's peak, from its own sound clock and
 *     2-hop rise, is held to their mean within 20% - the calibration.
 *
 * And the drawings' (V3a, notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"), the same way:
 *
 *   - bars: `buildBars` and `feedBars` (the Spectrum's levels) frame by frame at 60 fps over made dB spectra, the long
 *     and the short analysers' (`madeBarsDb`, which VisualDrawingTests makes too), at Detail 8, 112 and 256 and Decay
 *     0, 48 and 100 of 100 (0.03, 0.16 and 1 s), and once at 192 kHz: the reference each frame, the levels and caps at
 *     some.
 *   - covers: `readCover` over the page's five sample covers, each drawn by its own `DEMO_COVERS` code on a stand-in 2D
 *     context written to the canvas spec (gradients sampled at pixel centres, the arc's edge covered 8 x 8) - so the
 *     pixels are this script's, not a browser's - with the pixels (base64) and `coverMix` at 64 points.
 *   - palettes: `pal` at 64 points for Purple, Rainbow and Ember.
 *
 * And the Spectrograph's (V3b, notes/ios.md "Mac visualizers, V3b: the Metal host and the Spectrograph (16 Dec)"):
 *
 *   - spectrograph: `buildRows` and `feedSpec` frame by frame over the long analyser's made dB (`madeBarsDb`), Log and
 *     Linear, at 60 and 144 fps, at 48, 44.1 and 192 kHz - each frame's columns written and the head after, and the
 *     column (base64) at some. `feedSpec`'s WebGL is a stand-in that keeps what `texSubImage2D` is handed.
 *   - ramps: `ramp` for Magma, Purple, Ice and Grey, and Cover from the page's first colours and each sample cover's.
 *
 * And the Mandala's (V3c, notes/ios.md "Mac visualizers, V3c: the Mandala (16 Dec)"):
 *
 *   - mandala: `drawMand` frame by frame until the beat passes 64, at 2,560 x 1,600, over made inputs (`mandalaInput`,
 *     which MandalaTests makes too), its WebGL a stand-in that keeps each draw's uniforms: each frame's remakes, then its
 *     show pass - in MAND_FEED's and MAND_SHOW's orders, as Float32s.
 *
 * And the Burst's (V3d, notes/ios.md "Mac visualizers, V3d: the Burst (16 Dec)"):
 *
 *   - burst: `drawBurst` the same way, over the Mandala's inputs (F held through a pause, as the page's: it reads the
 *     sound only while playing) - each frame's remakes, then its show, in BURST_FEED's and BURST_SHOW's orders. uSpan
 *     is left out: the App's shaders take it from each pass's `res` (a departure, ruled).
 *
 * And the options' (V4b, notes/ios.md "Mac visualizers, V4b: the options (17 Dec)"), in "options", its pieces' digests
 * in its own made_from (so every line above is as it was, and the Mandala's and the Burst's runs, made functions, are
 * the same at their defaults):
 *
 *   - decay: `barDecaySeconds` and `waveDecaySeconds` at 0 to 100, and `secondsWords` for each.
 *   - bars: `drawBars` at Detail 8 and 256, 1,280 x 700 points at 1 and 2 pixels a point, on a stand-in 2D context that
 *     keeps each fillRect - each bar's and each cap's, in pixels.
 *   - carried: `buildBars` with `barWas` as Detail moves 112, 8, 256, 112, 37 between frames fed by `feedBars`.
 *   - across: `acrossGradient`'s stops for Cover, Purple, Rainbow and Ember; palRGB: `palRGB` at k/8 for all four.
 *   - bySound: By Sound's ease (index.html:551-555, wrapped as a function) over made rings and frame times, Cover and
 *     Purple between.
 *   - mandala: `drawMand` in Rainbow, `mMorph` set before frames 100 (playing) and 505 (paused) - its forms as they
 *     change; burst: `drawBurst` in Ember, Rainbow from frame 510 (paused).
 *
 * The page's other pieces aren't read. Never edit the fixture by hand.
 *
 *   node ios/scripts/export-visualizer-vectors.cjs <index.html>           write the fixture
 *   node ios/scripts/export-visualizer-vectors.cjs <index.html> --check   write nothing; exit 1 when it differs
 *
 * Writes ios/DeadwaxKit/Tests/DeadwaxCoreTests/Fixtures/visualizer/visualizer-vectors.json. Needs nothing but Node
 * (made on Node 20.12.2). No sim runs it: CI can't see the page.
 */

'use strict'

const crypto = require('crypto')
const fs = require('fs'), path = require('path'), vm = require('vm')

const APPROVED = 'd482bd5cce96617d50c35dda0d6545064e91e2f6cbf01f6200188e7a3a1ce1e2'
const REPO = path.resolve(__dirname, '..', '..')
const FIXTURE = path.join(REPO, 'ios', 'DeadwaxKit', 'Tests', 'DeadwaxCoreTests', 'Fixtures', 'visualizer', 'visualizer-vectors.json')
const MADE_BY = 'ios/scripts/export-visualizer-vectors.cjs'
const CHECK = process.argv.includes('--check')
const PAGE = process.argv.slice(2).find((arg) => arg !== '--check')

if (!PAGE) {
  console.error('usage: node ios/scripts/export-visualizer-vectors.cjs <the approved prototype index.html> [--check]')
  process.exit(2)
}
const bytes = fs.readFileSync(PAGE)
const sha256 = (data) => crypto.createHash('sha256').update(data).digest('hex')
if (sha256(bytes) !== APPROVED) {
  console.error(`refused: ${PAGE} is sha256 ${sha256(bytes)}, not the approved prototype's ${APPROVED}`)
  process.exit(1)
}
const page = bytes.toString('utf8')

/* ===== the pieces, read out by a pattern ===== */

const pieces = {}
function piece(what, pattern, into = pieces) {
  const found = pattern.exec(page)
  if (!found) throw new Error(`couldn't read ${what} out of the prototype - change this script with it`)
  into[what] = sha256(found[0])
  return found[0]
}
const SCRIPT = [
  piece('clamp', /^const clamp = .*$/m),
  piece('the band state', /^const NB = 40;.*\n^let bandEdge = .*\n^const F = .*$/m),
  piece('buildBands', /^function buildBands\(\) \{\n[\s\S]*?\n\}$/m),
  piece('the onset grid and T', /^const ODF_HZ = .*\n^const T = .*\n^function resetTempo\(\) .*$/m),
  piece('analyse', /^function analyse\(dt\) \{\n[\s\S]*?\n\}$/m),
  piece('findTempo', /^function findTempo\(\) \{\n[\s\S]*?\n\}$/m),
].join('\n') + `
globalThis.reach = {
  F, T, ring, bandDb, odf, get bandEdge() { return bandEdge },
  get odfMean() { return odfMean }, set odfMean(v) { odfMean = v }, push(v) { odf[odfAt] = v; odfAt = (odfAt + 1) % ODF_N },
}`

/** The pieces evaluated afresh, the fast analyser stubbed at `size` and `rate`, answering whatever `spectrum` holds. */
function prototype(rate, size) {
  const spectrum = new Float32Array(size / 2), none = { getFloatFrequencyData() {}, getFloatTimeDomainData() {} }
  const context = vm.createContext({
    Math, Float32Array, ctx: { sampleRate: rate }, anSpec: none, anL: none, anR: none,
    anFast: { fftSize: size, getFloatFrequencyData: (out) => out.set(spectrum) },
    freqDb: new Float32Array(size * 2), fastDb: new Float32Array(size / 2),
    timeL: new Float32Array(size * 4), timeR: new Float32Array(size * 4), timeM: new Float32Array(size * 4),
  })
  vm.runInContext(SCRIPT, context)
  vm.runInContext('buildBands()', context)
  return { reach: context.reach, spectrum, analyse: (dt) => context.analyse(dt), findTempo: () => context.findTempo() }
}

const round = (x) => Number(x.toPrecision(10))
const lcg = (s) => (Math.imul(s, 1664525) + 1013904223) >>> 0

/* ===== bands: the edges at each size ===== */

const SIZES = [[48000, 2048], [44100, 2048], [96000, 4096], [192000, 8192], [22050, 1024], [384000, 8192]]
const bands = SIZES.map(([rate, size]) => ({ rate, size, edges: [...prototype(rate, size).reach.bandEdge].map(round) }))

/* ===== features: analyse over made spectra (VisualVectorTests' `madeSpectrum` makes the same) ===== */

/** Frame f's dB at each of n bins: 30 frames each of noise, a tone, kicks, a pink staircase, then silence. */
function madeSpectrum(f, n, out) {
  let s = (f * 7919 + 1) >>> 0
  for (let i = 0; i < n; i++) {
    s = lcg(s)
    const jitter = (s % 1000) / 100
    if (f < 30) out[i] = -60 + jitter
    else if (f < 60) {
      const h = Math.round(i / 40), off = Math.abs(i - 40 * h)
      out[i] = h >= 1 && h <= 4 && off <= 1 ? -20 - 6 * (h - 1) - 12 * off : -110 + jitter
    } else if (f < 90) {
      const age = (f - 60) % 15
      out[i] = i >= 1 && i <= 12 ? -20 - 6 * age + jitter : -90 + jitter
    } else if (f < 120) out[i] = -30 - 3 * (31 - Math.clz32(Math.max(1, i))) + jitter
    else out[i] = -Infinity
  }
}
const FRAMES = 150
const FEATURE_RUNS = [{ rate: 48000, size: 2048, dt: 1 / 60, db: true }, { rate: 44100, size: 2048, dt: 0.01 }, { rate: 192000, size: 8192, dt: 1 / 60 }]
const features = FEATURE_RUNS.map(({ rate, size, dt, db }) => {
  const p = prototype(rate, size), frames = []
  for (let f = 0; f < FRAMES; f++) {
    madeSpectrum(f, size / 2, p.spectrum)
    p.reach.odfMean = 0
    p.analyse(dt)
    const F = p.reach.F
    frames.push({
      ...(db ? { db: [...p.reach.bandDb].map((x) => Math.round(x * 1e4) / 1e4) } : {}),
      flux: round(p.reach.odfMean / 0.05),
      F: ['low', 'mid', 'high', 'bright', 'noisy', 'level', 'peakDb', 'punch'].map((key) => round(F[key])),
      ring: [...p.reach.ring].map(round),
    })
  }
  return { rate, size, dt, frames }
})

/* ===== tempo: findTempo every 50 slots over made onset curves (VisualVectorTests' `madeCurve` makes the same) ===== */

/** The curve's 2,000 slots: each onset a 3-slot pulse (0.35, 1, 0.45), scaled. */
function madeCurve(name) {
  const slots = new Float64Array(2000)
  const pulse = (c, g) => { for (const [d, v] of [[0, 0.35], [1, 1], [2, 0.45]]) if (c + d < 2000) slots[c + d] += v * g }
  const clicks = (bpm, from, to) => { for (let j = 0; ; j++) { const c = from + Math.floor(j * 6000 / bpm + 0.5); if (c >= to) break; pulse(c, 1) } }
  const click = /^clicks (\d+)$/.exec(name)
  if (click) clicks(+click[1], 0, 2000)
  else if (name === 'dotted 112' || name === 'dotted 112 over a softer kick') {
    for (let step = 0; ; step++) {
      const c = Math.floor(step * 1500 / 112 + 0.5)
      if (c >= 2000) break
      if ([0, 3, 6, 8, 11, 14].includes(step % 16)) pulse(c, 1)
      if (name !== 'dotted 112' && step % 4 === 0) pulse(c, 0.5)
    }
  } else if (name === 'random 8%') {
    let s = 2024
    for (let i = 0; i < 2000; i++) { s = lcg(s); if (s % 100 < 8) slots[i] = ((s >>> 8) % 1000) / 1000 }
  } else if (name === '120 then 128 at 10 s') { clicks(120, 0, 1000); clicks(128, 1000, 2000) }
  else if (name !== 'silence') throw new Error(name)
  return slots
}
const CURVES = ['clicks 90', 'clicks 120', 'clicks 150', 'clicks 174', 'clicks 180', 'dotted 112', 'dotted 112 over a softer kick',
  'random 8%', 'silence', '120 then 128 at 10 s']
const tempo = CURVES.map((name) => {
  const p = prototype(48000, 2048), slots = madeCurve(name), T = p.reach.T, calls = []
  for (let i = 0; i < slots.length; i++) {
    p.reach.push(slots[i])
    if ((i + 1) % 50) continue
    T.beat = calls.length * 0.37
    T.pend = NaN
    p.findTempo()
    calls.push([round(T.bpm), round(T.conf), T.locked ? 1 : 0, round(T.cand), T.candN, Number.isNaN(T.pend) ? null : round(T.pend)])
  }
  return { name, calls }
})

/* ===== punch: a stand-in analyser at 60 fps over made kicks (VisualVectorTests' `madeKicks` makes the same) ===== */

const RATE = 48000, N = 2048, KICKS = [0.004, 0.002, 0.001, 0.0005, 0.00025, 0.000125], NOISE = 0.0001
/** 3.5 s: low noise (an LCG through a one-pole of 0.02) and a kick each 0.5 s from 0.25 s, each softer than the last. */
function madeKicks() {
  const out = new Float64Array(RATE * 3.5), r = 45 / 160, k = 2 * Math.PI * 160 * 0.12 / Math.log(r)
  let s = 12345, y = 0
  for (let i = 0; i < out.length; i++) { s = lcg(s); y += 0.02 * (s / 2147483648 - 1 - y); out[i] = y * NOISE }
  KICKS.forEach((a, j) => {
    const from = Math.round((0.25 + 0.5 * j) * RATE)
    for (let i = 0; i < 0.3 * RATE; i++) {
      const t = i / RATE, phase = t <= 0.12 ? k * (Math.pow(r, t / 0.12) - 1) : k * (r - 1) + 2 * Math.PI * 45 * (t - 0.12)
      const env = t < 0.004 ? 0.0001 * Math.pow(9500, t / 0.004) : t < 0.264 ? 0.95 * Math.pow(0.0001 / 0.95, (t - 0.004) / 0.26) : 0
      out[from + i] += a * env * Math.sin(phase)
    }
  })
  return out
}
/** The spec's analyser, written out: Blackman (alpha 0.16), the DFT with 1/N, 20 log10 |X|, no Nyquist bin. */
function standIn(sound, end, out) {
  const cos = new Float64Array(N), sin = new Float64Array(N), x = new Float64Array(N)
  for (let i = 0; i < N; i++) { cos[i] = Math.cos(2 * Math.PI * i / N); sin[i] = Math.sin(2 * Math.PI * i / N) }
  for (let i = 0; i < N; i++) {
    const w = 0.42 - 0.5 * Math.cos(2 * Math.PI * i / N) + 0.08 * Math.cos(4 * Math.PI * i / N)
    x[i] = (end - N + i >= 0 ? sound[end - N + i] : 0) * w
  }
  for (let k = 0; k < N / 2; k++) {
    let re = 0, im = 0
    for (let i = 0; i < N; i++) { const j = (k * i) & (N - 1); re += x[i] * cos[j]; im -= x[i] * sin[j] }
    out[k] = 20 * Math.log10(Math.hypot(re, im) / N)
  }
}
/** Each kick's punch peak (from 0.1 s before it to 0.4 s after), with the frames placed 0, 100 ... 700 frames after
 *  the kicks' own grid: a 60 fps frame falls anywhere against a kick, and the page's peak moves with it (0.28 to 0.81
 *  for the third kick). */
const ALIGNMENTS = [0, 100, 200, 300, 400, 500, 600, 700]
const kicks = (() => {
  const sound = madeKicks()
  const peaks = ALIGNMENTS.map((off) => {
    const p = prototype(RATE, N), punch = []
    for (let f = 1; f * 800 + off <= sound.length; f++) {
      standIn(sound, f * 800 + off, p.spectrum)
      p.analyse(1 / 60)
      punch.push([(f * 800 + off) / RATE, p.reach.F.punch])
    }
    return KICKS.map((a, j) => round(Math.max(...punch.filter(([t]) => t >= 0.15 + 0.5 * j && t < 0.65 + 0.5 * j).map(([, v]) => v))))
  })
  return { rate: RATE, kicks: KICKS, noise: NOISE, fps: 60, alignments: ALIGNMENTS, peaks }
})()

/* ===== the drawings (V3a): the Spectrum's levels, the cover's colours, the palettes ===== */

const DRAWN = [
  piece('the little maths', /^const clamp = .*\n^const lerp = .*\n^const frac = .*$/m),
  piece('barDecaySeconds', /^const barDecaySeconds = .*$/m),
  piece('the bar state', /^let barSpec = .*$/m),
  piece('buildBars', /^function buildBars\(\) \{\n[\s\S]*?\n\}$/m),
  piece('barWas', /^let barWas = 0;$/m),
  piece('feedBars', /^function feedBars\(dt\) \{\n[\s\S]*?\n\}$/m),
  piece('TAU and PALS', /^const TAU = .*\n^const PALS = \[\n[\s\S]*?\n\];$/m),
  piece('pal', /^function pal\(t, which, alpha\) \{\n[\s\S]*?\n\}$/m),
  piece('COVER', /^let COVER = .*$/m),
  piece('hslOf', /^function hslOf\(r, g, b\) \{.*\n.*$/m),
  piece('rgbOf', /^function rgbOf\(.*$/m),
  piece('readCover', /^function readCover\(\) \{\n[\s\S]*?\n\}$/m),
  piece('coverMix', /^function coverMix\(.*$/m),
  piece('DEMO_COVERS', /^const DEMO_COVERS = \[\n[\s\S]*?\n\];$/m),
].join('\n') + `
globalThis.reach = { buildBars, feedBars, pal, readCover, coverMix, DEMO_COVERS, get barNow() { return barNow },
  get barCap() { return barCap }, get barRef() { return barRef }, get COVER() { return COVER } }`

/** The drawings' pieces evaluated afresh: the analysers stubbed at `long` and `short`, a 64 x 64 cover's pixels. */
function drawings(rate, long, short, settings) {
  const pixels = new Uint8ClampedArray(64 * 64 * 4)
  const context = vm.createContext({
    Math, Float32Array, Uint8Array, Uint8ClampedArray, ctx: { sampleRate: rate },
    anSpec: { fftSize: long }, anFast: { fftSize: short },
    freqDb: new Float32Array(long / 2), fastDb: new Float32Array(short / 2),
    S: { specColour: 'magma', bars: 112, barDecay: 48, ...settings }, setRamp() {},
    $: () => ({}), coverC: { getContext: () => ({ getImageData: () => ({ data: pixels }) }) },
  })
  vm.runInContext(DRAWN, context)
  return { reach: context.reach, context, pixels }
}

/** Frame f's dB at each of n bins, the long analyser's (0) or the short's (1): noise rising, silence, a tone, a loud
 *  low end, silence - each at -140 dB at least, as the Swift's FFT floors it. */
function madeBarsDb(f, n, which, out) {
  let s = (f * 7919 + 1 + which * 31) >>> 0
  for (let i = 0; i < n; i++) {
    s = lcg(s)
    const jitter = (s % 1000) / 100
    if (f < 20) out[i] = -50 + jitter
    else if (f < 40) out[i] = -140
    else if (f < 60) out[i] = Math.abs(i - Math.round(n / 10)) <= 2 ? -10 - jitter : -120 + jitter
    else if (f < 75) out[i] = i < n / 16 ? -20 + jitter : -100 + jitter
    else out[i] = -140
  }
}
const BAR_FRAMES = 90, BAR_SNAPSHOTS = [0, 2, 10, 19, 25, 39, 45, 60, 89]
const BAR_RUNS = [8, 112, 256].flatMap((bars) => [0, 48, 100].map((barDecay) => ({ rate: 48000, long: 8192, short: 2048, bars, barDecay })))
  .concat([{ rate: 192000, long: 32768, short: 8192, bars: 112, barDecay: 48 }])
const bars = BAR_RUNS.map((run) => {
  const d = drawings(run.rate, run.long, run.short, { bars: run.bars, barDecay: run.barDecay }), c = d.context
  vm.runInContext('buildBars()', c)
  const refs = [], snapshots = []
  for (let f = 0; f < BAR_FRAMES; f++) {
    madeBarsDb(f, run.long / 2, 0, c.freqDb)
    madeBarsDb(f, run.short / 2, 1, c.fastDb)
    d.reach.feedBars(1 / 60)
    refs.push(round(d.reach.barRef))
    if (BAR_SNAPSHOTS.includes(f)) {
      const keep = (a) => [...a.slice(0, run.bars)].map((x) => Number(x.toPrecision(7)))
      snapshots.push({ frame: f, now: keep(d.reach.barNow), cap: keep(d.reach.barCap) })
    }
  }
  return { ...run, fall: round(0.03 * Math.pow(1 / 0.03, run.barDecay / 100)), dt: 1 / 60, refs, snapshots }
})

/** A 2D context to the canvas spec, as much of it as the sample covers draw with: solid fills, linear and (concentric)
 *  radial gradients sampled at each pixel's centre, rectangles on whole pixels, a filled arc covered 8 x 8. */
function standInCanvas(pixels) {
  const hex = (h) => { const x = h.length === 4 ? h.slice(1).split('').map((d) => d + d).join('') : h.slice(1); return [0, 2, 4].map((k) => parseInt(x.slice(k, k + 2), 16)) }
  const between = (stops, t) => {
    const sorted = stops.slice().sort((a, b) => a[0] - b[0]), u = Math.min(1, Math.max(0, t))
    let k = 0; while (k < sorted.length - 1 && sorted[k + 1][0] < u) k++
    if (k === sorted.length - 1 || u <= sorted[0][0]) return hex(sorted[u <= sorted[0][0] ? 0 : k][1])
    const [a, ca] = sorted[k], [b, cb] = sorted[k + 1], f = b > a ? (u - a) / (b - a) : 0
    return hex(ca).map((v, i) => v + (hex(cb)[i] - v) * f)
  }
  const gradient = (at) => { const stops = []; return { stops, at, addColorStop: (o, c) => stops.push([o, c]) } }
  let path = null
  const paint = (style, x, y) => typeof style === 'string' ? hex(style) : between(style.stops, style.at(x, y))
  const put = (x, y, rgb, a) => { const i = (y * 64 + x) * 4; for (let k = 0; k < 3; k++) pixels[i + k] = Math.round(rgb[k] * a + pixels[i + k] * (1 - a)); pixels[i + 3] = Math.round(255 * a + pixels[i + 3] * (1 - a)) }
  return {
    fillStyle: '#000',
    createLinearGradient: (x0, y0, x1, y1) => gradient((x, y) => ((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2)),
    createRadialGradient: (x0, y0, r0, x1, y1, r1) => gradient((x, y) => (Math.hypot(x - x0, y - y0) - r0) / (r1 - r0)),
    clearRect() { pixels.fill(0) },
    fillRect(x0, y0, w, h) { for (let y = y0; y < y0 + h; y++) for (let x = x0; x < x0 + w; x++) put(x, y, paint(this.fillStyle, x + 0.5, y + 0.5), 1) },
    beginPath() { path = null },
    arc(cx, cy, r) { path = { cx, cy, r } },
    fill() {
      for (let y = 0; y < 64; y++) for (let x = 0; x < 64; x++) {
        let n = 0
        for (let j = 0; j < 8; j++) for (let i = 0; i < 8; i++) if (Math.hypot(x + (i + 0.5) / 8 - path.cx, y + (j + 0.5) / 8 - path.cy) <= path.r) n++
        if (n) put(x, y, paint(this.fillStyle, x + 0.5, y + 0.5), n / 64)
      }
    },
  }
}
const covers = (() => {
  const d = drawings(48000, 8192, 2048, {})
  return d.reach.DEMO_COVERS.map((draw, i) => {
    const c = standInCanvas(d.pixels)
    c.clearRect()
    draw(c)
    d.reach.readCover()
    const COVER = d.reach.COVER
    return {
      cover: i, pixels: Buffer.from(d.pixels).toString('base64'), colours: COVER.map((q) => q.map(round)),
      mix: Array.from({ length: 64 }, (_, k) => d.reach.coverMix(k / 64).map(round)),
    }
  })
})()
const palettes = (() => {
  const d = drawings(48000, 8192, 2048, {})
  return [0, 1, 2].map((which) => ({ which, rgb: Array.from({ length: 64 }, (_, k) => /rgba\((\d+),(\d+),(\d+),1\)/.exec(d.reach.pal(k / 64, which)).slice(1).map(Number)) }))
})()

/* ===== the Spectrograph (V3b): its columns and ramps ===== */

const SPEC = [
  piece('the little maths', /^const clamp = .*\n^const lerp = .*\n^const frac = .*$/m),
  piece('COVER', /^let COVER = .*$/m),
  piece('SP_W', /^const SP_W = .*$/m),
  piece('RAMPS', /^const RAMPS = \{\n[\s\S]*?\n\};$/m),
  piece('the spectrograph state', /^let glS = null, .*$/m),
  piece('ramp', /^function ramp\(name\) \{\n[\s\S]*?\n\}$/m),
  piece('fTop, freqAt and placeOf', /^const fTop = .*\n^const freqAt = .*\n^const placeOf = .*$/m),
  piece('buildRows', /^function buildRows\(\) \{.*$/m),
  piece('feedSpec', /^function feedSpec\(dt\) \{\n[\s\S]*?\n\}$/m),
].join('\n') + `
globalThis.spec = { ramp, buildRows, feedSpec, get head() { return spHead }, set glS(v) { glS = v }, set COVER(v) { COVER = v } }`

/** The Spectrograph's pieces evaluated afresh at `rate`, the long analyser `long`, on `scale`; WebGL a stand-in. */
function spectrograph(rate, long, scale) {
  const written = [], freqDb = new Float32Array(long / 2)
  const context = vm.createContext({ Math, Float32Array, Uint8Array, ctx: { sampleRate: rate }, anSpec: { fftSize: long }, freqDb,
    S: { scale, speed: 90, specColour: 'magma' } })
  vm.runInContext(SPEC, context)
  context.spec.glS = { TEXTURE0: 0, TEXTURE_2D: 0, LUMINANCE: 0, UNSIGNED_BYTE: 0, activeTexture() {}, bindTexture() {},
    texSubImage2D: (t, l, x, y, w, h, f, ty, data) => written.push([x, Buffer.from(data).toString('base64')]) }
  return { spec: context.spec, freqDb, written }
}
const SPEC_FRAMES = 90, SPEC_SNAPSHOTS = [0, 1, 2, 10, 19, 25, 39, 45, 60, 89]
const SPEC_RUNS = [{ rate: 48000, long: 8192, scale: 'log', fps: 60 }, { rate: 48000, long: 8192, scale: 'linear', fps: 60 },
  { rate: 44100, long: 8192, scale: 'log', fps: 144 }, { rate: 192000, long: 32768, scale: 'log', fps: 60 },
  { rate: 192000, long: 32768, scale: 'linear', fps: 144 }]
const spectrographs = SPEC_RUNS.map((run) => {
  const d = spectrograph(run.rate, run.long, run.scale), frames = []
  d.spec.buildRows()
  for (let f = 0; f < SPEC_FRAMES; f++) {
    madeBarsDb(f, run.long / 2, 0, d.freqDb)
    const from = d.written.length
    d.spec.feedSpec(1 / run.fps)
    const now = d.written.slice(from)
    frames.push([now.length, d.spec.head, ...(SPEC_SNAPSHOTS.includes(f) && now.length ? [now[0][1]] : [])])
  }
  return { ...run, frames }
})
const ramps = (() => {
  const d = spectrograph(48000, 8192, 'log'), out = ['magma', 'purple', 'ice', 'grey'].map((name) => ({ name, rgba: Buffer.from(d.spec.ramp(name)).toString('base64') }))
  for (const colours of [null, ...covers.map((c) => c.colours)]) {
    if (colours) d.spec.COVER = colours
    out.push({ name: 'cover', ...(colours ? { colours } : {}), rgba: Buffer.from(d.spec.ramp('cover')).toString('base64') })
  }
  return out
})()

/* ===== the Mandala's motion (V3c) ===== */

const MAND = [
  piece('clamp, lerp, frac and smooth', /^const clamp = .*\n^const lerp = .*\n^const frac = .*\n^const smooth = .*$/m),
  piece('COVER', /^let COVER = .*$/m),
  piece('coverMix', /^function coverMix\(.*$/m),
  piece('FORMS', /^const FORMS = \[[\s\S]*?\];$/m),
  piece("the Mandala's state", /^const M_STEP = .*\n^let mHue = .*\n^const mWant = .*\n^const mNow = .*\n^let glM = .*\n^const mBytes = .*$/m),
  piece('palRGB', /^function palRGB\(t, which\) \{\n[\s\S]*?\n\}$/m),
  piece('mandBuffers', /^function mandBuffers\(w, h\) \{\n[\s\S]*?\n\}$/m),
  piece('mandAudio', /^function mandAudio\(\) \{\n[\s\S]*?\n\}$/m),
  piece('drawMand', /^function drawMand\(dt\) \{\n[\s\S]*?\n\}$/m),
].join('\n') + `
globalThis.mand = { drawMand, get COVER() { return COVER }, set gl(v) { glM = v; mFeed = 'feed'; mShow = 'show'; mAudio = {} },
  get formAt() { return mFormAt }, morph() { mMorph = 1 } }`

/** Frame f's input, a recipe MandalaTests makes too (each a Float32 as the reading's are): its dt - 1/60; 1/120 for a
 *  stretch; 0.1 s once and 0.25 s once (the cap of three remakes); 0 s for half a second (a pause) - its tempo, a jump of
 *  1.3 beats once (several quarter beats crossed in one frame) and F. */
function mandalaInput(f) {
  const dt = f >= 500 && f < 530 ? 0 : f === 450 ? 0.25 : f === 400 ? 0.1 : f >= 300 && f < 320 ? 1 / 120 : 1 / 60
  const fr = Math.fround, F = { level: fr(((f * 37) % 101) / 100), punch: fr(f % 23 === 0 ? 0.9 : f % 23 === 1 ? 0.4 : 0),
    noisy: fr(((f * 13) % 89) / 88), bright: fr(((f * 7) % 97) / 96), low: fr(((f * 11) % 83) / 82), high: fr(((f * 5) % 79) / 78) }
  return { dt, bpm: f < 1000 ? 150 : 96, jump: f === 600 ? 1.3 : 0, F }
}
/** Each draw's uniforms as the GPU is handed them (Float32), in these orders (uRes is the App's). */
const MAND_FEED = ['uZoom', 'uRot', 'uSwirl', 'uPetal', 'uRipple', 'uTime', 'uN', 'uDecay', 'uCut', 'uThin', 'uWaveR', 'uWaveAmp',
  'uWaveGain', 'uSpecAmp', 'uPolyR', 'uPolyA', 'uPolyGain', 'uDotR', 'uDotA', 'uDotGain', 'uC0', 'uC1', 'uC2']
const MAND_SHOW = ['uGain', 'uZoom', 'uRot', 'uSwirl', 'uPetal', 'uRipple', 'uTime', 'uN', 'uNA', 'uNB', 'uMix', 'uFade']
/** `drawMand` frame by frame until the beat passes `until` at 2,560 x 1,600, WebGL a stand-in that keeps each draw's
 *  uniforms: each frame's draws, a remake's (0) and the show's (1). (V4b) In Colour `which`, Morph Now pressed before
 *  each of the frames `morphs`, the form after each frame it changes. */
function mandalaRun(which = 3, until = 64, morphs = [], extra = '') {
  let program = null, set = {}, draws = []
  const keep = (at, ...v) => { set[at] = v.map((x) => Number(Math.fround(x).toPrecision(9))) }
  const gl = new Proxy({ getUniformLocation: (p, name) => name, useProgram: (p) => { program = p }, uniform1f: keep, uniform2f: keep,
    uniform3f: keep, drawArrays: () => { draws.push([program === 'feed' ? 0 : 1, set]); set = {} } },
  { get: (t, k) => (k in t ? t[k] : /^[A-Z0-9_]+$/.test(String(k)) ? 0 : () => ({})) })
  const T = { bpm: 150, beat: 0 }, F = {}
  const context = vm.createContext({ Math, Float32Array, Uint8Array, Map, T, F, S: { mandColour: which }, timeM: new Float32Array(8192),
    ring: new Float32Array(8), cMand: { width: 2560, height: 1600 }, fit() {} })
  vm.runInContext(extra + MAND, context)
  context.mand.gl = gl
  const frames = [], forms = []
  for (let f = 0; T.beat < until; f++) {
    const input = mandalaInput(f), was = context.mand.formAt
    if (morphs.includes(f)) context.mand.morph()
    Object.assign(F, input.F)
    T.bpm = input.bpm
    T.beat += input.dt * input.bpm / 60 + input.jump
    draws = []
    context.mand.drawMand(input.dt)
    frames.push(draws.map(([kind, u]) => [kind, ...(kind ? MAND_SHOW : MAND_FEED).flatMap((name) => u[name])]))
    if (context.mand.formAt !== was) forms.push([f, context.mand.formAt])
  }
  return { cover: context.mand.COVER, frames, forms }
}
const mandala = mandalaRun()

/* ===== the Burst's motion (V3d) ===== */

const BURST = [
  piece('clamp, lerp, frac and smooth', /^const clamp = .*\n^const lerp = .*\n^const frac = .*\n^const smooth = .*$/m),
  piece('COVER', /^let COVER = .*$/m),
  piece('coverMix', /^function coverMix\(.*$/m),
  piece('palRGB', /^function palRGB\(t, which\) \{\n[\s\S]*?\n\}$/m),
  piece("the Burst's state", /^const B_STEP = .*\n^let glB = .*\n^let bAcc = .*\n^const bBytes = .*$/m),
  piece('burstBuffers', /^function burstBuffers\(w, h\) \{\n[\s\S]*?\n\}$/m),
  piece('burstAudio', /^function burstAudio\(\) \{\n[\s\S]*?\n\}$/m),
  piece('drawBurst', /^function drawBurst\(dt\) \{\n[\s\S]*?\n\}$/m),
].join('\n') + `
globalThis.burst = { drawBurst, set gl(v) { glB = v; bFeed = 'feed'; bShow = 'show'; bAudio = {} } }`

/** Each draw's uniforms as the GPU is handed them (Float32), in these orders (uRes and uSpan are the App's). */
const BURST_FEED = ['uRate', 'uRot', 'uSwirl', 'uAmp', 'uTurn', 'uDecay', 'uBand']
const BURST_SHOW = ['uRate', 'uRot', 'uSwirl', 'uAmp', 'uTurn', 'uThin', 'uP0', 'uP1', 'uP2']
/** `drawBurst` frame by frame over `mandalaInput` until the beat passes `until` at 2,560 x 1,600, as the Mandala's -
 *  (V4b) in Colour `which`, changed to `then` before frame `at`. */
function burstRun(which = 3, until = 64, at = -1, then = which, extra = '') {
  let program = null, set = {}, draws = []
  const keep = (at, ...v) => { set[at] = v.map((x) => Number(Math.fround(x).toPrecision(9))) }
  const gl = new Proxy({ getUniformLocation: (p, name) => name, useProgram: (p) => { program = p }, uniform1f: keep, uniform2f: keep,
    uniform3f: keep, drawArrays: () => { draws.push([program === 'feed' ? 0 : 1, set]); set = {} } },
  { get: (t, k) => (k in t ? t[k] : /^[A-Z0-9_]+$/.test(String(k)) ? 0 : () => ({})) })
  const T = { bpm: 150, beat: 0 }, F = {}
  const context = vm.createContext({ Math, Float32Array, Uint8Array, Map, T, F, S: { burstColour: which }, timeM: new Float32Array(8192),
    cBurst: { width: 2560, height: 1600 }, fit() {} })
  vm.runInContext(extra + BURST, context)
  context.burst.gl = gl
  const frames = []
  for (let f = 0; T.beat < until; f++) {
    const input = mandalaInput(f)
    if (f === at) context.S.burstColour = then
    if (input.dt) Object.assign(F, input.F)
    T.bpm = input.bpm
    T.beat += input.dt * input.bpm / 60 + input.jump
    draws = []
    context.burst.drawBurst(input.dt)
    frames.push(draws.map(([kind, u]) => [kind, ...(kind ? BURST_SHOW : BURST_FEED).flatMap((name) => u[name])]))
  }
  return { frames }
}
const burst = burstRun()

/* ===== the options (V4b) ===== */

// Their pieces are recorded apart from `pieces` (made_from above), so every line of the vectors before this stays as it
// was; the Mandala's and the Burst's runs above, made functions, answer as before at their defaults.
const optionPieces = {}
const OPTS = [
  piece('the little maths', /^const clamp = .*\n^const lerp = .*\n^const frac = .*$/m, optionPieces),
  piece('barDecaySeconds', /^const barDecaySeconds = .*$/m, optionPieces),
  piece('waveDecaySeconds', /^const waveDecaySeconds = .*$/m, optionPieces),
  piece('secondsWords', /^const secondsWords = .*$/m, optionPieces),
  piece('TAU and PALS', /^const TAU = .*\n^const PALS = \[\n[\s\S]*?\n\];$/m, optionPieces),
  piece('pal', /^function pal\(t, which, alpha\) \{\n[\s\S]*?\n\}$/m, optionPieces),
  piece('COVER', /^let COVER = .*$/m, optionPieces),
  piece('coverMix', /^function coverMix\(.*$/m, optionPieces),
  piece('palRGB', /^function palRGB\(t, which\) \{\n[\s\S]*?\n\}$/m, optionPieces),
  piece('the bar state', /^let barSpec = .*$/m, optionPieces),
  piece('buildBars', /^function buildBars\(\) \{\n[\s\S]*?\n\}$/m, optionPieces),
  piece('barWas', /^let barWas = 0;$/m, optionPieces),
  piece('feedBars', /^function feedBars\(dt\) \{\n[\s\S]*?\n\}$/m, optionPieces),
  piece('TRIPLES', /^const TRIPLES = .*$/m, optionPieces),
  piece('acrossGradient', /^function acrossGradient\(c, x0, x1, which, alpha\) \{\n[\s\S]*?\n\}$/m, optionPieces),
  piece('drawBars', /^function drawBars\(\) \{\n[\s\S]*?\n\}$/m, optionPieces),
  piece('the wave state', /^let wSm = .*$/m, optionPieces),
  `function bySound(dt) {\n${piece("By Sound's ease", /^  if \(S\.waveColour === 'sound'\) \{\n[\s\S]*?\n  \} else wRgb = .*$/m, optionPieces)}\n}`,
].join('\n') + `
globalThis.opts = { barDecaySeconds, waveDecaySeconds, secondsWords, acrossGradient, palRGB, buildBars, feedBars, drawBars, bySound,
  get barNow() { return barNow }, get barCap() { return barCap }, get wRgb() { return wRgb }, set COVER(v) { COVER = v } }`

/** The options' pieces evaluated afresh at 48 kHz (the analysers 8,192 and 2,048), S at the prototype's defaults and
 *  `settings`; `canvas` drawBars' (its pixels a point, `d`, and its element). */
function options(settings, canvas = { d: 1, el: {} }) {
  const context = vm.createContext({
    Math, Float32Array, Float64Array, Uint8Array, ctx: { sampleRate: 48000 }, anSpec: { fftSize: 8192 }, anFast: { fftSize: 2048 },
    freqDb: new Float32Array(4096), fastDb: new Float32Array(1024), TN: 8192, ring: new Float32Array(8), MONO: 'mono',
    S: { barShape: 'smooth', bars: 112, barDecay: 48, barColour: 3, peaks: 1, waveDecay: 42, waveColour: 'cover', ...settings },
    fit() {}, DPR: () => canvas.d, cBars: canvas.el,
  })
  vm.runInContext(OPTS, context)
  return context
}

// Decay at each whole step: the Spectrum's fall and the Wave's trail, each in seconds and in words.
const decay = (() => {
  const c = options({})
  return Array.from({ length: 101 }, (_, v) => {
    c.S.barDecay = c.S.waveDecay = v
    const bar = c.opts.barDecaySeconds(), wave = c.opts.waveDecaySeconds()
    return [v, round(bar), c.opts.secondsWords(bar), round(wave), c.opts.secondsWords(wave)]
  })
})()

// Bars at Detail 8 and 256, drawn by drawBars at 1,280 x 700 points, 1 and 2 pixels a point, on a stand-in 2D context
// that keeps each fillRect: each bar's (x, y, width, height and alpha) and each cap's, in pixels.
const barShapes = [8, 256].flatMap((n) => [1, 2].map((d) => {
  const drawn = [], g = { globalAlpha: 1, fillStyle: '', createLinearGradient: () => ({ addColorStop() {} }),
    fillRect: (x, y, w, h) => drawn.push([x, y, w, h, g.globalAlpha, typeof g.fillStyle === 'string' ? g.fillStyle : 'gradient']) }
  const c = options({ barShape: 'bars', bars: n }, { d, el: { width: 1280 * d, height: 700 * d, getContext: () => new Proxy(g, { get: (t, k) => (k in t ? t[k] : () => {}) }) } })
  c.opts.buildBars()
  for (let b = 0; b < n; b++) {
    c.opts.barNow[b] = ((b * 37) % 101) / 100
    c.opts.barCap[b] = b % 5 === 0 ? 0.01 : Math.min(1, c.opts.barNow[b] + 0.05)
  }
  c.opts.drawBars()
  return { bars: n, scale: d, width: 1280, height: 700, now: [...c.opts.barNow.slice(0, n)], cap: [...c.opts.barCap.slice(0, n)],
    rects: drawn.filter((r) => r[5] === 'gradient').map((r) => [...r.slice(0, 4).map(round), round(r[4])]),
    caps: drawn.filter((r) => r[5] === 'rgba(255,255,255,0.85)').map((r) => r.slice(0, 4).map(round)) }
}))

// The levels carried over a Detail change: fed `madeBarsDb` at 60 fps, Detail moved after the frames given, each
// move's levels and caps as they are carried, and the last's after ten frames more.
const carried = (() => {
  const c = options({ bars: 112 }), out = [], keep = (n) => (a) => [...a.slice(0, n)].map((x) => Number(x.toPrecision(7)))
  c.opts.buildBars()
  let f = 0
  const feed = (frames) => { for (let k = 0; k < frames; k++, f++) { madeBarsDb(f, 4096, 0, c.freqDb); madeBarsDb(f, 1024, 1, c.fastDb); c.opts.feedBars(1 / 60) } }
  for (const [frames, to] of [[30, 8], [10, 256], [10, 112], [5, 37]]) {
    feed(frames)
    c.S.bars = to
    c.opts.buildBars()
    out.push({ frame: f, to, now: keep(to)(c.opts.barNow), cap: keep(to)(c.opts.barCap) })
  }
  feed(10)
  out.push({ frame: f, to: 37, now: keep(37)(c.opts.barNow), cap: keep(37)(c.opts.barCap) })
  return out
})()

// Colour across the Spectrum: acrossGradient's stops, Cover (the page's own three), Purple, Rainbow and Ember.
const across = (() => {
  const c = options({})
  return [3, 0, 1, 2].map((which) => {
    const stops = []
    c.opts.acrossGradient({ createLinearGradient: () => ({ addColorStop: (k, colour) => stops.push([round(k), colour]) }) }, 0, 100, which, 1)
    return { which, stops }
  })
})()

// palRGB, the Mandala's and the Burst's, at t = k/8 to 10: Purple, Rainbow and Ember unrounded, and Cover's.
const palRGBs = (() => {
  const c = options({})
  return [0, 1, 2, 3].map((which) => ({ which, rgb: Array.from({ length: 81 }, (_, k) => c.opts.palRGB(k / 8, which).map((x) => Number(x.toPrecision(12)))) }))
})()

// By Sound's ease, frame by frame over made rings (Float32s) and frames of 1/60, 1/120 and 0.1 s - Cover at frame 30
// (the first sample cover's first colour) and Purple at 45, where it eases on from.
const bySound = (() => {
  const c = options({ waveColour: 'sound' }), out = []
  c.opts.COVER = covers[0].colours
  for (let f = 0; f < 60; f++) {
    for (let i = 0; i < 8; i++) c.ring[i] = Math.fround(((f * (i + 3) * 7) % 101) / 100)
    const dt = f % 7 === 3 ? 0.1 : f % 2 ? 1 / 120 : 1 / 60
    c.S.waveColour = f === 30 ? 'cover' : f === 45 ? 'plain' : 'sound'
    c.opts.bySound(dt)
    out.push([dt, c.S.waveColour, [...c.ring], c.opts.wRgb.map(round)])
  }
  return { cover: covers[0].colours, frames: out }
})()

// Morph Now (index.html:888, :716) in Rainbow: pressed before frame 100 (playing) and 505 (paused: it waits for the
// frames that move, from 530), until the beat passes 24 - each frame's draws and the forms as they change.
const PALETTES = piece('TAU and PALS', /^const TAU = .*\n^const PALS = \[\n[\s\S]*?\n\];$/m, optionPieces) + '\n'
const mandalaNow = mandalaRun(1, 24, [100, 505], PALETTES)
// The Burst in Ember until the beat passes 24, Rainbow from frame 510 (in the pause): the whole picture's colour at once.
const burstColours = burstRun(2, 24, 510, 1, PALETTES)

/* ===== the file ===== */

const flat = (value) => JSON.stringify(value)
const body = [
  '{',
  `  "made_by": ${flat(MADE_BY)},`,
  `  "made_from": ${flat({ 'deadwax-plans/visualizers/index.html': APPROVED, pieces })},`,
  `  "bands": [\n${bands.map((row) => `    ${flat(row)}`).join(',\n')}\n  ],`,
  `  "features": [\n${features.map(({ frames, ...run }) => `    ${flat(run).slice(0, -1)}, "frames": [\n${frames.map((row) => `      ${flat(row)}`).join(',\n')}\n    ]}`).join(',\n')}\n  ],`,
  `  "tempo": [\n${tempo.map((row) => `    ${flat(row)}`).join(',\n')}\n  ],`,
  `  "kicks": ${flat(kicks)},`,
  `  "bars": [\n${bars.map((row) => `    ${flat(row)}`).join(',\n')}\n  ],`,
  `  "covers": [\n${covers.map((row) => `    ${flat(row)}`).join(',\n')}\n  ],`,
  `  "palettes": [\n${palettes.map((row) => `    ${flat(row)}`).join(',\n')}\n  ],`,
  `  "spectrograph": [\n${spectrographs.map(({ frames, ...run }) => `    ${flat(run).slice(0, -1)}, "frames": [\n${frames.map((row) => `      ${flat(row)}`).join(',\n')}\n    ]}`).join(',\n')}\n  ],`,
  `  "ramps": [\n${ramps.map((row) => `    ${flat(row)}`).join(',\n')}\n  ],`,
  `  "options": {"made_from": ${flat(optionPieces)},`,
  `    "decay": [\n${decay.map((row) => `      ${flat(row)}`).join(',\n')}\n    ],`,
  `    "bars": [\n${barShapes.map((row) => `      ${flat(row)}`).join(',\n')}\n    ],`,
  `    "carried": [\n${carried.map((row) => `      ${flat(row)}`).join(',\n')}\n    ],`,
  `    "across": ${flat(across)},`,
  `    "palRGB": [\n${palRGBs.map((row) => `      ${flat(row)}`).join(',\n')}\n    ],`,
  `    "bySound": {"cover": ${flat(bySound.cover)}, "frames": [\n${bySound.frames.map((row) => `      ${flat(row)}`).join(',\n')}\n    ]},`,
  `    "mandala": {"forms": ${flat(mandalaNow.forms)}, "frames": [\n${mandalaNow.frames.map((row) => `      ${flat(row)}`).join(',\n')}\n    ]},`,
  `    "burst": {"frames": [\n${burstColours.frames.map((row) => `      ${flat(row)}`).join(',\n')}\n    ]}`,
  '  },',
  `  "mandala": {"cover": ${flat(mandala.cover)}, "frames": [\n${mandala.frames.map((row) => `    ${flat(row)}`).join(',\n')}\n  ]},`,
  `  "burst": {"frames": [\n${burst.frames.map((row) => `    ${flat(row)}`).join(',\n')}\n  ]}`,
  '}',
  '',
].join('\n')

if (CHECK) {
  if (!fs.existsSync(FIXTURE) || fs.readFileSync(FIXTURE, 'utf8') !== body) {
    console.log("The visualizer's vectors differ from what the approved prototype answers: visualizer/visualizer-vectors.json.")
    process.exit(1)
  }
  console.log("The visualizer's vectors match the approved prototype.")
} else {
  fs.mkdirSync(path.dirname(FIXTURE), { recursive: true })
  fs.writeFileSync(FIXTURE, body)
  console.log(`Wrote ${path.relative(REPO, FIXTURE)}: ${Math.round(body.length / 1024)} KB`)
}

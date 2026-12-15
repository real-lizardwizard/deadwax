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
 * The page's other pieces (the drawings' feeds, V3's) aren't read. Never edit the fixture by hand.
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
function piece(what, pattern) {
  const found = pattern.exec(page)
  if (!found) throw new Error(`couldn't read ${what} out of the prototype - change this script with it`)
  pieces[what] = sha256(found[0])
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

/* ===== the file ===== */

const flat = (value) => JSON.stringify(value)
const body = [
  '{',
  `  "made_by": ${flat(MADE_BY)},`,
  `  "made_from": ${flat({ 'deadwax-plans/visualizers/index.html': APPROVED, pieces })},`,
  `  "bands": [\n${bands.map((row) => `    ${flat(row)}`).join(',\n')}\n  ],`,
  `  "features": [\n${features.map(({ frames, ...run }) => `    ${flat(run).slice(0, -1)}, "frames": [\n${frames.map((row) => `      ${flat(row)}`).join(',\n')}\n    ]}`).join(',\n')}\n  ],`,
  `  "tempo": [\n${tempo.map((row) => `    ${flat(row)}`).join(',\n')}\n  ],`,
  `  "kicks": ${flat(kicks)}`,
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

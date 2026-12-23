/**
 * The apps' Requests draws a download that replaces a copy as the web does (F4c, notes/ios.md "Find Another Copy in the
 * apps' Requests (F4c, 23 Dec)").
 *
 * The Swift port (ios/DeadwaxKit/Sources/DeadwaxCore/ReplaceCopy.swift, with Requests.swift, RequestOverlays.swift and
 * RequestsWatch.swift) is held by ReplaceVectorTests to
 * ios/DeadwaxKit/Tests/DeadwaxCoreTests/Fixtures/requests/replace-vectors.json, which
 * ios/scripts/export-replace-vectors.cjs writes from what this app's own TypeScript answers - lib/replaceCopy.ts whole
 * (the ask's words and rules too, which the apps' next slice draws), and lib/requestsView.ts and lib/downloadOverlay.ts
 * over downloads that replace a copy. This runs that script with --check: every vector made again from the TypeScript as
 * it is today and compared byte for byte with the committed file. So a web rule changed here fails here until the vectors
 * are written again - and then the apps' Swift tests fail until the change is ported.
 *
 * Run it with:  TMPDIR=<writable> node ui/test/iosreplace.sim.cjs
 */

const { execFileSync } = require('child_process')
const path = require('path')

const REPO = path.resolve(__dirname, '..', '..')
const SCRIPT = path.join(REPO, 'ios', 'scripts', 'export-replace-vectors.cjs')

let failures = 0
try {
  const said = execFileSync(process.execPath, [SCRIPT, '--check'], { cwd: REPO, encoding: 'utf8' })
  console.log(`  PASS  ${said.trim()}`)
} catch (error) {
  failures++
  process.stdout.write(error.stdout || '')
  process.stderr.write(error.stderr || '')
  console.log(`  FAIL  Find another copy's vectors are not what the web's TypeScript answers today (exit ${error.status})`)
}

console.log(failures ? `\n${failures} FAILED` : '\nall passed')
process.exit(failures ? 1 : 0)

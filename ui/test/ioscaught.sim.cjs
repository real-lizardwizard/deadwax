/**
 * An exporter for the apps never takes a component's expression for its words (F4c - notes/ios.md "Find Another Copy in the
 * apps' Requests (F4c, 23 Dec)").
 *
 * The scripts under ios/scripts read some labels out of components by pattern, which the exporter can't compile without
 * Preact. A label that moves into a constant leaves `{LABEL}` where the text was, and `>([^<]+)<` is as happy with that -
 * so ios/scripts/caught-words.cjs stops the script instead. This holds the rule over its cases, and that every export
 * script either hands what it reads through it or is named here with why it needn't - a new one is red until it is one or
 * the other - and the four labels of the one script that can't, from its fixture.
 *
 * Run it with:  node ui/test/ioscaught.sim.cjs
 */

const fs = require('fs'), path = require('path')

const SCRIPTS = path.resolve(__dirname, '..', '..', 'ios', 'scripts')
const { caughtWords, groupSources } = require(path.join(SCRIPTS, 'caught-words.cjs'))

let failures = 0
function check(name, ok, why = '') {
  console.log(`  ${ok ? 'PASS' : 'FAIL'}  ${name}${ok || !why ? '' : ` - ${why}`}`)
  if (!ok) failures++
}
/** What the rule makes of `text` read by `pattern`: the groups caught, or the refusal. */
function read(pattern, text) {
  try {
    return caughtWords(pattern.exec(text), 'Page.tsx', pattern).slice(1)
  } catch (error) {
    return error.message
  }
}

const BUTTON = /<button>\s*([^<]+?)\s*<\/button>/
check('a label that is text is read', read(BUTTON, '<button>\n  Get\n</button>')[0] === 'Get')
const refused = read(BUTTON, '<button>\n  {GET}\n</button>')
check('a label that is a constant stops the script, naming the file, the pattern and what it caught',
  typeof refused === 'string' && refused.includes('Page.tsx') && refused.includes(String(BUTTON)) && refused.includes('{GET}'), refused)
check('an expression over several lines too', typeof read(BUTTON, "<button>{busy\n  ? 'Going'\n  : 'Go'}</button>") === 'string')
check('any group, not only the first', typeof read(/<b>([^<]+)<\/b><i>([^<]+)<\/i>/, '<b>One</b><i>{TWO}</i>') === 'string')
check('words with an expression among them are the words the pattern was written over', read(BUTTON, '<button>Get {name}</button>')[0] === 'Get {name}')
check('a group that asked for a brace has one', read(/send\((\{ user: [^}]*\})\)/, 'send({ user: person.user })')[0] === '{ user: person.user }')
check('and only that group', typeof read(/send\((\{[^}]*\})\)<b>([^<]+)<\/b>/, 'send({ a })<b>{TWO}</b>') === 'string')
check('a block of the page read as code is asked for the same way', read(/<p>(\{[\s\S]*?)<\/p>/, '<p>{mark ? <b>{mark}</b> : null}</p>')[0].startsWith('{mark'))
check('an expression with tags of its own is no label either', typeof read(/<p>([\s\S]*?)<\/p>/, '<p>{busy ? <i>Going</i> : <b>Go</b>}</p>') === 'string')
check('a group that caught nothing is nothing', read(/<b>([^<]+)<\/b>(x)?/, '<b>One</b>')[1] === undefined)
check('a group is told from a class, an escape and a group that keeps nothing',
  JSON.stringify(groupSources(/[(](?:a)\((b)(?=c)(?<d>e)/).map((from) => from[0])) === JSON.stringify(['b', 'e']))

//? every exporter with a reader of its own - a function that takes a pattern and hands back what it caught
const readers = /\n(?:function|const) (?:piece|lines|read|sourceMatch|sourceMatches)\b[^\n]*pattern[\s\S]*?\n}/g
//? the scripts that needn't, a closed list. NO_PATTERN's are held to it: one that begins to read by pattern is red
const NO_PATTERN = 'reads nothing by pattern'
const exempt = {
  'export-artist-vectors.cjs': 'one group sits in quotes, and the other must be a plain quoted string or JSON.parse stops it',
  'export-deck-recording.cjs': NO_PATTERN,
  //? its fixtures name the script's own sha256 (made.json), so only a change of theirs may touch it. It reads four labels
  //? an expression could stand for; those are held below, in what it wrote. Its others sit in quotes, or are code
  'export-deck-vectors.cjs': 'held by its fixture',
  'export-error-words.cjs': 'every group sits in quotes, or is a number',
  'export-gate-vectors.cjs': NO_PATTERN,
  'export-level-vectors.cjs': NO_PATTERN,
  'export-lyrics-vectors.cjs': NO_PATTERN,
  'export-playlist-vectors.cjs': NO_PATTERN,
  'export-replace-vectors.cjs': NO_PATTERN,
  'export-scrub-window.py': NO_PATTERN,
  'export-visualizer-vectors.cjs': 'the prototype\'s own code, whole - no words, no group',
}
const scripts = fs.readdirSync(SCRIPTS).filter((file) => /^export-/.test(file)).sort()
for (const name of scripts) {
  const text = fs.readFileSync(path.join(SCRIPTS, name), 'utf8')
  const guarded = text.includes("require('./caught-words.cjs')")
  check(`${name} goes through it or is named here with why not, one of the two`, guarded !== Boolean(exempt[name]),
    guarded ? 'it does both' : 'it does neither')
  if (guarded) {
    const found = text.match(readers) ?? []
    check(`${name} hands what it reads through it`, found.length > 0 && found.every((one) => /caughtWords\(|=> sourceMatches\(/.test(one)), `${found.length} reader(s)`)
  } else if (exempt[name] === NO_PATTERN) {
    const by = text.match(/\.(?:match|matchAll|exec)\(|\bre\.(?:search|match|fullmatch|findall|finditer|compile)\(/g) ?? []
    check(`${name} ${NO_PATTERN}`, !by.length, by.join(' '))
  }
}
const gone = Object.keys(exempt).filter((name) => !scripts.includes(name))
check('no script is named here that has gone', !gone.length, gone.join(', '))

//? the deck's four, by the same rule: one moved into a constant turns iosdeck.sim.cjs red, the script is run again as it
//? asks, and the braces are then in words.json
const deck = JSON.parse(fs.readFileSync(path.resolve(SCRIPTS, '..', 'DeadwaxKit/Tests/DeadwaxCoreTests/Fixtures/deck/words.json'), 'utf8'))
for (const [name, words] of [['looks.title', deck.looks?.title], ['windDown', deck.windDown], ['notes.look', deck.notes?.look], ['notes.windDown', deck.notes?.windDown]]) {
  const held = typeof words === 'string' && words.trim() ? read(/^([\s\S]+)$/, words) : 'there is nothing there'
  check(`the deck's ${name} is words`, Array.isArray(held), held)
}

console.log(failures ? `\n${failures} FAILED` : '\nall passed')
process.exit(failures ? 1 : 0)

/**
 * What an exporter's pattern caught in a component's source, held to be words (F4c - notes/ios.md "Find Another Copy in
 * the apps' Requests (F4c, 23 Dec)").
 *
 * An exporter that reads a label out of a component - `<button ...>([^<]+)</button>` - was written when the label stood
 * there as text. A component that comes to say it from a constant leaves `{GET}` in the same place, and the pattern is as
 * happy with that: the fixture would then hold the braces and the constant's name where the apps want the word. So a group
 * that caught a whole `{...}` stops the script, naming the file, the pattern and what it caught - read the word where the
 * web keeps it now. A group whose own source begins with a brace asked for one - an object literal compiled as written, a
 * block of the page read as code - and is left alone: a pattern that wants code says so.
 */

/** Each capture group's source from its first character on, in the order they are numbered. */
function groupSources(pattern) {
  const text = pattern.source, found = []
  let inClass = false
  for (let i = 0; i < text.length; i++) {
    if (text[i] === '\\') i++
    else if (inClass) inClass = text[i] !== ']'
    else if (text[i] === '[') inClass = true
    else if (text[i] === '(') {
      const named = /^\?<[^=!][^>]*>/.exec(text.slice(i + 1))
      if (named || text[i + 1] !== '?') found.push(text.slice(i + 1 + (named ? named[0].length : 0)))
    }
  }
  return found
}

const EXPRESSION = /^\s*\{[\s\S]*\}\s*$/

/** `found`, a match of `pattern` in `file` - unless one of its groups is an expression where words were wanted. */
function caughtWords(found, file, pattern) {
  const asked = groupSources(pattern)
  found.slice(1).forEach((caught, at) => {
    if (caught === undefined || !EXPRESSION.test(caught) || /^(\\s\*)?\\\{/.test(asked[at])) return
    throw new Error(`${file}: ${pattern} caught an expression, not words: ${caught.trim()} - read them where the web app says them now`)
  })
  return found
}

module.exports = { caughtWords, groupSources }

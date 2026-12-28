import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

const SLASH = /\.(blood|c|go|js|mjs)$/
const HASH = /\.(ps1|sh|ya?ml|blood)$/
const URL = /https?:\/\/\S/
const DIRECTIVE = /^\s*(#!|#Requires\b|\/\/go:)/
const QUOTED = /"(?:\\.|[^"\\])*"|'[^']*'|`[^`]*`/g

export function problems(path, text) {
  const slash = SLASH.test(path)
  const hash = HASH.test(path)
  const isComment = (line) => {
    const code = line.replace(QUOTED, '""')
    if (slash && (/^\s*\/\//.test(line) || /(^|\s)(\/\/|\/\*)/.test(code))) return true
    return hash && (/^\s*(#|<#)/.test(line) || (!slash && /\s<?#(\s|$)/.test(code)))
  }
  return text.split('\n').flatMap((line, i) =>
    isComment(line) && !URL.test(line) && !DIRECTIVE.test(line) ? [`${path}:${i + 1}: comment without a URL: ${line.trim()}`] : [])
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const files = execFileSync('git', ['ls-files'], { encoding: 'utf8' }).split('\n').filter((path) => SLASH.test(path) || HASH.test(path))
  const found = files.flatMap((path) => problems(path, readFileSync(path, 'utf8')))
  for (const problem of found) console.error(problem)
  console.log(`${files.length} files checked, ${found.length} comments without a URL`)
  process.exitCode = found.length ? 1 : 0
}

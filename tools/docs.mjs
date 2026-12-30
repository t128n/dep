import { readFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

const REFERENCE = 'website/src/content/docs/docs/reference'
const HIDDEN = ['run', 'host']
const LITERAL = /^("[^"]*"|\d[\d_]*|true|false)$/

function block(source, kind, name) {
  return new RegExp(`${kind} ${name.replace('.', '\\.')} \\{\\n([\\s\\S]*?)\\n\\}`).exec(source)?.[1] ?? ''
}

export function commands(source, name = 'Command', prefix = 'dep') {
  return [...block(source, 'enum', name).matchAll(/^ {4}([A-Z]\w*)(?: \{ action: (\w+) \})?/gm)].flatMap(([, variant, group]) => {
    const command = `${prefix} ${variant.toLowerCase()}`
    return group ? commands(source, group, command) : prefix === 'dep' && HIDDEN.includes(variant.toLowerCase()) ? [] : [command]
  })
}

export function documentedCommands(page) {
  return [...page.matchAll(/^\| `(dep(?: [a-z]+)+)/gm)].map(([, command]) => command)
}

export function defaults(source, name) {
  return [...block(source, 'struct', name).matchAll(/^ {4}pub (\w+): [^=\n]+ = (.+)$/gm)].filter(([, , value]) => LITERAL.test(value)).map(([, field, value]) => [field, value])
}

export function problems(read) {
  const found = []
  const inCode = commands(read('src/main.blood'))
  const inDocs = documentedCommands(read(`${REFERENCE}/commands.md`))
  for (const command of inCode) if (!inDocs.includes(command)) found.push(`commands.md lacks \`${command}\``)
  for (const command of inDocs) if (!inCode.includes(command)) found.push(`commands.md lists \`${command}\`, which dep doesn't have`)
  for (const [file, name, page] of [['src/config.blood', 'Config', 'app-settings.md'], ['src/settings.blood', 'Settings', 'server-settings.md']]) {
    const text = read(`${REFERENCE}/${page}`)
    for (const [field, value] of defaults(read(file), name)) {
      if (!text.includes(`| \`${field}\` | \`${value}\` |`)) found.push(`${page} doesn't say that \`${field}\` defaults to ${value}`)
    }
  }
  return found
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const found = problems((path) => readFileSync(path, 'utf8'))
  for (const problem of found) console.error(problem)
  console.log(`${found.length} differences between the docs and the code`)
  process.exitCode = found.length ? 1 : 0
}

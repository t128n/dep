import test from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync, spawnSync } from 'node:child_process'
import { mkdtempSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const script = join(import.meta.dirname, 'pack.mjs')

function repo(files) {
  const dir = mkdtempSync(join(tmpdir(), 'pack-'))
  for (const [name, text] of Object.entries(files)) writeFileSync(join(dir, name), text)
  return dir
}
const pack = (cwd, ...args) => spawnSync('node', [script, ...args], { cwd, encoding: 'utf8', env: { ...process.env, GITHUB_OUTPUT: '' } })
const read = (dir, zip, name) => execFileSync('unzip', ['-p', join(dir, 'out', zip), name], { encoding: 'utf8', maxBuffer: 1 << 28 })
const lock = JSON.stringify({ name: 'web', version: '1.0.0', lockfileVersion: 3, packages: { '': { name: 'web', version: '1.0.0' } } })

test('a Go repository becomes a Windows program with a default recipe', () => {
  const dir = repo({ 'go.mod': 'module x\ngo 1.21\n', 'main.go': 'package main\nfunc main() {}\n' })
  const r = pack(dir, 'billing', '0.1.0', 'out')
  assert.equal(r.status, 0, r.stderr)
  assert.match(read(dir, 'billing-0.1.0-windows-x64.zip', 'score.yaml'), /command: \["\.\/billing\.exe"\]/)
  assert.equal(read(dir, 'billing-0.1.0-windows-x64.zip', 'billing.exe').slice(0, 2), 'MZ')
})

test('an npm repository keeps its files and start command', () => {
  const dir = repo({ 'package.json': JSON.stringify({ name: 'web', version: '1.0.0', scripts: { start: 'node server.js' } }), 'package-lock.json': lock, 'server.js': 'ok' })
  const r = pack(dir, 'web', '1.0.0', 'out')
  assert.equal(r.status, 0, r.stderr)
  assert.match(read(dir, 'web-1.0.0-windows-x64.zip', 'score.yaml'), /command: \["node","server\.js"\]/)
  assert.equal(read(dir, 'web-1.0.0-windows-x64.zip', 'server.js'), 'ok')
})

test("the repository's own recipe wins", () => {
  const dir = repo({ 'go.mod': 'module x\ngo 1.21\n', 'main.go': 'package main\nfunc main() {}\n', 'score.yaml': 'mine' })
  assert.equal(pack(dir, 'billing', '0.1.0', 'out').status, 0)
  assert.equal(read(dir, 'billing-0.1.0-windows-x64.zip', 'score.yaml'), 'mine')
})

test('unclear repositories are refused with a reason', () => {
  assert.match(pack(repo({ 'a.txt': '' }), 'x', '0.1.0', 'out').stderr, /found no mise\.toml/)
  const odd = repo({ 'package.json': JSON.stringify({ name: 'web', version: '1.0.0', scripts: { start: 'next start' } }), 'package-lock.json': lock })
  assert.match(pack(odd, 'web', '0.1.0', 'out').stderr, /add a score\.yaml/)
  assert.match(pack(odd, '../x', '0.1.0', 'out').stderr, /app must use/)
})

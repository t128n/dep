import assert from 'node:assert/strict'
import { test } from 'node:test'
import { problems } from './comments.mjs'

const refused = [
  ['a.blood', '/// Adds one.'],
  ['a.blood', '    let x = 1 // one'],
  ['a.blood', '  # PowerShell inside a string'],
  ['a.go', 'x := 1 /* one */'],
  ['a.js', '// const old = 1'],
  ['a.ps1', '# Installs it'],
  ['a.ps1', '<# block'],
  ['a.yml', 'runs-on: x # why'],
]
const allowed = [
  ['a.blood', '// https://example.com/why'],
  ['a.blood', 'let url = "https://example.com"'],
  ['a.blood', 'let x = split(line, " // ")'],
  ['a.blood', 'const S: str = r##"'],
  ['a.go', '//go:build windows'],
  ['a.ps1', '#Requires -RunAsAdministrator'],
  ['a.ps1', "Write-Host 'a # b'"],
  ['a.yml', 'run: ls ./*.zip'],
]

test('refuses comments without a URL', () => {
  for (const [path, line] of refused) assert.equal(problems(path, line).length, 1, line)
})

test('leaves links, directives and strings alone', () => {
  for (const [path, line] of allowed) assert.deepEqual(problems(path, line), [], line)
})

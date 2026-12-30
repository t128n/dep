import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { commands, defaults, documentedCommands, problems } from './docs.mjs'

const read = (path) => readFileSync(path, 'utf8')
const changed = (path, from, to) => (file) => (file.endsWith(path) ? read(file).replace(from, to) : read(file))

test('reads commands, groups and defaults from the code', () => {
  const source = 'pub enum Command {\n    @cli.Command(help: "x")\n    Status {\n        app: Option<str>\n    }\n    Tool { action: ToolCommand }\n    Run\n}\n\npub enum ToolCommand {\n    List\n}\n'
  assert.deepEqual(commands(source), ['dep status', 'dep tool list'])
  assert.deepEqual(documentedCommands('| `dep status [app]` | x |\n| `dep tool list` | y |\n'), ['dep status', 'dep tool list'])
  assert.deepEqual(defaults('pub struct Config {\n    pub repo: str\n    pub keep: u64 = 3\n    pub host: str = "github.com"\n    pub token: Option<str> = .None\n}\n', 'Config'), [['keep', '3'], ['host', '"github.com"']])
})

test('the docs match the code', () => {
  assert.deepEqual(problems(read), [])
})

test('a difference in either direction is found', () => {
  assert.deepEqual(problems(changed('config.blood', 'keep: u64 = 3', 'keep: u64 = 4')), ["app-settings.md doesn't say that `keep` defaults to 4"])
  assert.deepEqual(problems(changed('main.blood', '    Unpin {', '    Follow {')), ['commands.md lacks `dep follow`', "commands.md lists `dep unpin`, which dep doesn't have"])
  assert.deepEqual(problems(changed('server-settings.md', '`60`', '`30`')), ["server-settings.md doesn't say that `poll_seconds` defaults to 60"])
})

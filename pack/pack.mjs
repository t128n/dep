// Builds the repository in the current folder and zips it for Tagalong.
// usage: node pack.mjs <app> <version> <out-dir>
import { execFileSync } from 'node:child_process'
import { cpSync, copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'

const windows = process.platform === 'win32'

function run(program, args, env = {}) {
  console.log(`> ${program} ${args.join(' ')}`)
  // npm is a .cmd file on Windows, which only a shell can start. Every argument here is fixed.
  execFileSync(program, args, { stdio: 'inherit', env: { ...process.env, ...env }, shell: windows && program === 'npm' })
}

function recipe(app, command) {
  return `apiVersion: score.dev/v1b1
metadata:
  name: ${app}
containers:
  app:
    image: "."
    command: ${JSON.stringify(command)}
`
}

function buildGo(app, stage) {
  run('go', ['build', '-trimpath', '-o', join(stage, `${app}.exe`), process.env.PACK_MAIN || '.'], { GOOS: 'windows', GOARCH: 'amd64', CGO_ENABLED: '0' })
  return [`./${app}.exe`]
}

function buildNode(_app, stage) {
  const { scripts = {} } = JSON.parse(readFileSync('package.json', 'utf8'))
  run('npm', ['ci'])
  if (scripts.build) run('npm', ['run', 'build'])
  run('npm', ['prune', '--omit=dev'])
  const skip = new Set(['.git', '.github', 'out'])
  for (const name of readdirSync('.')) {
    if (!skip.has(name)) cpSync(name, join(stage, name), { recursive: true, dereference: true })
  }
  // The app carries its own Node, so a rollback restores the runtime too.
  if (windows) copyFileSync(process.execPath, join(stage, 'node.exe'))
  const start = /^node\s+([\w./-]+)$/.exec(scripts.start ?? '')
  return start && ['node', start[1]]
}

function buildMise(_app, stage) {
  run('mise', ['run', 'build'])
  if (!existsSync('dist')) throw new Error('the mise `build` task must write its files to dist/')
  cpSync('dist', stage, { recursive: true, dereference: true })
  return null
}

const builders = [
  { file: 'mise.toml', when: (text) => /^\s*\[tasks\.build\]/m.test(text), build: buildMise },
  { file: 'go.mod', when: () => true, build: buildGo },
  { file: 'package-lock.json', when: () => true, build: buildNode },
]

const [app, version, outDir] = process.argv.slice(2)
if (!/^[a-z0-9]([a-z0-9-]{0,38}[a-z0-9])?$/.test(app ?? '')) throw new Error('app must use a-z, 0-9 and -')
if (!/^[0-9A-Za-z.+-]+$/.test(version ?? '')) throw new Error('version must be semver')

const found = builders.find((b) => existsSync(b.file) && b.when(readFileSync(b.file, 'utf8')))
if (!found) throw new Error('found no mise.toml with a build task, go.mod or package-lock.json')

const out = resolve(outDir ?? 'out')
const stage = join(out, 'stage')
rmSync(stage, { recursive: true, force: true })
mkdirSync(stage, { recursive: true })
const command = found.build(app, stage)

if (existsSync('score.yaml')) copyFileSync('score.yaml', join(stage, 'score.yaml'))
else if (command) writeFileSync(join(stage, 'score.yaml'), recipe(app, command))
else throw new Error('add a score.yaml: the start command isn\'t obvious from this repository')

const zip = join(out, `${app}-${version}-windows-x64.zip`)
rmSync(zip, { force: true })
const names = readdirSync(stage)
if (windows) execFileSync(join(process.env.SystemRoot, 'System32', 'tar.exe'), ['-a', '-c', '-f', zip, '-C', stage, ...names], { stdio: 'inherit' })
else execFileSync('zip', ['-qr', zip, ...names], { cwd: stage, stdio: 'inherit' })
rmSync(stage, { recursive: true, force: true })
console.log(`packed ${zip}`)
if (process.env.GITHUB_OUTPUT) writeFileSync(process.env.GITHUB_OUTPUT, `zip=${zip}\n`, { flag: 'a' })

// A stand-in for GitHub Enterprise: a release API on localhost and asset storage on another host.
import { createHash } from 'node:crypto'
import { createServer } from 'node:https'
import { appendFileSync, readFileSync, readdirSync } from 'node:fs'
import { join } from 'node:path'

const [pfx, passphrase, dir] = process.argv.slice(2)
const token = 'Bearer e2e-token'
const problem = (text) => appendFileSync(join(dir, 'problems.txt'), `${text}\n`)

function releases(repo) {
  const folder = join(dir, repo)
  return readdirSync(folder).filter((n) => n.endsWith('.zip')).map((name) => {
    const bytes = readFileSync(join(folder, name))
    const version = /-(\d+\.\d+\.\d+)-/.exec(name)[1]
    return {
      tag_name: `v${version}`, draft: false, prerelease: false,
      assets: [{ name, state: 'uploaded', size: bytes.length, digest: `sha256:${createHash('sha256').update(bytes).digest('hex')}`, url: `https://localhost:8443/asset/${repo}/${name}` }],
    }
  })
}

createServer({ pfx: readFileSync(pfx), passphrase }, (req, res) => {
  const { pathname } = new URL(req.url, 'https://localhost')
  const parts = pathname.split('/').filter(Boolean)
  if (req.headers.host.startsWith('assets.test')) {
    if (req.headers.authorization) problem('the token reached the asset host')
    return res.end(readFileSync(join(dir, parts[0], parts[1])))
  }
  if (req.headers.authorization !== token) { problem(`no token on ${pathname}`); res.statusCode = 401; return res.end() }
  if (parts[0] === 'asset') { res.writeHead(302, { location: `https://assets.test:8443/${parts[1]}/${parts[2]}` }); return res.end() }
  if (pathname.includes('/commits/')) return res.end('c0ffee')
  const body = JSON.stringify(releases(parts[4]))
  const etag = `"${createHash('sha256').update(body).digest('hex')}"`
  if (req.headers['if-none-match'] === etag) { appendFileSync(join(dir, 'not-modified.txt'), '.'); res.writeHead(304, { etag }); return res.end() }
  res.writeHead(200, { etag, 'content-type': 'application/json' })
  res.end(body)
}).listen(8443)

import { appendFileSync } from 'node:fs'
import { createServer } from 'node:http'
import { connect } from 'node:net'

const [log] = process.argv.slice(2)
const proxy = createServer((_, res) => res.writeHead(400).end())
proxy.on('connect', (req, client, head) => {
  appendFileSync(log, `${req.url}\n`)
  const [host, port] = req.url.split(':')
  const server = connect(port, host, () => {
    client.write('HTTP/1.1 200 OK\r\n\r\n')
    server.write(head)
    server.pipe(client).pipe(server)
  })
  server.on('error', () => client.destroy())
  client.on('error', () => server.destroy())
})
proxy.listen(3199, '127.0.0.1')

require('node:http').createServer((_, res) => res.end(process.execPath)).listen(18081, '127.0.0.1')

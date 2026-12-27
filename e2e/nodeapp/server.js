require('node:http').createServer((_, res) => res.end(process.execPath)).listen(Number(process.env.PORT ?? 18081), '127.0.0.1')

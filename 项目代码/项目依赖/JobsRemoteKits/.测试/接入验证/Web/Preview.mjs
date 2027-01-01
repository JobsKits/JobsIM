import http from 'node:http'
import {readFileSync} from 'node:fs'
import {extname} from 'node:path'
import {pathToFileURL} from 'node:url'

const media = {'.css':'text/css','.html':'text/html','.js':'text/javascript','.mjs':'text/javascript',
    '.svg':'image/svg+xml','.json':'application/json','.wasm':'application/wasm','.txt':'text/plain'}
export const kitFiles = new Map()
function expose(path, dir, names) {
    for (const name of names.split(' ')) {
        const file = new URL('../'+dir+'/'+name, import.meta.url)
        kitFiles.set(path+name, file)
        if (name==='index.html') kitFiles.set(path,file)
    }
}
export const site = 'index.html Style.css App.js Mark.svg THREE.txt'
expose('/kits/','../../.官网',site+' Results.json')
expose('/demo/','Web','index.html Demo.mjs')
expose('/offline/','Web/Embedded','index.html')
expose('/sdk/','../../项目代码/Packages/Web','Session.mjs Peer.mjs Desk.mjs View.css')
expose('/sdk/','../../项目代码/Core/Dist','remote.wasm')

export function serveFile(req, res, files=kitFiles) {
    const path=req.url.split('?')[0]
    if (['/kits','/demo','/app','/offline'].includes(path)) {
        res.writeHead(308,{Location:path+'/'})
        return res.end()
    }
    const file=files.get(path)
    if (!file || !['GET','HEAD'].includes(req.method)) return res.writeHead(404).end()
    res.setHeader('Content-Type',media[extname(file.pathname)])
    try {res.end(readFileSync(file))}
    catch {res.writeHead(404).end()}
}

if (process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) {
    const port=Number(process.env.PORT||4281)
    const server=http.createServer((req,res)=>{
        if (!['localhost:'+port,'127.0.0.1:'+port].includes(req.headers.host)) return res.writeHead(403).end()
        res.setHeader('Cache-Control','no-store')
        res.setHeader('X-Content-Type-Options','nosniff')
        res.setHeader('X-Frame-Options','DENY')
        if (req.url==='/' || req.url==='/app/') return res.writeHead(302,{Location:'/demo/'}).end()
        if (req.url==='/demo/' || req.url==='/demo/index.html') {
            res.setHeader('Content-Type','text/html')
            return res.end(readFileSync(kitFiles.get('/demo/'),'utf8')
                .replace('href="/app/">发起协作','href="/offline/">离线练习'))
        }
        serveFile(req,res)
    })
    server.listen(port,'127.0.0.1',()=>console.log('JobsRemoteKits  http://127.0.0.1:'+port+'/demo/\n关闭此运行终端，服务将结束'))
}

import { build } from 'esbuild'
import { Graph, layout } from '@dagrejs/dagre'
import { readFileSync as readFile, writeFileSync as write, readdirSync, mkdirSync, unlinkSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { fileURLToPath } from 'node:url'
import { readReport } from './src/score.mjs'

process.chdir(fileURLToPath(new URL('.',import.meta.url)))
const read = path=>readFile(path,'utf8')
const escape = s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
const sources = path=>[...read(path).matchAll(/^```mermaid\s*\n([\s\S]*?)^```/gm)].map(m=>m[1].trim())
const root=process.env.JOBS_RELAY_ROOT||'..'
const arch=sources(root+'/README.md')
const deploy=sources(root+'/部署/README.md')
const charts=[['业务接入',arch[0]],['服务架构',arch[1]],['部署流程',deploy[0]]]
for(const d of readdirSync(root+'/部署',{withFileTypes:true})) {
  if(!d.isDirectory()||!/^[a-z\d -]+$/i.test(d.name)) continue
  try {
    for(const [i,source] of sources(root+'/部署/'+d.name+'/README.md').entries())
      charts.push([d.name+(i?' · '+(i+1):''),source])
  } catch(e) {if(e.code!=='ENOENT') throw e}
}

// Only parse the annotated flowcharts used by this project. Fail closed on unknown edges.
function chart([title,source],index) {
  const [mode,...lines]=source.split('\n')
  if(!/^flowchart (TD|LR|TB)$/.test(mode)) throw Error('无法解析 '+title)
  const g=new Graph({multigraph:true}).setGraph({rankdir:mode.slice(-2),marginx:15,marginy:15,nodesep:30,ranksep:36})
  function node(value) {
    const m=value.match(/^(\w+)(?:([\[{])"([^"]+)"[\]}])?$/)
    if(!m) throw Error('流程图节点 '+value)
    const [,id,type,label]=m
    if(label) g.setNode(id,{label,type,width:[...label].length*14+38,height:42})
    return id
  }
  lines.filter(x=>x.trim()).forEach((line,i)=>{
    const m=line.trim().match(/^(.+?)\s*-->\s*(?:\|([^|]+)\|)?\s*(.+)$/)
    if(!m) throw Error('流程图边 '+line)
    g.setEdge(node(m[1]),node(m[3]),m[2]?{label:m[2],width:m[2].length*13,height:18}:{},String(i))
  })
  layout(g)
  const {width,height}=g.graph()
  const id='arr'+index
  const edges=g.edges().map(ref=>{
    const {points,x,y,label}=g.edge(ref)
    return '<polyline marker-end="url(#'+id+')" points="'+points.map(p=>p.x+','+p.y).join(' ')+'"/>'+
      (label?'<text class="edge" x="'+x+'" y="'+(y+4)+'">'+escape(label)+'</text>':'')
  }).join('')
  const nodes=g.nodes().map(n=>{
    const {label,x,y,width,type}=g.node(n)
    return '<g transform="translate('+x+' '+y+')"><rect class="'+(type==='{'?'branch':'node')+'" x="'+(-width/2)+'" y="-21" width="'+width+'" height="42" rx="9"/><text y="5">'+escape(label)+'</text></g>'
  }).join('')
  write('dist/diagram-'+index+'.mmd',source+'\n')
  return '<div class="diagram" data-index="'+index+'" '+(index?'hidden':'')+'><svg viewBox="0 0 '+width+' '+height+'" role="img" aria-label="'+escape(title)+'"><defs><marker id="'+id+'" markerWidth="7" markerHeight="7" refX="7" refY="3" orient="auto"><path d="M0 0L7 3L0 6Z"/></marker></defs>'+edges+nodes+'</svg></div>'
}

const manifest=readdirSync('review').filter(f=>f.endsWith('.json')).sort().reverse().map(file=>{
  const data=read('review/'+file)
  const doc=JSON.parse(data)
  if(file!==doc.id+'.json') throw Error('报告标识与文件名不符')
  readReport(doc,Date.parse(doc.date))
  const digest=createHash('sha256').update(data).digest('hex')
  return {file,id:doc.id,date:doc.date,digest,data}
}).sort((a,b)=>b.date.localeCompare(a.date))
mkdirSync('dist',{recursive:true})
for(const item of manifest) write('dist/'+item.file,item.data)
const result=await build({
  entryPoints:['src/app.mjs','src/style.css'], outdir:'dist',bundle:true,splitting:true,
  format:'esm',target:'es2022',minify:true,entryNames:'[name]-[hash]',metafile:true,
  define:{__REPORTS__:JSON.stringify(manifest.map(({data,...info})=>info))}
})
const asset=path=>Object.keys(result.metafile.outputs).find(k=>result.metafile.outputs[k].entryPoint===path).slice(5)
const html=read('src/index.html').replace('APP_JS',asset('src/app.mjs')).replace('STYLE_CSS',asset('src/style.css'))
  .replace('DIAGRAM_OPTIONS',charts.map(([name],i)=>'<option value="'+i+'">'+escape(name)+'</option>').join(''))
  .replace('DIAGRAM_BODY',charts.map(chart).join(''))
write('dist/index.html',html)
// A second entry can be opened directly from Finder. It runs the same report verifier.
const offline=await build({
  entryPoints:['src/app.mjs'],bundle:true,format:'iife',target:'es2022',
  write:false,minify:true,define:{__REPORTS__:JSON.stringify(manifest)}
})
const embedded=html.replace(/<script type="module" src="[^"]+"><\/script>/,()=>
   '<script defer src="data:text/javascript;base64,'+Buffer.from(offline.outputFiles[0].contents).toString('base64')+'"></script>')
write('dist/本机预览.html',embedded)
write('dist/licenses.txt',['three/LICENSE','@dagrejs/dagre/LICENSE','@dagrejs/graphlib/LICENSE'].map(f=>f+'\n'+read('node_modules/'+f)).join('\n\n'))
write('dist/icon.svg',read('src/icon.svg'))
// 只移除本构建器生成且不再引用的旧哈希包。
for(const file of readdirSync('dist')) {
  if(/^(app|chunk|scene|style)-[A-Z0-9]{8}\.(js|css)$/.test(file) && !Object.hasOwn(result.metafile.outputs,'dist/'+file)) {
    unlinkSync('dist/'+file)
  }
}
console.log('已构建静态站点，'+charts.length+' 张架构与部署图，'+manifest.length+' 份评测报告')

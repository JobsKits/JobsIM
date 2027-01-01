import { note } from './Store.mjs'
import source from './Store.mjs?raw'
import { strings } from './Strings.mjs'

const byId = id => document.getElementById(id)
const input = byId('text')
let t, state, status = 'empty', error, busy
document.querySelector('code').textContent = 'npm install ../../../项目代码/Packages/Web\n\n' + source
function render() {
  t = strings(navigator.languages)
  document.documentElement.lang = t.lang
  for (const el of document.querySelectorAll('[data-text]')) el.textContent = t[el.dataset.text]
  input.placeholder = t.sample
  byId('value').textContent = state?.body ?? t.empty
  byId('count').textContent = state?.count ?? '–'
  byId('status').textContent = busy ? '…' : error ? t.error + ' · ' + error : t[status]
  byId('status').className = error || status === 'unsupported' ? 'error' : ''
  byId('version').textContent = state?.version ?? ''
  byId('engine').textContent = state ? 'SQLite ' + state.engine + ' · OPFS' : ''
  byId('replay').disabled = busy || !state?.body
  byId('read').disabled = busy
  byId('write').disabled = busy || !input.value.trim()
}
async function run(action) {
  if (busy) return
  busy = true
  error = undefined
  render()
  try {
    state = await note(action, input.value.trim())
    status = state.replay ? 'reused' : action === 'write' ? 'saved' : state.body ? 'loaded' : 'empty'
  } catch (e) {
    if (e.message === 'unsupported') status = 'unsupported'
    else error = e.message
    state = undefined
  } finally {
    busy = false
    render()
  }
}
document.querySelector('form').onsubmit = event => {
  event.preventDefault()
  if (input.value.trim()) run('write')
}
input.oninput = render
input.value = strings(navigator.languages).sample
byId('read').onclick = () => run('read')
byId('replay').onclick = () => run('replay')
window.addEventListener('languagechange', render)
run('read')

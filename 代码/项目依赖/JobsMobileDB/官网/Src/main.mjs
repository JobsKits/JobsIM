import { checkArtifact, checkIndex } from './measurement.mjs'
import { dictionary, languages, preferred } from './languages.mjs'

const $ = selector => document.querySelector(selector)
const root = document.documentElement
const themes = ['system', 'light', 'dark']
const dark = matchMedia('(prefers-color-scheme: dark)')
const reduced = matchMedia('(prefers-reduced-motion: reduce)')
const key = 'JobsMobileDB.site'
const preview = location.protocol === 'file:'
const resultsPath = document.currentScript?.dataset.results || 'Results/'
const settings = {theme: 'system', language: 'system'}
try {
  const saved = JSON.parse(localStorage.getItem(key))
  if (themes.includes(saved?.theme)) settings.theme = saved.theme
  if (Object.hasOwn(languages, saved?.language)) settings.language = saved.language
  if (saved?.theme !== undefined && saved.theme !== settings.theme) {
    localStorage.setItem(key, JSON.stringify({...saved, theme: settings.theme}))
  }
} catch {}
let words, locale, current, report, problem = false

function appearance() {
  root.dataset.theme = settings.theme
  root.toggleAttribute('data-dark', settings.theme === 'dark' ||
    (settings.theme === 'system' && dark.matches))
}
function translate() {
  locale = settings.language === 'system' ? preferred(navigator.languages) : settings.language
  root.lang = locale
  words = dictionary(locale)
  document.title = 'JobsMobileDB · ' + words.product
  for (const label of document.querySelectorAll('[data-i]')) {
    const value = words[label.dataset.i]
    label.textContent = label.dataset.i === 'comment' ? '// ' + value : value
  }
  for (const item of document.querySelectorAll('[data-label]')) {
    item.title = words[item.dataset.label]
    item.setAttribute('aria-label', item.title)
  }
  window.translateReportHelp(words)
  if (trigger) closeMenu(true)
  render()
}

const choices = $('#choices')
let trigger
let motion
function slide(open) {
  motion?.cancel()
  choices.hidden = false
  motion = choices.animate([{clipPath: 'inset(0 0 100% 0)'}, {clipPath: 'inset(0)'}], {
    duration: reduced.matches ? 0 : 150, easing: 'ease-out', direction: open ? 'normal' : 'reverse'
  })
  choices.inert = !open
  motion.onfinish = () => { choices.hidden = !open }
}
function closeMenu(focus = false) {
  if (!trigger) return
  trigger.setAttribute('aria-expanded', 'false')
  if (focus) trigger.focus()
  trigger = null
  slide(false)
}
for (const button of document.querySelectorAll('.preferences > button')) {
  button.onclick = () => {
    if (button === trigger) return closeMenu()
    closeMenu()
    trigger = button
    const name = button.id
    const options = name === 'language' ?
      {system: '🌐 ' + words.system, ...languages} :
      Object.fromEntries(themes.map(t => [t, words[t]]))
    choices.replaceChildren()
    for (const [value, label] of Object.entries(options)) {
      const choice = add(choices, 'button', label)
      choice.setAttribute('aria-pressed', settings[name] === value)
      if (name === 'language' && value !== 'system') choice.lang = value
      choice.onclick = () => {
        settings[name] = value
        try { localStorage.setItem(key, JSON.stringify(settings)) } catch {}
        closeMenu(true)
        appearance()
        translate()
      }
    }
    trigger.setAttribute('aria-expanded', 'true')
    slide(true)
    choices.querySelector('[aria-pressed=true]').focus({preventScroll: true})
  }
}
choices.onkeydown = event => {
  const delta = {ArrowUp: -1, ArrowDown: 1}[event.key]
  if (!delta) return
  event.preventDefault()
  const nodes = [...choices.children]
  nodes[(nodes.indexOf(event.target) + delta + nodes.length) % nodes.length].focus()
}
document.addEventListener('keydown', event => {
  if (event.key === 'Escape') closeMenu(true)
})
for (const event of ['focusin', 'pointerdown']) {
  document.addEventListener(event, e => {
    if (!e.target.closest('.preferences')) closeMenu()
  })
}
dark.addEventListener('change', appearance)
window.addEventListener('languagechange', translate)
const jumps = $('.jumps')
const [up, down] = jumps.querySelectorAll('a')
const scroller = document.scrollingElement
const header = document.querySelector('header')

function updateJumps() {
  const end = scroller.scrollHeight - scroller.clientHeight
  const focused = document.activeElement
  jumps.hidden = end <= 1
  up.hidden = scroller.scrollTop <= 1
  down.hidden = scroller.scrollTop >= end - 1
  if (jumps.hidden) return
  if (focused === up && up.hidden) down.focus({ preventScroll: true })
  if (focused === down && down.hidden) up.focus({ preventScroll: true })
}

function layout() {
  document.documentElement.style.setProperty('--bar-height', header.offsetHeight + 'px')
  updateJumps()
}

jumps.addEventListener('click', event => {
  const link = event.target.closest('a')
  if (!link || event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) return
  event.preventDefault()
  window.scrollTo({ top: link === up ? 0 : scroller.scrollHeight, behavior: 'instant' })
  updateJumps()
})
const resize = new ResizeObserver(layout)
resize.observe(header)
resize.observe(document.body)
window.addEventListener('resize', layout)
window.addEventListener('scroll', updateJumps, { passive: true })
layout()
let copyTimer
$('#copy').onclick = async () => {
  clearTimeout(copyTimer)
  try {
    await navigator.clipboard.writeText($('code').textContent)
    $('#copy').textContent = words.copied
  } catch {
    $('#copy').textContent = words.manual
    getSelection().selectAllChildren($('code'))
  }
  copyTimer = setTimeout(() => { $('#copy').textContent = words.copy }, 2400)
}

const tabs = [...document.querySelectorAll('[data-layer]')]
const model = $('.model')
let layer = 0
function choose(i) {
  layer = i
  for (const index of tabs.keys()) {
    tabs[index].setAttribute('aria-pressed', index === layer)
    $('.stack').children[index].classList.toggle('active', index === layer)
  }
  model.dispatchEvent(new CustomEvent('layer', {detail: layer}))
}
for (const i of tabs.keys()) tabs[i].onclick = () => choose(i)
model.onclick = () => choose((layer + 1) % tabs.length)
choose(0)

function add(parent, tag, value) {
  const el = document.createElement(tag)
  if (value !== undefined) el.textContent = value
  parent.append(el)
  return el
}
function render() {
  const notice = $('#notice')
  if (preview) {
    $('.refresh').hidden = true
    notice.textContent = words.preview
    return
  }
  notice.toggleAttribute('data-ok', !problem)
  notice.toggleAttribute('data-empty', !report && !problem && !!current)
  notice.textContent = problem ? words.offline : report ? words.current + ' #' + report.batch : current ? words.empty : ''
  const pane = $('#batch')
  pane.replaceChildren()
  if (!report) return
  const s = report.setup
  const num = new Intl.NumberFormat(locale, {maximumSignificantDigits: 5})
  const pct = new Intl.NumberFormat(locale, {style: 'percent', maximumFractionDigits: 2})
  const when = new Date(report.measuredAt).toLocaleString(locale, {timeZoneName: 'short'})
  const meta = add(pane, 'p', [
    '#' + report.batch, when, s.platform + ' ' + s.os, s.device,
    num.format(s.rows) + ' ' + words.rows, words[s.start],
    s.encryption === 'none' ? words.plain : s.encryption,
    s.journal + ' / ' + s.durability, words.attempts + ' ' + s.attempts
  ].join(' · ') + ' · ')
  const link = add(meta, 'a', words.report + ' ↗')
  link.href = report.url
  const box = add(pane, 'div')
  box.tabIndex = 0
  box.setAttribute('role', 'region')
  box.setAttribute('aria-label', words.results)
  const table = add(box, 'table')
  const head = add(add(table, 'thead'), 'tr')
  for (const name of [words.impl, words.first + ' P95 ↓', words.send + ' P95 ↓', words.rate + ' ↑']) {
    add(head, 'th', name).scope = 'col'
  }
  const body = add(table, 'tbody')
  const failed = []
  for (const row of report.summary) {
    const label = row.name === 'JobsMobileDB' ? row.name : row.name + ' ' + row.version
    if (!row.valid) {
      failed.push(label)
      continue
    }
    const tr = add(body, 'tr')
    add(tr, 'th', label).scope = 'row'
    for (const {metric, errors, value} of row.results) {
      const unit = metric === 'writesPerSecond' ? words.rows + '/s' : 'ms'
      const td = add(tr, 'td', value === null ? words.short : num.format(value) + ' ' + unit)
      td.dataset.title = head.cells[tr.cells.length - 1].textContent
      add(td, 'small', words.errors + ' ' + pct.format(errors / s.attempts))
    }
  }
  if (!body.rows.length) box.remove()
  if (failed.length) add(pane, 'p', words.failure + ' · ' + failed.join(', ')).className = 'failure'
}

async function load(path) {
  const response = await fetch(resultsPath + path, {
    cache: 'no-store', redirect: 'error', credentials: 'omit', signal: AbortSignal.timeout(5000)
  })
  if (!response.ok) throw Error('Benchmark unavailable')
  return response.arrayBuffer()
}
async function refresh() {
  const button = $('.refresh')
  if (preview || button.disabled) return
  button.disabled = true
  try {
    const decoder = new TextDecoder('utf-8', {fatal: true})
    const index = checkIndex(JSON.parse(decoder.decode(await load('latest.json'))))
    if (current) {
      if (index.revision < current.revision || index.high < current.high ||
          index.through < current.through || (index.revision === current.revision &&
          (index.batch !== current.batch || index.sha256 !== current.sha256))) {
        throw Error('Stale or inconsistent benchmark')
      }
      if (index.revision === current.revision && !problem && !index.batch) return
    }
    if (index.batch) {
      const bytes = await load(index.batch + '.json')
      const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes))
      const actual = Array.from(digest, byte => byte.toString(16).padStart(2, '0')).join('')
      if (actual !== index.sha256) throw Error('Invalid digest')
      const next = checkArtifact(JSON.parse(decoder.decode(bytes)))
      if (next.batch !== index.batch || next.measuredAt > index.through) throw Error('Conflicting identity')
      if (current?.revision === index.revision && !problem) return
      report = next
    }
    current = index
    problem = false
  } catch {
    problem = true
  } finally {
    button.disabled = false
  }
  render()
}
appearance()
translate()
refresh()
$('.refresh').addEventListener('click', refresh)
document.addEventListener('visibilitychange', () => { if (!document.hidden) refresh() })
window.addEventListener('online', refresh)
setInterval(() => { if (!document.hidden) refresh() }, 30000)

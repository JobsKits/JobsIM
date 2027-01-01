import {words} from './words.mjs'

const theme = document.querySelector('header #theme')
const dark = matchMedia('(prefers-color-scheme: dark)')
const themeKey = 'jobsrelay-theme'
function applyTheme() {
  const follow = theme.value === 'system'
  document.documentElement.dataset.theme = follow ? (dark.matches ? 'dark' : 'light') : theme.value
}
function restoreTheme(value) {
  theme.value = ['light','dark'].includes(value) ? value : 'system'
  applyTheme()
}
let savedTheme
try { savedTheme = localStorage.getItem(themeKey) } catch {}
restoreTheme(savedTheme)
theme.addEventListener('change', () => {
  try { localStorage.setItem(themeKey, theme.value) } catch {}
  applyTheme()
})
dark.addEventListener('change', applyTheme)

const languages = new Map([
  ['zh-CN', '🇨🇳 简体中文'], ['zh-TW', '🇨🇳 繁體中文'], ['bo', '🇨🇳 བོད་ཡིག'],
  ['en', '🇬🇧 English'], ['ja', '🇯🇵 日本語'], ['fr', '🇫🇷 Français'],
  ['es', '🇪🇸 Español'], ['de', '🇩🇪 Deutsch'], ['ru', '🇷🇺 Русский'], ['ko', '🇰🇷 한국어'],
])
const key = 'jobsrelay-language'
const patterns = []
for (const [source, row] of Object.entries(words)) {
  if (!/\{\d+\}/.test(source)) continue
  const order = []
  const pattern = source.split(/(\{\d+\})/).map(part => {
    if (!/^\{\d+\}$/.test(part)) return part.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
    order.push(part)
    return '(.+?)'
  }).join('')
  patterns.push({ test: new RegExp('^' + pattern + '$'), order, row })
}
const codes = [...languages.keys()]
let locale, column
function systemLanguage() {
  for (const entry of navigator.languages?.length ? navigator.languages : [navigator.language]) {
    const tag = entry.toLowerCase().replaceAll('_', '-')
    const base = tag.split('-')[0]
    if (base === 'zh') return /^zh-(hant|tw|hk|mo)(-|$)/.test(tag) ? 'zh-TW' : 'zh-CN'
    if (languages.has(base)) return base
  }
  return 'zh-CN'
}
function translate(source) {
  if (column < 0 || typeof source !== 'string') return source
  if (Object.hasOwn(words, source)) return words[source][column] || source
  if (!/[\u3400-\u9fff]/.test(source)) return source
  for (const { test, row, order } of patterns) {
    const match = test.exec(source)
    if (!match || !row[column]) continue
    return row[column].replace(/\{\d+\}/g, token => {
      const value = match[order.indexOf(token) + 1]
      return Object.hasOwn(words, value) ? words[value][column] || value : value
    })
  }

  return source
}
const language = document.createElement('select')
language.id = 'language-choice'
language.add(new Option('跟随系统', 'system'))
for (const [code, name] of languages) {
  const option = new Option(name, code)
  option.lang = code
  language.add(option)
}
const pair = document.createElement('span')
pair.className = 'site-preferences'
pair.translate = false
const previous = theme.closest('label') || theme
previous.replaceWith(pair)
// 移动原生控件，保留已有事件、键盘操作及宿主的主题存储逻辑。
function choice(select, kind, shape) {
  const label = document.createElement('label')
  label.className = 'site-choice site-' + kind + (select === theme ? ' theme' : '')
  label.innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" aria-hidden="true"><circle cx="12" cy="12" r="9"/>' + shape + '</svg><span class="site-caption" aria-hidden="true"></span><i class="site-arrow" aria-hidden="true"></i>'
  label.append(select)
  pair.append(label)
  return label.querySelector('.site-caption')
}
const mode = choice(theme, 'theme', '<path fill="currentColor" d="M12 3a9 9 0 0 1 0 18Z"/>')
const name = choice(language, 'language', '<ellipse cx="12" cy="12" rx="4" ry="9"/><path d="M3 12h18"/>')
const attributes = ['aria-label', 'title', 'placeholder', 'alt', 'aria-description', 'aria-valuetext']
const ignore = 'pre,code,kbd,samp,script,style,textarea,svg,.mermaid,[translate="no"],[data-no-i18n]'
const cache = new WeakMap()
// 只记录文本节点及属性的原文。切换时保留筛选、焦点、折叠状态和演示对象。
function localize(node, attr) {
  const current = attr ? node.getAttribute(attr) : node.data
  if (!current?.trim()) return
  const state = cache.get(node) || new Map()
  const saved = state.get(attr)
  const source = saved?.rendered === current ? saved.source : current
  const key = source.trim()
  const value = translate(key)
  if (value === key && !saved) return
  const rendered = source.replace(key, () => value)
  state.set(attr, { source, rendered })
  cache.set(node, state)
  if (current === rendered) return
  if (attr) node.setAttribute(attr, rendered)
  else node.data = rendered
}
function walk(node) {
  if (node.nodeType === Node.TEXT_NODE) return localize(node)
  if (node.nodeType !== Node.ELEMENT_NODE || node.matches(ignore)) return
  for (const attr of attributes) if (node.hasAttribute(attr)) localize(node, attr)
  for (const child of node.childNodes) walk(child)
}
const observer = new MutationObserver(records => {
  for (const record of records) {
    const parent = record.target.nodeType === Node.TEXT_NODE ? record.target.parentElement : record.target
    if (!parent?.isConnected || parent.closest(ignore)) continue
    if (record.type === 'attributes') localize(record.target, record.attributeName)
    else if (record.type === 'characterData') localize(record.target)
    else for (const node of record.addedNodes) walk(node)
  }
})
function captions() {
  mode.textContent = theme.selectedOptions[0]?.textContent || translate('跟随系统')
  name.textContent = languages.get(locale).split(' ').slice(1).join(' ')
  theme.parentNode.title = translate('主题') + ' · ' + mode.textContent
  language.parentNode.title = translate('语言') + ' · ' + language.selectedOptions[0].textContent
}
function apply() {
  locale = language.value === 'system' ? systemLanguage() : language.value
  column = codes.indexOf(locale) - 1
  document.documentElement.lang = locale
  observer.disconnect()
  language.setAttribute('aria-label', translate('语言'))
  theme.setAttribute('aria-label', translate('主题'))
  language.options[0].textContent = '🌐 ' + translate('跟随系统')
  for (const option of theme.options) {
    option.textContent = translate(({light:'白天', dark:'黑夜'})[option.value] || '跟随系统')
  }
  captions()
  walk(document.querySelector('title') || document.head)
  walk(document.body)
  observer.observe(document.body, { subtree:true, childList:true, characterData:true, attributeFilter:attributes })
  window.dispatchEvent(new CustomEvent('jobs-site-language', { detail:locale }))
}
function restore(value) {
  language.value = languages.has(value) ? value : 'system'
  apply()
}
theme.addEventListener('change', captions)
language.addEventListener('change', () => {
  try { localStorage.setItem(key, language.value) } catch {}
  apply()
})
window.addEventListener('languagechange', () => { if (language.value === 'system') apply() })
window.addEventListener('storage', event => {
  if (event.key === themeKey || event.key === null) {
    restoreTheme(event.newValue)
    captions()
  }
  if (event.key === key || event.key === null) restore(event.newValue)
})
let saved
try { saved = localStorage.getItem(key) } catch {}
restore(saved)

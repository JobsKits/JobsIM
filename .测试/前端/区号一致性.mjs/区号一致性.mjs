// JobsIM · 区号一致性
// Created by Jobs on 2026年12月26日，星期六.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'

const clients = new URL('../../../项目代码/大前端代码/', import.meta.url)
const read = path => readFileSync(new URL(path, clients), 'utf8')
const reference = JSON.parse(read('PC／Web端代码/Web/Src/CallingCodes.json'))
const regions = new Map()
for (const [iso, prefix, english, chinese] of reference) {
  assert.match(iso, /^[A-Z]{2}$/)
  assert.match(prefix, /^[1-9][0-9]{0,2}$/)
  assert.ok(english && chinese && !regions.has(iso), iso)
  regions.set(iso, prefix)
}
assert.equal(regions.size, 245)
assert.equal(regions.get('CN'), '86')
assert.equal(regions.get('HK'), '852')
assert.equal(regions.get('US'), '1')
assert.equal(regions.get('CA'), '1')
assert.equal(reference.find(row => row[1] === '1')[0], 'US')

// Compare order as well as values. Shared prefixes must have the same default on import.
const copies = [
  '移动端代码/iOS/JobsIM/UI/IMAuthVC/IMDialingRegion.swift',
  'PC／Web端代码/MacOS/Sources/JobsIMCore/IMDialingRegion.swift',
  '移动端代码/Android/app/src/main/java/com/jobs/im/PhoneDirectory.kt',
  '移动端代码/HarmonyOS/entry/src/main/ets/Data/PhoneDirectory.ets',
  'PC／Web端代码/WindowsOS/CallingCodes.tsv',
  'CLI端代码/cmd/jobsim/calling.tsv',
]
for (const file of copies) {
  const data = read(file).replace(/`([A-Z]{2}\t)/g, '\n$1').replace(/`;/g, '\n')
  const rows = data.split(/\r?\n/).map(line => line.trim()).filter(line => /^[A-Z]{2}\t/.test(line))
  assert.equal(rows.length, reference.length, file)
  rows.forEach((row, index) => {
    const fields = row.split('\t')
    assert.deepEqual(fields.slice(0, 4), reference[index], file + ' · ' + (index + 1))
    if (file.startsWith('PC／Web端代码/WindowsOS')) assert.equal(fields.filter(Boolean).length, 12)
  })
}
console.log('七端区号、顺序和中英文名称一致，共 ' + regions.size + ' 项。')

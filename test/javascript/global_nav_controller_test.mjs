import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import test from 'node:test'
import vm from 'node:vm'

const source = readFileSync(new URL('../../app/javascript/controllers/global_nav_controller.js', import.meta.url), 'utf8')
  .replace("import { Controller } from '@hotwired/stimulus'", 'class Controller {}')
  .replace('export default class', 'class GlobalNavController')

function setup(storage, unavailable = false) {
  const context = vm.createContext({})
  Object.defineProperty(context, 'sessionStorage', {
    get() {
      if (unavailable) throw new Error('Storage access denied')
      return storage
    }
  })
  const controller = vm.runInContext(`${source}\nnew GlobalNavController()`, context)
  const classes = new Set()
  const button = { setAttribute(name, value) { this[name] = value } }
  controller.element = {
    querySelectorAll: () => [],
    classList: { toggle(name, enabled) { enabled ? classes.add(name) : classes.delete(name) } }
  }
  controller.toggleTargets = [button]
  return { controller, classes, button }
}

function assertState(subject, collapsed) {
  assert.equal(subject.classes.has('is-global-nav-collapsed'), collapsed)
  assert.equal(subject.button['aria-expanded'], String(!collapsed))
  assert.equal(subject.button['aria-label'], collapsed ? '左ナビを開く' : '左ナビを閉じる')
}

test('restores and persists the navigation state when storage works', () => {
  const values = new Map([['global-nav-collapsed', 'true']])
  const storage = { getItem: (key) => values.get(key), setItem: (key, value) => values.set(key, value) }
  const subject = setup(storage)
  subject.controller.connect()
  assertState(subject, true)
  subject.controller.toggle()
  assertState(subject, false)
  assert.equal(values.get('global-nav-collapsed'), 'false')
  const reconnected = setup(storage)
  reconnected.controller.connect()
  assertState(reconnected, false)
})

test('starts expanded when reading storage fails', () => {
  const subject = setup({ getItem() { throw new Error('Read denied') } })
  subject.controller.connect()
  assertState(subject, false)
})

test('keeps toggling and updates accessibility attributes when saving fails', () => {
  const subject = setup({ getItem: () => 'true', setItem() { throw new Error('Quota exceeded') } })
  subject.controller.connect()
  subject.controller.toggle()
  assertState(subject, false)
  subject.controller.toggle()
  assertState(subject, true)
})

test('works when accessing sessionStorage itself throws', () => {
  const subject = setup(null, true)
  subject.controller.connect()
  assertState(subject, false)
  subject.controller.toggle()
  assertState(subject, true)
})

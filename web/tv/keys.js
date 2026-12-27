// The keys below the thumbs. Every one has its seat and keeps it, whether there is something to do
// with it or not. The large ones are held and pushed towards a target; that is up to match.js.
import {$, TONE, WORDS, LIGHT, RED_KEY, GREEN_KEY, VIOLET_KEY, el, place, text, glass, cells, icon, pic, sheetOf} from './kit.js'
import {P, onLayout} from './screen.js'
import {grab} from './touch.js'

const BIG = [122, 92], FLAT = [122, 40]
const SEAT = {heroic: ['left', 87], move: ['left', 186], wild: ['right', 87], attack: ['right', 186]}
const LOW = {special: ['left', 105, 'SPEZIAL', VIOLET_KEY], undo: ['left', 58, 'ZURÜCK', {icon: 'back'}], local: ['right', 105, 'ORTSAKTION', GREEN_KEY], end: ['right', 58, 'ZUG BEENDEN', RED_KEY]}
const large = {}, flat = {}
// {down(kind, f), move, up, cancel} for the large ones, {special, undo, local, end…} for the others.
export const hands = {}

export const seatOf = kind => {
  const [side, y] = SEAT[kind]
  return {x: (side === 'left' ? P.M : P.W - P.M - BIG[0]) + BIG[0] / 2, y: y + (P.H - 390) / 2 + BIG[1] / 2}
}

for (const kind in SEAT) {
  const e = large[kind] = el('key big ' + kind, $(SEAT[kind][0]))
  grab(e, {down: f => hands.down?.(kind, f), move: f => hands.move?.(kind, f), end: f => hands.up?.(kind, f), tap: f => hands.up?.(kind, f), cancel: f => hands.cancel?.(kind, f)})
}
for (const name in LOW) {
  const [side, , word, look] = LOW[name], e = flat[name] = el('key flat gone', $(side))
  const left = side === 'left', w = FLAT[0], h = FLAT[1]
  glass(e, w, h, {cut: left ? [10, 0, 10, 0] : [0, 10, 0, 10], ...look, icon: undefined})
  text(e, 't shade', (look.icon ? icon(look.icon, 18, 2.2) : '') + `<span>${word}</span>`, 'inset:0;display:flex;justify-content:center;align-items:center;gap:7px;font-size:18px')
  el('fill', e)
  grab(e, {down: f => hands.flatDown?.(name, f), tap: f => hands[name]?.(f), end: f => hands.flatUp?.(name, f), cancel: f => hands.flatUp?.(name, f), up: f => hands.flatUp?.(name, f)})
}
export const flatKey = name => flat[name]

onLayout(() => {
  for (const kind in SEAT) { const s = seatOf(kind); place(large[kind], s.x - BIG[0] / 2, s.y - BIG[1] / 2, ...BIG) }
  for (const name in LOW) { const [side, up] = LOW[name]; place(flat[name], side === 'left' ? P.M : P.W - P.M - FLAT[0], P.H - up, ...FLAT) }
})

// `keys`: kind -> {have, spent, ways}. `o`: {held, joker, gives (only a look ahead), word}
export function drawKeys(keys, o = {}) {
  for (const kind in SEAT) {
    const e = large[kind], own = {have: 0, spent: 0, ways: [], ...keys?.[kind]}, left = SEAT[kind][0] === 'left'
    const all = own.have + own.spent, held = o.held === kind
    const joker = kind !== 'wild' && (o.joker ? own.ways.some(w => w.w) : !own.have && own.ways.length > 0) && !o.gives && !o.plain
    const good = o.gives ? own.have > 0 : own.ways.length > 0 || (kind === 'wild' && own.have > 0)
    const lit = good && (own.have > 0 || joker), tone = joker ? TONE.wild : TONE[kind]
    const told = [all, own.have, lit, good, held, joker, o.joker && kind === 'wild', o.plain && o.word].join()
    e.classList.toggle('faint', !!o.held && !held)
    e.classList.toggle('held', held)
    if (e.dataset.told === told) continue
    e.dataset.told = told
    const chosen = kind === 'wild' && o.joker, many = all || (joker ? 1 : 0)
    glass(e, ...BIG, {cut: left ? [14, 0, 14, 0] : [0, 14, 0, 14], tone: lit || chosen ? tone : undefined, from: [left ? 0 : 1, 1], strong: held || chosen ? .95 : .55, print: held || chosen ? .6 : .42,
      light: lit ? (held || chosen ? '#ffffff' : LIGHT) : null, edge: lit ? .7 : own.have ? .5 : .30, solid: lit ? .92 : .55, line: chosen ? '#dcecff' : undefined})
    e.innerHTML = pic(kind + '_sticker', all ? 52 : 40) + `<div class="word t shade">${o.plain && o.word || WORDS[kind]}</div>`
      + (all && !o.plain ? cells(all, kind, {spent: own.spent, w: all > 6 ? 9 : 13}) : joker ? '<div class="by t shade">MIT JOKER</div>' : '')
    e.classList.toggle('empty', !many && !o.plain)
    e.classList.toggle('spent', !!all && !own.have && !joker)
    e.classList.toggle('idle', own.have > 0 && !good)
    e.classList.toggle('two', !!many || o.plain)
  }
}
// The two columns come in from the sides and leave again. `only`: a list of large keys to show.
export function showKeys(on, only) {
  for (const side of ['left', 'right']) $(side).classList.toggle('away', !on)
  for (const kind in SEAT) large[kind].classList.toggle('gone', !!only && !only.includes(kind))
}
export function showFlat(names) {
  for (const name in LOW) flat[name].classList.toggle('gone', !names.includes(name))
}
export function faintFlat(on) { for (const name in LOW) flat[name].classList.toggle('faint', on) }

// ---- the thumb as a stick, and the light from it to what it aims at
export function drawPad(pad) {
  const [g, k] = sheetOf('aim', P.W, P.H)
  if (!pad) return
  const {x, y, ways, color, beam} = pad, R = 52
  if (beam) {
    const mx = (beam.from.x + beam.to.x) / 2, my = Math.min(beam.from.y, beam.to.y) - 26
    for (const [w, a, b] of [[13, .16, 18], [6, .40, 10], [2.2, 1, 6]]) {
      g.save(); g.beginPath(); g.moveTo(beam.from.x, beam.from.y); g.quadraticCurveTo(mx, my, beam.to.x, beam.to.y)
      g.lineWidth = w; g.globalAlpha = a; g.strokeStyle = w < 3 ? '#fff' : color; g.shadowColor = color; g.shadowBlur = b * k; g.lineCap = 'round'; g.stroke(); g.restore()
    }
  }
  g.save(); g.beginPath(); g.arc(x, y, R, 0, 7); g.fillStyle = 'rgba(3,10,24,.55)'; g.fill(); g.lineWidth = 1.4; g.strokeStyle = 'rgba(255,255,255,.55)'; g.stroke(); g.restore()
  for (const [t, on] of ways) {
    const z = on ? 1.5 : 1
    g.save(); g.translate(x + Math.cos(t) * R, y + Math.sin(t) * R); g.rotate(t); g.beginPath(); g.moveTo(-3 * z, -6.5 * z); g.lineTo(4.5 * z, 0); g.lineTo(-3 * z, 6.5 * z)
    g.lineWidth = on ? 5 : 3.4; g.strokeStyle = on ? '#fff' : color; g.shadowColor = color; g.shadowBlur = (on ? 14 : 5) * k; g.stroke(); g.restore()
  }
}

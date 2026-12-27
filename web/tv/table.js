// The table seen from the sofa: the ring with its places, arranged as on the TV, the villain in the
// middle, who stands where, and the frame that shows where the camera of the TV is.
import {$, GOLD, el, place, text, icon, glass, media, onto, safe, sheetOf} from './kit.js'
import {P, onLayout} from './screen.js'
import {grab} from './touch.js'
import {mug} from './figure.js'

const RING = {x: 422, y: 179, a: 160, b: 99, lean: .165}
const PLATE = [.86, .74], BOX = [150, 84]
const board = $('board'), ring = $('ring')
let seen = null, plates = [], middle = null, finder = null, tag = null, red = false, stamp = ''
// What a finger on a place does: {tap(i), hold(i), drop(), swipe(finger)}; -2 is the middle.
export const hands = {}

export const angleOf = i => 2 * Math.PI * (i + (seen?.turned ?? .5)) / (seen?.places.length || 6)
const spot = i => ({u: Math.sin(angleOf(i)), v: -Math.cos(angleOf(i))})
function onTable(u, v) {
  const s = 1 / (1 - RING.lean * v)
  return {x: RING.x + u * RING.a * s, y: RING.y + v * RING.b * s, s}
}
function corners(i, grow = 1) {
  const {u, v} = spot(i), narrow = Math.min(1, 6 / (seen?.places.length || 6))
  const hw = PLATE[0] / 2 * grow * narrow, hh = PLATE[1] / 2 * grow
  return [[-hw, -hh], [hw, -hh], [hw, hh], [-hw, hh]].map(([x, y]) => onTable(u + x, v + y))
}
export const middleOf = i => i < 0 ? {x: RING.x, y: RING.y} : onTable(spot(i).u, spot(i).v)
// The way from the thumb to a place: where it lies on the ring, 0 to the right, 90 down.
export const wayTo = i => { const m = middleOf(i); return Math.atan2(m.y - RING.y, m.x - RING.x) }

onLayout(() => {
  const room = P.W - 2 * (P.M + 122), a = Math.max(112, Math.min(176, 160 * room / 500, (P.H - 175) * .744))
  Object.assign(RING, {x: P.W / 2, y: P.H * .459, a, b: a * .619})
  drawRing()
  stamp = ''
  if (seen) update(seen, {})
})

export function setRed(on) { if (on !== red) { red = on; drawRing() } }

function drawRing() {
  const [g, k] = sheetOf('ring', P.W, P.H)
  const hot = red ? '#ff6a63' : '#7fe3ff', mid = red ? 'rgba(255,70,70,' : 'rgba(70,190,240,'
  const path = (r, from = 0, to = 360) => {
    g.beginPath()
    for (let a = from; a <= to; a += 2) {
      const t = a * Math.PI / 180, p = onTable(r * Math.sin(t), -r * Math.cos(t))
      a === from ? g.moveTo(p.x, p.y) : g.lineTo(p.x, p.y)
    }
  }
  g.lineWidth = 1; g.strokeStyle = mid + '.18)'
  for (let i = 0; i < 12; i++) {
    const t = i * 30 * Math.PI / 180, p = onTable(.52 * Math.sin(t), -.52 * Math.cos(t)), q = onTable(1.5 * Math.sin(t), -1.5 * Math.cos(t))
    g.beginPath(); g.moveTo(p.x, p.y); g.lineTo(q.x, q.y); g.stroke()
  }
  path(1.5)
  const f = g.createRadialGradient(RING.x, RING.y + 20, 10, RING.x, RING.y + 20, RING.a * 1.75)
  f.addColorStop(0, mid + '.18)'); f.addColorStop(1, mid + '.03)'); g.fillStyle = f; g.fill()
  for (const [r, w, a, blur] of [[1.5, 2, .95, 14], [1.44, .8, .45, 0], [1.0, .8, .24, 0], [.50, 1, .42, 4]]) {
    g.save(); path(r); g.lineWidth = w; g.strokeStyle = w === 2 ? hot : mid + a + ')'
    g.globalAlpha = w === 2 ? a : 1; g.shadowColor = hot; g.shadowBlur = blur * k; g.stroke(); g.restore()
  }
  g.strokeStyle = mid + '.70)'
  for (let a = 0; a < 360; a += 4) {
    const t = a * Math.PI / 180, long = a % 20 ? .035 : .07
    const p = onTable(1.535 * Math.sin(t), -1.535 * Math.cos(t)), q = onTable((1.535 + long) * Math.sin(t), -(1.535 + long) * Math.cos(t))
    g.lineWidth = a % 20 ? 1 : 1.7; g.beginPath(); g.moveTo(p.x, p.y); g.lineTo(q.x, q.y); g.stroke()
  }
  for (const a of [20, 72, 128, 170, 205, 262, 318]) {
    g.save(); path(1.5, a, a + 14); g.lineWidth = 3.4; g.strokeStyle = red ? '#ffd2cd' : '#e4fbff'; g.shadowColor = hot; g.shadowBlur = 18 * k; g.stroke(); g.restore()
  }
}

// Two lines at most, broken near the middle.
function lines(name) {
  const words = name.toUpperCase().split(' ')
  if (words.length < 2 || name.length < 9) return name.toUpperCase()
  let best = 1, least = 99
  for (let i = 1; i < words.length; i++) {
    const long = Math.max(words.slice(0, i).join(' ').length, words.slice(i).join(' ').length)
    if (long < least) { least = long; best = i }
  }
  return words.slice(0, best).join(' ') + '\n' + words.slice(best).join(' ')
}

function build() {
  board.replaceChildren()
  plates = seen.places.map((p, i) => {
    const e = el('plate', board), q = corners(i), s = middleOf(i).s, low = q.map(c => ({x: c.x, y: c.y + 5.5}))
    const m = middleOf(i)
    e.style.transformOrigin = `${m.x}px ${m.y}px`
    el('edge', e).style.transform = onto(...BOX, low)
    const slab = el('slab', e, '<i></i><b></b>')
    slab.style.transform = onto(...BOX, q)
    slab.style.backgroundImage = `url(${media(p.img)})`
    const words = lines(p.name), size = 16.5 * s * RING.a / 160, name = el('name t shade', e, safe(words)), rows = words.split('\n').length
    const long = Math.max(...words.split('\n').map(w => w.length)), room = q[2].x - q[3].x - 14, fs = Math.min(size, room / (long * .47))
    name.style.fontSize = fs + 'px'; name.style.lineHeight = fs * .92 + 'px'
    place(name, q[3].x + 9, q[3].y - fs * .92 * rows - 5)
    const heads = el('heads', e), cost = el('cost t shade', e)
    place(cost, q[0].x + 10, q[0].y + 5)
    const own = {e, slab, heads, cost, q, s, told: ''}
    grab(slab, {table: true, tap: () => hands.tap?.(i), hold: () => hands.hold?.(i), drop: () => hands.drop?.(), end: swiped})
    return own
  })
  const z = 56 * RING.a / 160
  middle = el('core', board)
  place(middle, RING.x - z / 2, RING.y - z / 2 - 10, z, z + 18)
  middle.appendChild(mug(seen.foe.fig, z, {foe: true, thick: 2.2}))
  text(middle, 't shade', 'MISSIONEN', `left:-30px;right:-30px;top:${z + 3}px;text-align:center;font-size:13px;color:#ffb3ab`)
  grab(middle, {table: true, tap: () => hands.tap?.(-2), hold: () => hands.hold?.(-2), drop: () => hands.drop?.(), end: swiped})
  finder = el('finder', board, '<i></i><i></i><i></i><i></i>')
  tag = place(el('camera', board), P.W / 2 - 62, 10, 124, 34)
  glass(tag, 124, 34, {cut: [9, 0, 9, 0], solid: .92, line: '#a98638', light: GOLD})
  text(tag, 't', `${icon('tv', 20, 2)}<span>KAMERA</span>`, `inset:0;display:flex;align-items:center;justify-content:center;gap:7px;font-size:17px;color:${GOLD}`)
}
const swiped = f => { if (Math.hypot(f.dx, f.dy) > 34) hands.swipe?.(f) }

const heads = p => p.heads.map(h => (h.foe ? 'x' : '') + h.fig + (h.ko ? '-' : '')).join()

// `o`: {go: Map(place -> steps), ink, now: the one aimed at, here: whose turn it is, camera}
export function update(table, o = {}) {
  seen = table
  const now = [table.places.map(p => p.id).join(), table.foe.fig, P.W, P.H, table.turned].join('|')
  if (now !== stamp) { stamp = now; build() }
  const ink = o.ink || GOLD
  table.places.forEach((p, i) => {
    const own = plates[i], cost = o.go?.get(i), e = own.e
    e.style.setProperty('--c', ink)
    e.classList.toggle('here', o.here === i)
    e.classList.toggle('foe', p.heads.some(h => h.foe))
    e.classList.toggle('go', cost !== undefined)
    e.classList.toggle('off', !!o.go && cost === undefined && o.here !== i)
    e.classList.toggle('now', o.now === i)
    const steps = cost > 1 ? '×' + cost : ''
    if (own.cost.textContent !== steps) own.cost.textContent = steps
    const who = heads(p)
    if (own.told !== who) { own.told = who; seat(own, p) }
  })
  middle.classList.toggle('off', !!o.go)
  look(o.camera ?? -1)
}
function seat(own, p) {
  const n = p.heads.length, z = Math.min(32 * own.s, (own.q[1].x - own.q[0].x) * .92 / Math.max(1, n) - 3) * Math.min(1, RING.a / 150)
  own.heads.replaceChildren(...p.heads.map(h => { const m = mug(h.fig, z, {foe: h.foe, dark: h.ko}); m.dataset.fig = h.fig; return m }))
  place(own.heads, own.q[1].x - n * (z + 3) - 3, own.q[1].y - 9)
}

// A hero has gone from one place to another: his head jumps over.
export function hop(fig, from, to) {
  const target = plates[to]?.heads.querySelector(`[data-fig="${fig}"]`)
  if (!target) return
  const a = middleOf(from), b = middleOf(to), dx = a.x - b.x, dy = a.y - b.y
  target.animate([{transform: `translate(${dx}px,${dy}px)`, offset: 0}, {transform: `translate(${dx / 2}px,${dy / 2 - 34}px) scale(1.25)`, offset: .5}, {transform: 'none', offset: 1}], {duration: 460, easing: 'cubic-bezier(.35,0,.25,1)'})
}

// Four golden corners: the camera of the TV is here. -1: it shows the whole table.
export function look(at) {
  if (!finder) return
  const on = at !== -1 && (at === -2 || !!plates[at])
  finder.classList.toggle('on', on); tag.classList.toggle('on', on)
  if (!on) return
  const r = at === -2 ? [RING.x - 46, RING.y - 50, 92, 96] : (() => { const q = plates[at].q; return [q[3].x - 9, q[0].y - 14, q[2].x - q[3].x + 18, q[3].y - q[0].y + 28] })()
  place(finder, ...r)
}

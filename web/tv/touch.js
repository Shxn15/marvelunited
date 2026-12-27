// Fingers on the glass, in units of the page. A part of the page says what a finger on it does:
// grab(element, {down, tap, hold, drop, start, move, end, cancel}). Two fingers on the table belong
// to the camera.
import {$} from './kit.js'
import {toPage, fill, stay} from './screen.js'
import {stayAwake} from './awake.js'

const SLOP = 9, HOLD = 360
const hands = new WeakMap(), fingers = new Map()
let ground = {}, camera = null

export function grab(e, hand) { hands.set(e, hand); e.classList.add('touch'); return e }
export const onGround = hand => { ground = hand }
export const onCamera = hand => { camera = hand }

const phone = $('phone')
phone.addEventListener('pointerdown', e => {
  e.preventDefault()
  const at = toPage(e), part = e.target.closest?.('.touch'), hand = (part && hands.get(part)) || ground
  const f = {id: e.pointerId, part, hand, x0: at.x, y0: at.y, x: at.x, y: at.y, dx: 0, dy: 0, vx: 0, vy: 0, t: performance.now(), moved: false, held: false, over: false}
  fingers.set(e.pointerId, f)
  try { phone.setPointerCapture(e.pointerId) } catch (x) { /* a finger that is gone already */ }
  if (fingers.size === 2 && camera && [...fingers.values()].every(g => g.hand.table)) return two()
  if (fingers.size > 1 && !hand.also) { f.over = true; return }
  hand.down?.(f)
  if (hand.hold) f.timer = setTimeout(() => { if (!f.moved && !f.over) { f.held = true; hand.hold(f) } }, hand.after || HOLD)
})
phone.addEventListener('pointermove', e => {
  const f = fingers.get(e.pointerId)
  if (!f) return
  const at = toPage(e), now = performance.now(), dt = Math.max(1, now - f.t)
  f.vx = .6 * f.vx + .4 * (at.x - f.x) / dt; f.vy = .6 * f.vy + .4 * (at.y - f.y) / dt
  f.x = at.x; f.y = at.y; f.t = now; f.dx = at.x - f.x0; f.dy = at.y - f.y0
  if (pair) return turn()
  if (f.over) return
  if (!f.moved && Math.hypot(f.dx, f.dy) > SLOP) {
    f.moved = true
    clearTimeout(f.timer)
    if (!f.held) f.hand.start?.(f)
  }
  f.hand.move?.(f)
})
function lift(e, broken) {
  const f = fingers.get(e.pointerId)
  if (!f) return
  fingers.delete(e.pointerId)
  clearTimeout(f.timer)
  if (pair) { if (!fingers.size) { pair = null; camera.end?.() } return }
  if (!broken) { fill(); stayAwake(); stay() }
  if (f.over) return
  if (performance.now() - f.t > 90) f.vx = f.vy = 0
  if (f.held) f.hand.drop?.(f)
  else if (broken) f.hand.cancel?.(f)
  else if (f.moved) f.hand.end?.(f)
  else f.hand.tap?.(f)
  f.hand.up?.(f)
}
phone.addEventListener('pointerup', e => lift(e, false))
phone.addEventListener('pointercancel', e => lift(e, true))
for (const kind of ['contextmenu', 'gesturestart', 'dblclick', 'selectstart', 'dragstart']) document.addEventListener(kind, e => e.preventDefault())
// Safari scrolls and zooms all the same, unless this says no.
document.addEventListener('touchmove', e => { if (!e.target.closest?.('.scrolls')) e.preventDefault() }, {passive: false})

// ---- two fingers: apart and together comes nearer, everything else turns the table
let pair = null
function two() {
  for (const f of fingers.values()) { clearTimeout(f.timer); if (!f.over) f.hand.cancel?.(f); f.over = true }
  pair = measure()
  camera.begin?.()
}
function measure() {
  const [a, b] = [...fingers.values()]
  return {x: (a.x + b.x) / 2, y: (a.y + b.y) / 2, far: Math.max(20, Math.hypot(a.x - b.x, a.y - b.y)), way: Math.atan2(b.y - a.y, b.x - a.x)}
}
function turn() {
  if (fingers.size < 2) return
  const now = measure()
  let twist = now.way - pair.way
  twist = Math.atan2(Math.sin(twist), Math.cos(twist))
  camera.turn({x: now.x - pair.x - twist * 115, y: now.y - pair.y, zoom: now.far / pair.far})
  pair = now
}

// ---- a long list: follows the finger and runs on, up and down or (`across`) to the side. The page may
// be turned, where the browser's own scrolling gets lost. hand({tap}) is for whatever lies in it.
export function scroller(view, inner, o = {}) {
  let at = 0, speed = 0, from = 0, run = 0
  const most = () => Math.max(0, (o.across ? inner.offsetWidth - view.clientWidth : inner.offsetHeight - view.clientHeight) + (o.more || 0))
  const lay = () => { inner.style.transform = o.across ? `translateX(${-at}px)` : `translateY(${-at}px)`; o.moved?.(at) }
  const glide = () => {
    cancelAnimationFrame(run)
    let then = performance.now()
    const step = now => {
      const dt = Math.min(40, now - then), end = most()
      then = now
      at += speed * dt; speed *= Math.pow(.9965, dt)
      const out = at < 0 ? at : at > end ? at - end : 0
      if (out) { at -= out * Math.min(1, dt / 90); speed *= .8 }
      lay()
      if (Math.abs(speed) > .02 || Math.abs(out) > .5) run = requestAnimationFrame(step)
      else if (out) { at -= out; lay() }
    }
    run = requestAnimationFrame(step)
  }
  const drive = {
    down() { cancelAnimationFrame(run); from = at; speed = 0 },
    move(f) { if (!f.moved) return; const end = most(), to = from - (o.across ? f.dx : f.dy); at = to < 0 ? to * .35 : to > end ? end + (to - end) * .35 : to; lay() },
    end(f) { speed = -(o.across ? f.vx : f.vy); glide() },
    cancel() { speed = 0; glide() }
  }
  const hand = (more = {}) => ({...drive, ...more, down: f => { drive.down(); more.down?.(f) }})
  grab(view, hand())
  return {hand, to(v, soft) { cancelAnimationFrame(run); const end = Math.max(0, Math.min(most(), v)); if (!soft) { at = end; return lay() } inner.style.transition = 'transform .28s cubic-bezier(.2,.8,.25,1)'; at = end; lay(); setTimeout(() => { inner.style.transition = '' }, 300) }, get at() { return at }, get most() { return most() }}
}

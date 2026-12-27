// The stage of the menus on this phone: the round table before the city at night, and on it whoever
// it is about, in the light of a projector. Blue for heroes, red for the villain.
import {$, el, media} from './kit.js'
import {P, onLayout} from './screen.js'
import {figure, cutout} from './figure.js'

const root = $('stage'), SHAPE = 844 / 390
// The projector in its picture: the middle of its foot, and how large the picture is.
const FOOT = {x: 330, y: 328, w: 660, h: 440, of: 1688}
let told = '', cast = [], ground = null, last = null

onLayout(() => { told = ''; if (last) show(last, true) })

// {red, cast: [{fig, x, y, high, ghost}]}: x across the picture, y where the foot stands (0 to 1).
export function show(o, again) {
  last = o
  root.classList.add('on')
  const w = Math.max(P.W, P.H * SHAPE), h = w / SHAPE, x0 = (P.W - w) / 2, y0 = P.H - h
  if (!ground || ground.red !== !!o.red || again) {
    const old = ground?.e
    ground = {e: el('ground'), red: !!o.red}
    ground.e.style.cssText = `left:${x0}px;top:${y0}px;width:${w}px;height:${h}px;background-image:url(${media(o.red ? 'stage-red' : 'stage-blue')})`
    root.prepend(ground.e)
    if (old) { ground.e.after(old); old.classList.add('gone'); setTimeout(() => old.remove(), 420) }
  }
  const now = JSON.stringify([o.cast, P.W, P.H, o.red])
  if (now === told) return
  told = now
  const before = cast
  cast = o.cast.map(one => {
    const e = el('one', root), foot = el('foot', e), size = one.high * 1.28 / 250, fw = FOOT.w / FOOT.of * w * size, fh = fw * FOOT.h / FOOT.w
    e.style.left = x0 + one.x * w + 'px'; e.style.top = y0 + one.y * h + 'px'
    foot.style.cssText = `width:${fw}px;height:${fh}px;left:${-FOOT.x / FOOT.w * fw}px;top:${-FOOT.y / FOOT.h * fh}px;background-image:url(${media(o.red ? 'foot-red' : 'foot-blue')})`
    if (one.fig) {
      const f = figure(one.fig, one.high, {ghost: one.ghost, foe: o.red})
      f.style.left = -one.high * .7045 / 2 + 'px'; f.style.top = -one.high - 2 + 'px'
      e.appendChild(f)
    }
    return {e, one}
  })
  for (const {e} of before) { e.classList.add('gone'); setTimeout(() => e.remove(), 260) }
}
export function hide() {
  last = null
  told = ''
  root.classList.remove('on')
  const old = cast
  cast = []
  setTimeout(() => { for (const {e} of old) e.remove() }, 300)
}
// Whoever comes next is cut out already.
export const prepare = figs => { for (const fig of figs) cutout(fig).catch(() => {}) }

// What stands and lies where the hero is, close by: all of it, and what can be hit or helped now with
// a frame around the one the thumb is on.
import {$, HOT, el, place, text, media, outline, frame, pic, safe} from './kit.js'
import {P} from './screen.js'
import {mug} from './figure.js'
import {grab} from './touch.js'

const root = $('near')
let shown = null

// Everything there with a place of its own: people in a row above, the large ones to the right.
function arrange(spot, ways, kind) {
  const things = spot.things.map(t => ({...t})), foes = spot.heads.filter(h => h.foe).map(h => ({...h, face: true}))
  const all = [...things.filter(t => t.on.startsWith('slot/')), ...things.filter(t => !t.on.startsWith('slot/')), ...foes]
  for (const way of ways) {
    const thing = all.find(t => t.on === way.on && !t.way)
    if (thing) thing.way = way
    // Nothing on the table stands for it.
    else all.push({on: way.on, pic: kind + '_sticker', name: way.name, way, extra: true})
  }
  const small = all.filter(t => t.on.startsWith('slot/') && !t.extra), big = all.filter(t => !small.includes(t))
  const rows = small.length > 3 || big.length > 1 || (small.length > 2 && big.length > 0 && big[0].extra), w = Math.max(340, Math.min(P.W - 2 * P.M - 250, 60 + big.length * 92)), h = rows ? 214 : 190
  const s = small.length > 5 ? 44 : 50
  small.forEach((t, i) => Object.assign(t, {x: 40 + i * (s + 8), y: rows ? 42 : 52, z: t.way ? s + 6 : s}))
  big.forEach((t, i) => Object.assign(t, {x: w - 56 - (big.length - 1 - i) * 92, y: rows ? 122 : 84, z: rows ? 74 : 82}))
  return {all, w, h}
}

// Returns the ways with where they are on the page: [{way, x, y}], from left to right.
export function showNear(spot, ways, kind, pick) {
  const {all, w, h} = arrange(spot, ways, kind), x = P.W / 2 - w / 2, y = Math.max(70, P.H * .47 - h / 2 - 6), c = [18, 0, 18, 0]
  root.replaceChildren()
  const e = place(el('nearby', root), x, y, w, h)
  e.innerHTML = `<svg width="${w}" height="${h}"><defs><clipPath id="nah"><path d="${outline(w, h, c)}"/></clipPath><linearGradient id="nahg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#04101f" stop-opacity=".30"/><stop offset=".5" stop-color="#04101f" stop-opacity=".42"/><stop offset="1" stop-color="#04101f" stop-opacity=".92"/></linearGradient></defs>
    <image href="${media(spot.img)}" width="${w}" height="${h}" preserveAspectRatio="xMidYMid slice" clip-path="url(#nah)"/><path d="${outline(w, h, c)}" fill="url(#nahg)"/><path d="${outline(w, h, c, .8)}" fill="none" stroke="#d8f5ff" stroke-width="1.6"/></svg>`
  text(e, 't shade', safe(spot.name), 'left:16px;bottom:10px;font-size:18px')
  const found = []
  for (const t of all) {
    const b = place(el('thing' + (t.way ? '' : ' dim'), e), t.x - t.z / 2, t.y - t.z / 2, t.z, t.z)
    if (t.face) b.appendChild(mug(t.fig, t.z, {foe: true}))
    else if (t.pic.startsWith('t-')) {
      b.innerHTML = `<u style="background-image:url(${media(t.pic)})"></u>`
      const line = el('line', b)
      line.style.backgroundImage = frame(t.z, t.z, [t.z * .22, 0, t.z * .22, 0], '#c9a2ff', 2)
    } else b.innerHTML = pic(t.pic, t.z)
    if (t.many !== undefined || t.life !== undefined) text(b, 't shade', t.many !== undefined ? '×' + t.many : `${t.life} LEBEN`, `left:-20px;right:-20px;top:${t.z + 2}px;text-align:center;font-size:14.5px`)
    else if (t.extra || (t.way && !t.on.startsWith('slot/'))) text(b, 't shade', safe(t.name), `left:-14px;right:-14px;top:${t.z + 2}px;text-align:center;font-size:12.5px;white-space:normal;line-height:.95`)
    if (t.way) {
      const mark = el('mark', b, '<i></i><i></i><i></i><i></i>')
      mark.style.setProperty('--c', HOT[kind])
      found.push({way: t.way, x: x + t.x, y: y + t.y, z: t.z, e: b})
      grab(b, {tap: () => pick(t.way)})
    }
  }
  found.sort((a, b) => a.x - b.x || a.y - b.y)
  shown = found
  requestAnimationFrame(() => root.classList.add('on'))
  return found
}
export function markNear(way) {
  for (const t of shown || []) t.e.classList.toggle('on', t.way === way)
}
export function hideNear() {
  if (!shown) return
  shown = null
  root.classList.remove('on')
}

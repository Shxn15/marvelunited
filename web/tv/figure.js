// Pictures of people: cut out of their portrait along the outline the game sends with it. A head for
// a frame with cut corners, a whole figure for the stage, a portrait as a card to choose.
import {el, media, sharp} from './kit.js'

const pictures = new Map(), cuts = new Map(), faces = {}

export const learnFaces = more => Object.assign(faces, more)

export function picture(key) {
  if (!pictures.has(key)) {
    pictures.set(key, new Promise((done, fail) => {
      let tries = 0
      const load = () => {
        const image = new Image()
        // Whoever stands on the stage comes before all the small heads.
        image.fetchPriority = 'high'
        image.onload = () => done(image)
        image.onerror = () => { if (tries++ < 2) setTimeout(load, 500 * tries); else { pictures.delete(key); fail(new Error(key)) } }
        image.src = media(key) + (tries ? '?' + tries : '')
      }
      load()
    }))
  }
  return pictures.get(key)
}
// Loaded ahead, so that they are there when they are needed.
export const fetchAhead = keys => { for (const key of keys || []) picture(key).catch(() => {}) }

const canvas = (w, h) => { const c = document.createElement('canvas'); c.width = Math.round(w); c.height = Math.round(h); return c }

// The figure without what is behind it. A phone has little room for canvases: only the last ones are kept.
const KEEP = 16
export function cutout(fig) {
  const known = cuts.get(fig)
  cuts.delete(fig)
  const cut = known || make(fig)
  cuts.set(fig, cut)
  if (!known) cut.catch(() => cuts.delete(fig))
  if (cuts.size > KEEP) {
    const [oldest, gone] = cuts.entries().next().value
    cuts.delete(oldest)
    gone.then(c => setTimeout(() => { c.width = c.height = 0 }, 3000), () => {})
  }
  return cut
}
async function make(fig) {
  const art = await picture('f-' + fig), c = canvas(art.naturalWidth, art.naturalHeight), g = c.getContext('2d', {willReadFrequently: true})
  const mask = await picture('m-' + fig).catch(() => null)
  if (mask) {
    g.drawImage(mask, 0, 0, c.width, c.height)
    const edge = g.getImageData(0, 0, c.width, c.height).data
    g.clearRect(0, 0, c.width, c.height)
    g.drawImage(art, 0, 0)
    const all = g.getImageData(0, 0, c.width, c.height)
    for (let i = 0; i < edge.length; i += 4) all.data[i + 3] = edge[i]
    g.putImageData(all, 0, 0)
  } else g.drawImage(art, 0, 0)
  return c
}

function corners(g, w, h, c) {
  g.beginPath(); g.moveTo(c, 0); g.lineTo(w, 0); g.lineTo(w, h - c); g.lineTo(w - c, h); g.lineTo(0, h); g.lineTo(0, c); g.closePath()
}

// A whole face in a frame with cut corners. `o`: {foe, line, thick, dark}.
export function mug(fig, size, o = {}) {
  const k = sharp(), c = canvas(size * k, size * k)
  c.className = 'mug'
  c.style.width = c.style.height = size + 'px'
  const g = c.getContext('2d')
  g.scale(k, k)
  const paint = art => {
    const cut = size * .22, ground = g.createLinearGradient(0, 0, size * .4, size)
    ground.addColorStop(0, o.foe ? '#9a1a2b' : '#2f86b5'); ground.addColorStop(1, o.foe ? '#2b0710' : '#0b2743')
    g.save(); corners(g, size, size, cut); g.clip()
    g.fillStyle = ground; g.fillRect(0, 0, size, size)
    if (art) {
      const [l, r, top, low] = faces[fig] || [.14, .86, .03], ratio = art.height / art.width, chin = low ?? top + 1.08 * (r - l) / ratio
      const w = Math.min(size * .97 / (r - l), size * .97 / ((chin - top) * ratio)), h = w * ratio
      g.imageSmoothingQuality = 'high'
      g.drawImage(art, size * .5 - (l + r) / 2 * w, Math.min(size * .05 - top * h, size * .5 - (top + chin) / 2 * h), w, h)
    }
    if (o.dark) { g.fillStyle = 'rgba(3,8,20,.55)'; g.fillRect(0, 0, size, size) }
    g.restore()
    if (o.line !== null) {
      const t = o.thick || 1.8
      g.save(); g.translate(t / 2, t / 2); corners(g, size - t, size - t, cut); g.lineWidth = t; g.strokeStyle = o.line || (o.foe ? '#ff5a50' : '#d6f4ff'); g.stroke(); g.restore()
    }
  }
  paint(null)
  cutout(fig).then(paint, () => {})
  return c
}

// A figure in the light of a projector, `high` units tall. `ghost`: only a projection of blue light;
// `foe`: on the red stage.
export function figure(fig, high, o = {}) {
  const e = el('figure' + (o.ghost ? ' ghost' : ''))
  e.style.height = high + 'px'; e.style.width = high * .7045 + 'px'
  cutout(fig).then(art => {
    const k = sharp(), c = canvas(high * k * art.width / art.height, high * k), g = c.getContext('2d')
    g.imageSmoothingQuality = 'high'
    g.drawImage(art, 0, 0, c.width, c.height)
    if (o.ghost) haunt(g, c)
    dissolve(g, c, o.foe)
    e.appendChild(c)
    e.classList.add('there')
  }, () => {})
  return e
}
// The colours go, light in lines stays.
function haunt(g, c) {
  g.save()
  g.globalCompositeOperation = 'color'; g.fillStyle = '#7cc2ff'; cover(g, c)
  g.globalCompositeOperation = 'soft-light'; g.fillStyle = 'rgba(225,245,255,.95)'; cover(g, c)
  g.globalCompositeOperation = 'screen'; g.fillStyle = 'rgba(70,130,190,.35)'; cover(g, c)
  g.globalCompositeOperation = 'source-atop'
  const step = Math.max(3, Math.round(c.height / 130))
  g.fillStyle = 'rgba(6,40,90,.26)'
  for (let y = 0; y < c.height; y += step) g.fillRect(0, y, c.width, step * .45)
  g.restore()
}
// "color" and "soft-light" would paint beside the figure too.
function cover(g, c) {
  const own = canvas(c.width, c.height), h = own.getContext('2d')
  h.drawImage(c, 0, 0); h.globalCompositeOperation = 'source-in'; h.fillStyle = g.fillStyle; h.fillRect(0, 0, c.width, c.height)
  g.drawImage(own, 0, 0)
}
// Where the picture ends the figure turns into light and comes apart in dots, as on the TV: at the sides
// in tongues that lean upwards (stage_hero.gdshader), softly above the head, and below in the light.
function dissolve(g, c, foe) {
  const w = c.width, h = c.height, step = h / 74, foot = h * .77, side = w * .10, lamp = foe ? '255,72,60' : '70,185,255'
  g.save(); g.globalCompositeOperation = 'source-atop'
  for (const [x0, y0, x1, y1] of [[0, 0, side * 1.3, 0], [w, 0, w - side * 1.3, 0], [0, 0, 0, h * .08], [0, h, 0, h * .80]]) {
    const light = g.createLinearGradient(x0, y0, x1, y1)
    light.addColorStop(0, `rgba(${lamp},.78)`); light.addColorStop(1, `rgba(${lamp},0)`)
    g.fillStyle = light; g.fillRect(0, 0, w, h)
  }
  g.globalCompositeOperation = 'destination-out'; g.fillStyle = '#000'
  for (let y = 0, row = 0; y < h + step; y += step * .87, row++)
    for (let x = (row % 2) * step / 2; x < w + step; x += step) {
      const near = Math.min(x, w - x), lean = y / h + near / w * 1.3
      const tongue = (.25 + .24 * Math.sin(lean * 19 + 1.1) + .16 * Math.sin(lean * 43 + 4) + .10 * Math.sin(lean * 97 + 2)) * w * .085
      const t = Math.max((y - foot) / (h - foot), 1 - (near - tongue) / side, 1 - y / (h * .055)), r = step * .74 * Math.min(1, t * 1.1)
      if (r > .3) { g.beginPath(); g.arc(x, y, r, 0, 7); g.fill() }
    }
  const fade = g.createLinearGradient(0, h * .84, 0, h)
  fade.addColorStop(0, 'rgba(0,0,0,0)'); fade.addColorStop(1, 'rgba(0,0,0,1)')
  g.fillStyle = fade; g.fillRect(0, h * .84, w, h * .16)
  g.restore()
}

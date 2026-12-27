// Drawing kit of the phone: glass panes with cut corners and printed dots, slanted lettering,
// symbols and cells, in the look of the game on the TV.
export const HOT = {move: '#8ee83c', attack: '#ff5b45', heroic: '#ffce3d', wild: '#6db4ff', special: '#c58bff'}
export const DEEP = {move: '#127a3c', attack: '#b3122a', heroic: '#d97a12', wild: '#1d4fb8', special: '#6a35c8'}
export const TONE = {...HOT, heroic: '#ffb01f'}
export const WORDS = {move: 'BEWEGUNG', attack: 'ANGRIFF', heroic: 'HELDENTAT', wild: 'JOKER', special: 'SPEZIAL'}
export const LIGHT = '#a5e8ff', LINE = '#3d749f', PAPER = '#f4fbff', SOFT = '#a9d4ee', GOLD = '#ffd05a', MUTED = '#7f9cbb', PINK = '#ffb3ab', INK = '#071022'
export const RED_KEY = {tone: '#ff3b36', from: [.5, 1.1], strong: .95, print: .30, line: '#ff7d74', light: '#ffd6d1', top: '#8d1722', fill: '#5c0c18', solid: .96}
export const GREEN_KEY = {tone: '#46e08a', from: [.5, 1.1], strong: .55, print: .35, line: '#6fe9a5', light: '#d5ffe6', top: '#0e5a3a', fill: '#07301f', solid: .95}
export const VIOLET_KEY = {tone: '#b06bff', from: [.5, 1.1], strong: .75, print: .35, line: '#b58cff', light: '#eedcff', top: '#3f2170', fill: '#210e42', solid: .95}
export const GOLD_KEY = {tone: '#ffe08a', from: [.5, 1.2], strong: .9, print: .25, line: '#ffe9ae', light: '#ffffff', top: '#ffc93f', fill: '#e79a17', solid: 1, ink: INK}

export const $ = id => document.getElementById(id)
export const media = key => '/media/' + key
export const sharp = () => Math.min(3, Math.max(2, devicePixelRatio || 1))

export function el(cls, parent, html) {
  const e = document.createElement('div')
  if (cls) e.className = cls
  if (html !== undefined) e.innerHTML = html
  if (parent) parent.appendChild(e)
  return e
}
export function place(e, x, y, w, h) {
  e.style.left = x + 'px'; e.style.top = y + 'px'
  if (w !== undefined) e.style.width = w + 'px'
  if (h !== undefined) e.style.height = h + 'px'
  return e
}
// Words come from the game, but they are still only words.
export const safe = words => String(words ?? '').replace(/[&<>"]/g, c => ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;'})[c])
// Names break where a syllable may end only if there is no other way.
export const bold = words => safe(words).replace(/\d+ [A-ZÄÖÜ][\wäöüß-]*/g, '<b>$&</b>')

export function text(parent, cls, html, css) {
  const e = el(cls, parent, html)
  e.style.cssText = 'position:absolute;' + css
  return e
}
export const read = (parent, x, y, w, words, size = 15.5, color = PAPER) =>
  text(parent, 'read', bold(words), `left:${x}px;top:${y}px;width:${w}px;font-size:${size}px;line-height:1.38;color:${color}`)
export function bar(parent, x, y, color = GOLD) {
  return text(parent, '', '', `left:${x}px;top:${y}px;width:46px;height:4px;background:${color};clip-path:polygon(2px 0,100% 0,44px 100%,0 100%)`)
}
// How wide slanted words are, before they stand anywhere. Pictures between them count as well.
const ruler = document.createElement('canvas').getContext('2d')
export function widthOf(html, size) {
  let more = 0
  const words = String(html).replace(/<[^>]*>/g, tag => { more += +(/ width="(\d+)/.exec(tag)?.[1] || 0); return '' }).replace(/&nbsp;/g, ' ').replace(/&amp;/g, '&').replace(/&lt;|&gt;|&quot;/g, '"')
  ruler.font = `700 ${size}px Comic, sans-serif`
  return ruler.measureText(words.toUpperCase()).width * 1.01 + size * .24 + more
}
// Smaller until the words fit into `room`.
export function fit(e, size, room, least = 9) {
  const wide = widthOf(e.innerHTML, size)
  e.style.fontSize = (wide > room ? Math.max(least, size * room / wide) : size) + 'px'
  return e
}

const uri = svg => `url("data:image/svg+xml,${encodeURIComponent(svg)}")`

// A pane with cut corners: top left, top right, bottom right, bottom left.
export function outline(w, h, c, i = 0) {
  const [a, b, d, e] = c.map(v => Math.max(0, v - i * .42))
  return `M${a + i} ${i}H${w - b - i}L${w - i} ${b + i}V${h - d - i}L${w - d - i} ${h - i}H${e + i}L${i} ${h - e - i}V${a + i}Z`
}

const PANES = new Map()
let serial = 0
// `light` marks the two corners that shine, `tone` a colour that comes in from `from` with printed dots.
function pane(w, h, o) {
  const name = w + 'x' + h + JSON.stringify(o)
  if (!PANES.has(name)) PANES.set(name, drawPane(w, h, o))
  return PANES.get(name)
}
function drawPane(w, h, o) {
  const c = o.cut || [12, 0, 12, 0], id = 'p' + serial++
  const line = o.line || LINE, light = o.light || LIGHT, solid = o.solid ?? .9
  const from = o.from || [0, 1], reach = o.reach || .95, r = o.arm || Math.min(34, w * .24)
  const bright = []
  if (o.light !== null) {
    if (c[0]) bright.push(`M${.8} ${c[0] + .6 + r * .5}V${c[0] + .5}L${c[0] + .5} .8H${c[0] + r}`)
    if (c[2]) bright.push(`M${w - .8} ${h - c[2] - .6 - r * .5}V${h - c[2] - .5}L${w - c[2] - .5} ${h - .8}H${w - c[2] - r}`)
    if (c[1]) bright.push(`M${w - c[1] - r} .8H${w - c[1] - .5}L${w - .8} ${c[1] + .5}V${c[1] + r * .5}`)
    if (c[3]) bright.push(`M${c[3] + r} ${h - .8}H${c[3] + .5}L.8 ${h - c[3] - .5}V${h - c[3] - r * .5}`)
  }
  let tone = ''
  if (o.tone) {
    let dots = ''
    const step = o.step || 6.2, far = Math.hypot(w, h) * reach
    for (let y = 0, row = 0; y < h + step; y += step * .87, row++)
      for (let x = (row % 2) * step / 2; x < w + step; x += step) {
        const d = Math.hypot(x - from[0] * w, y - from[1] * h) / far
        const rad = step * .47 * Math.max(0, 1 - d * 1.18)
        if (rad > .28) dots += `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="${rad.toFixed(2)}"/>`
      }
    const strong = o.strong ?? .52
    tone = `<radialGradient id="g${id}" gradientUnits="userSpaceOnUse" cx="${from[0] * w}" cy="${from[1] * h}" r="${far}">
      <stop offset="0" stop-color="${o.tone}" stop-opacity="${strong}"/><stop offset=".55" stop-color="${o.tone}" stop-opacity="${strong * .28}"/><stop offset="1" stop-color="${o.tone}" stop-opacity="0"/></radialGradient>
      <g clip-path="url(#c${id})"><rect width="${w}" height="${h}" fill="url(#g${id})"/><g fill="${o.tone}" opacity="${o.print ?? .40}">${dots}</g></g>`
  }
  return uri(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">
    <clipPath id="c${id}"><path d="${outline(w, h, c)}"/></clipPath>
    <linearGradient id="f${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${o.top || '#10253f'}"/><stop offset="1" stop-color="${o.fill || '#050d1c'}"/></linearGradient>
    <path d="${outline(w, h, c)}" fill="url(#f${id})" fill-opacity="${solid}"/>${tone}
    <path d="${outline(w, h, c, .6)}" fill="none" stroke="${line}" stroke-opacity="${o.edge ?? .62}" stroke-width="1.2"/>
    <path d="${bright.join('')}" fill="none" stroke="${light}" stroke-width="1.7" stroke-opacity="${o.shine ?? .95}" stroke-linejoin="miter"/></svg>`)
}
export function glass(e, w, h, o = {}) {
  const {ink, ...look} = o
  e.style.backgroundImage = pane(w, h, look)
  e.style.backgroundSize = '100% 100%'
  return e
}
export const frame = (w, h, cut, line, thick = 1.8) =>
  uri(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}"><path d="${outline(w, h, cut, thick / 2)}" fill="none" stroke="${line}" stroke-width="${thick}"/></svg>`)

// `count` slanted cells, as in the selection and the gallery; `spent` of them are empty.
export function cells(count, kind, o = {}) {
  const w = o.w || 13, h = o.h || 9, gap = o.gap || 3, lean = h * .3, all = Math.max(1, count * (w + gap) - gap + lean), id = 'a' + serial++
  let s = ''
  for (let i = 0; i < count; i++) {
    const x = i * (w + gap), gone = i >= count - (o.spent || 0)
    s += `<path d="M${x + lean} 0H${x + w + lean}L${x + w} ${h}H${x}Z" fill="${gone ? '#1b2c44' : `url(#${id})`}" stroke="${gone ? '#456' : HOT[kind]}" stroke-width=".7" stroke-opacity=".9"/>`
  }
  return `<svg class="cells" width="${all}" height="${h}" viewBox="0 0 ${all} ${h}"><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset=".1" stop-color="${HOT[kind]}"/><stop offset="1" stop-color="${DEEP[kind]}"/></linearGradient>${s}</svg>`
}

const ICONS = {
  menu: '<path d="M4 6.5h16M4 12h16M4 17.5h16"/>',
  close: '<path d="m6 6 12 12M18 6 6 18"/>',
  back: '<path d="M9 5 4 10l5 5M4.5 10H14a5.5 5.5 0 0 1 0 11h-3"/>',
  left: '<path d="m14 5-7 7 7 7"/>',
  table: '<ellipse cx="12" cy="13" rx="9.5" ry="6"/><path d="M8 11.5h3M13.5 11.5h3M6.5 14.5H10M14 14.5h3.5"/>',
  cards: '<path d="M4 8.5 10 7l3 12-6 1.5zM11 6.5h7v13h-4"/>',
  tv: '<rect x="3" y="5" width="18" height="12" rx="1"/><path d="M8 20.5h8M12 17v3.500"/>',
  up: '<path d="m5 14 7-7 7 7"/>', star: '<path d="m12 3.5 2.6 5.6 6.1.7-4.5 4.2 1.2 6-5.400-3-5.400 3 1.200-6-4.500-4.200 6.100-.700z"/>',
  search: '<circle cx="10.5" cy="10.5" r="6"/><path d="m15 15 5.5 5.5"/>', dice: '<rect x="4" y="4" width="16" height="16"/><path d="M8.5 8.500h.1M15.500 8.500h.1M12 12h.1M8.500 15.500h.1M15.500 15.500h.1" stroke-width="2.6"/>',
  face: '<circle cx="12" cy="12" r="9"/><path d="M8.5 9.500h.1M15.500 9.500h.1" stroke-width="2.4"/><path d="M7.500 14c1.200 2.200 2.700 3 4.500 3s3.300-.800 4.500-3"/>',
  bot: '<rect x="4.5" y="8" width="15" height="11"/><path d="M12 8V4M9.500 16h5"/><path d="M9 13h.1M15 13h.1" stroke-width="2.6"/>',
  book: '<path d="M5 4h11l3 3v13H5zM8.500 9h7M8.500 12.500h7M8.500 16H13"/>', save: '<path d="M4 4h13l3 3v13H4zM8 4v5h7V4M8 20v-6h8v6"/>',
  door: '<path d="M14 4H5v16h9M10 12h10M16.500 8l4 4-4 4"/>', again: '<path d="M19 8a8 8 0 1 0 1.200 6M19.500 3.500V8.500h-5"/>', check: '<path d="m5 12.5 5 5 9.500-11"/>',
  share: '<path d="M12 15V3.500M8 7l4-4 4 4M7 10.500H5V21h14V10.500h-2"/>', plus: '<rect x="4" y="4" width="16" height="16"/><path d="M12 8v8M8 12h8"/>',
  more: '<path d="M12 6v12M6 12h12"/>', less: '<path d="M6 12h12"/>',
  phone: '<rect x="3" y="6.5" width="13" height="11" rx="1.500"/><path d="M6 10.500v3M19.500 5v6M16.500 8h6"/>', lock: '<rect x="5" y="10.5" width="14" height="10"/><path d="M8 10.500V7.500a4 4 0 0 1 8 0v3"/>'
}
export const icon = (name, size = 22, width = 1.9) =>
  `<svg class="icon" width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="${width}" stroke-linecap="square" stroke-linejoin="miter">${ICONS[name]}</svg>`

// A picture that stands for a symbol or a piece.
export const pic = (name, size) => `<img class="pic" src="${media(name)}" width="${size}" height="${size}" alt="" draggable="false">`

// Three soft arrows upwards.
export function upwards(parent, x, y, color = GOLD, size = 30) {
  const e = text(parent, 'upwards', '', `left:${x - size / 2}px;top:${y - size}px;color:${color}`)
  for (let i = 0; i < 3; i++) text(e, '', icon('up', size, 2.6), `left:0;top:${size - i * size * .42}px;--n:${i};filter:drop-shadow(0 0 6px ${color})`)
  return e
}

// A key of glass with a word. `o` as for glass(), also {icon, size, ink, sub}.
export function key(parent, x, y, w, h, word, o = {}) {
  const {icon: sign, size = 18, sub, ...look} = o
  const e = place(el('key', parent), x, y, w, h)
  glass(e, w, h, {cut: [10, 0, 10, 0], ...look})
  const ink = o.ink || PAPER
  const row = text(e, 't' + (o.ink ? '' : ' shade'), (sign ? icon(sign, size, 2.2) : '') + (word ? `<span>${word}</span>` : ''),
    `inset:0;display:flex;justify-content:center;align-items:center;gap:7px;font-size:${size}px;color:${ink};padding-top:1px${sub ? ';padding-bottom:13px' : ''}`)
  if (word) row.style.fontSize = Math.min(size, size * (w - (sign ? size + 24 : 14)) / widthOf(word, size)) + 'px'
  if (sub) text(e, 't', sub, `left:0;right:0;bottom:6px;text-align:center;font-size:11.5px;color:${o.ink || SOFT}`)
  return e
}

// The matrix that brings a w x h box onto four corners (top left, top right, bottom right, bottom left).
export function onto(w, h, [p0, p1, p2, p3]) {
  const dx1 = p1.x - p2.x, dx2 = p3.x - p2.x, sx = p0.x - p1.x + p2.x - p3.x
  const dy1 = p1.y - p2.y, dy2 = p3.y - p2.y, sy = p0.y - p1.y + p2.y - p3.y
  const den = dx1 * dy2 - dx2 * dy1
  const g = (sx * dy2 - dx2 * sy) / den, k = (dx1 * sy - sx * dy1) / den
  const a = p1.x - p0.x + g * p1.x, b = p3.x - p0.x + k * p3.x, d = p1.y - p0.y + g * p1.y, e = p3.y - p0.y + k * p3.y
  return `matrix3d(${a / w},${d / w},0,${g / w},${b / h},${e / h},0,${k / h},0,0,1,0,${p0.x},${p0.y},0,1)`
}

// A canvas as large as the page, sharp on this screen.
export function sheetOf(id, W, H) {
  const c = $(id), k = sharp(), w = Math.round(W * k), h = Math.round(H * k)
  if (c.width !== w || c.height !== h) { c.width = w; c.height = h }
  const g = c.getContext('2d')
  g.setTransform(k, 0, 0, k, 0, 0)
  g.clearRect(0, 0, W, H)
  return [g, k]
}

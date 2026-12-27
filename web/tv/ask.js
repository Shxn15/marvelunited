// A question as pictures instead of buttons with text: faces, cards or tokens, large, side by side. The
// same movements as with the hand: a tap looks (the TV shows who is meant), pulling one up chooses it.
// Answers that are only words are keys.
import {$, GOLD, GOLD_KEY, SOFT, el, place, text, glass, key, pic, media, safe, fit, upwards} from './kit.js'
import {P, buzz, onLayout} from './screen.js'
import {grab, scroller} from './touch.js'
import {cutout, picture} from './figure.js'

const root = $('page'), WIDE = 172, HIGH = 244, READY = 78
// {look(k), choose(k), up(on): one of them is on its way}
export const hands = {}
let shown = null, told = '', raised = null

onLayout(() => { if (shown) { const ask = shown; told = ''; showAsk(ask) } })

export function hideAsk() {
  if (!shown) return
  shown = null
  told = ''
  raised = null
  root.classList.remove('on')
}

// The game did not take the answer: everything is as before.
export const again = () => { told = '' }

export function showAsk(ask) {
  const now = JSON.stringify([ask, P.W, P.H])
  shown = ask
  if (now === told) return
  told = now
  raised = null
  root.replaceChildren()
  root.classList.add('on')
  const n = ask.cards.length, plain = ask.plain
  if (n) n > 5 ? longRow(ask.cards, plain.length > 0) : fan(ask.cards, plain.length > 0)
  if (!plain.length) return
  if (!n && plain.some(p => p.note)) return panes(plain)
  // Below a long row the middle belongs to the key that takes one of it.
  const w = Math.min(210, ((n > 5 ? P.W / 2 - 100 - P.M : P.W - 40)) / plain.length - 12), h = n ? 40 : 58, all = plain.length * (w + 12) - 12, y = n ? P.H - 52 : P.H / 2 - 20, x = n > 5 ? P.M : P.W / 2 - all / 2
  plain.forEach((p, i) => pick(key(root, x + i * (w + 12), y, w, h, safe(p.name), {size: n ? 18 : 22, cut: [12, 0, 12, 0]}), p.k))
}
const pick = (e, k) => grab(e, {tap: () => { buzz('tap'); hands.choose?.(k) }, down: () => e.classList.add('down'), up: () => e.classList.remove('down')})

// Two or three things that need a sentence each.
function panes(plain) {
  const n = plain.length, w = Math.min(230, (P.W - 60) / n - 12), h = 150, all = n * (w + 12) - 12
  plain.forEach((p, i) => {
    const e = place(el('key', root), P.W / 2 - all / 2 + i * (w + 12), P.H / 2 - 60, w, h)
    glass(e, w, h, {cut: [16, 0, 16, 0], solid: .92})
    fit(text(e, 't shade', safe(p.name), `left:0;right:0;top:${p.note ? 26 : 58}px;text-align:center`), 25, w - 20)
    if (p.note) text(e, 'read', safe(p.note), `left:14px;right:14px;top:62px;text-align:center;font-size:14.5px;line-height:1.35;color:${SOFT}`)
    pick(e, p.k)
  })
}

// `free`: so much of it is in sight, the rest lies below the next one.
function face(card, w, h, free = w) {
  const e = el('card choice')
  e.style.width = w + 'px'; e.style.height = h + 'px'
  if (card.small && w < 140) {
    // Many of them: the small pictures are there at once.
    e.classList.add(card.foe ? 'foe' : 'hero', 'small')
    e.style.backgroundImage = `url(${media(card.small)})`
  } else if (card.fig) {
    const c = document.createElement('canvas'), k = Math.min(3, devicePixelRatio || 1)
    c.width = w * k; c.height = h * k
    e.classList.add(card.foe ? 'foe' : 'hero')
    e.appendChild(c)
    cutout(card.fig).then(art => {
      const g = c.getContext('2d'), s = Math.max(c.width * 1.06 / art.width, c.height * .92 / art.height)
      g.imageSmoothingQuality = 'high'
      g.drawImage(art, (c.width - art.width * s) / 2, c.height * .05, art.width * s, art.height * s)
    }, () => {})
  } else if (/^[co]-/.test(card.pic)) {
    picture(card.pic).then(() => { e.style.backgroundImage = `url(${media(card.pic)})` }, () => {})
    if (card.pic[0] === 'c') return e
  } else if (card.pic.startsWith('t-')) e.style.backgroundImage = `url(${media(card.pic)})`
  else e.insertAdjacentHTML('beforeend', `<div class="sign">${pic(card.pic, w * .56)}</div>`)
  el('foot', e)
  fit(text(e, 't shade', safe(card.name), `left:0;width:${free}px;bottom:${card.note ? 30 : 15}px;text-align:center`), 25, free - 26)
  if (card.note) fit(text(e, 't shade', safe(card.note), `left:0;width:${free}px;bottom:12px;text-align:center;color:${SOFT}`), 15, free - 26)
  if (card.life !== undefined) text(e, 't shade', `<img src="${media('life')}" width="18" height="18" style="vertical-align:-3px"> ${card.life}`, 'right:10px;top:9px;font-size:18px')
  return e
}

function fan(cards, low) {
  const n = cards.length, step = Math.min(158, (P.W - 2 * P.M - WIDE) / Math.max(1, n - 1)), all = [], y0 = P.H - 272 - (low ? 34 : 0)
  const lay = () => all.forEach((own, i) => {
    const d = i - (n - 1) / 2, up = own.held ? own.dy : own === raised ? -30 : 0
    const x = P.W / 2 - WIDE / 2 + d * step + (own.held ? own.dx : 0), y = y0 + d * d * 5 + up
    own.e.style.transform = `translate(${x}px,${y}px) rotate(${d * 3.6 * (up ? .5 : 1)}deg) scale(${up ? 1.03 : .97})`
    own.e.style.zIndex = up ? 9 : i
    own.e.classList.toggle('back', all.some(o => o.held || o === raised) && !own.held && own !== raised)
  })
  const look = own => { raised = own; hands.look?.(own ? own.card.k : ''); lay() }
  cards.forEach((card, i) => {
    const own = {card, e: face(card, WIDE, HIGH, i < n - 1 ? Math.min(WIDE, step) : WIDE), dx: 0, dy: 0, held: false}
    root.appendChild(own.e)
    all.push(own)
    const end = () => { own.held = false; own.e.classList.remove('held', 'ready'); hands.up?.(false); lay() }
    grab(own.e, {
      tap: () => { buzz('tick'); look(raised === own ? null : own) },
      start: () => { own.held = true; own.from = raised === own ? -30 : 0; if (raised !== own) look(own); own.e.classList.add('held') },
      move: f => {
        if (!own.held) return
        own.dx = f.dx * .35; own.dy = Math.min(24, f.dy) + own.from
        const ready = -own.dy > READY
        if (ready !== !!own.ready) { own.ready = ready; own.e.classList.toggle('ready', ready); if (ready) buzz('ready') }
        hands.up?.(-own.dy > 24)
        lay()
      },
      end: f => {
        if (own.ready || (f.vy < -.55 && -own.dy > READY * .45)) {
          buzz('done')
          own.e.classList.add('flies'); own.e.classList.remove('held')
          own.e.style.transform = `translate(${P.W / 2 - WIDE / 2}px,${-HIGH - 80}px) scale(1.12)`
          hands.up?.(false)
          hands.choose?.(card.k)
        } else { own.ready = false; look(null); end() }
      },
      cancel: end
    })
  })
  lay()
  if (!low) upwards(root, P.W / 2, y0 - 16, GOLD, 24)
}

// Many to choose from: smaller, side by side, the row runs to the side. A tap marks, a key takes.
function longRow(cards, low) {
  const w = 118, h = 168, view = place(el('view', root), 0, P.H / 2 - 100, P.W, h + 40), inner = el('inner row', view)
  inner.style.width = cards.length * (w + 10) + 2 * P.M + 'px'; inner.style.height = h + 40 + 'px'
  const run = scroller(view, inner, {across: true})
  const go = key(root, low ? P.W - P.M - 180 : P.W / 2 - 90, low ? P.H - 54 : P.H - 58, 180, 44, 'NEHMEN', {...GOLD_KEY, size: 24})
  go.classList.add('gone')
  cards.forEach((card, i) => {
    const e = face(card, w, h)
    e.style.transform = `translate(${P.M + i * (w + 10)}px,16px)`
    inner.appendChild(e)
    grab(e, run.hand({tap: () => {
      buzz('tick')
      for (const other of inner.children) other.classList.toggle('ready', other === e)
      raised = card
      hands.look?.(card.k)
      go.classList.remove('gone')
    }}))
  })
  grab(go, {tap: () => { if (raised) { buzz('done'); hands.choose?.(raised.k) } }})
}

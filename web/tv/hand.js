// The cards in the hand. Up: large, to choose from. Low: only their upper edges at the foot of the
// page, one tap brings them up to read. A card is pulled up to play it; half way it looks in on the TV.
import {$, el, media} from './kit.js'
import {P, buzz, onLayout} from './screen.js'
import {grab} from './touch.js'
import {picture} from './figure.js'

const root = $('hand'), WIDE = 172, HIGH = 244
// So far a card has to come up to be played, and to look in on the TV.
const READY = 78, PEEK = 22
let cards = [], mode = 'off', red = false, light = null, raised = null
// {lift(card, part), play(card), read(card), closed(), low()}
export const hands = {}

onLayout(() => lay())

// `list`: the cards of the state. `o`: {mode: up|low|off, red}
export function setHand(list, o) {
  const was = mode
  mode = o.mode
  if (red !== !!o.red) { red = !!o.red; root.classList.toggle('red', red) }
  const left = [...cards], fresh = []
  for (const card of list || []) {
    let i = left.findIndex(c => c.card.id === card.id && c.card.img === card.img)
    if (i >= 0) { const own = left.splice(i, 1)[0]; own.card = card; fresh.push(own) } else fresh.push(make(card, cards.length > 0 && was !== 'off'))
  }
  for (const own of left) leave(own)
  cards = fresh
  if (raised && !cards.includes(raised)) raised = null
  cards.forEach(own => own.e.classList.toggle('dead', mode === 'up' && !own.card.k && !!o.choosing))
  lay()
}

function make(card, dealt) {
  const e = el('card', root), own = {card, e, dx: 0, dy: 0, held: false}
  picture(card.img).then(() => { e.style.backgroundImage = `url(${media(card.img)})` }, () => {})
  e.style.transform = dealt ? `translate(${P.W + 40}px,${P.H * .2}px) rotate(18deg)` : `translate(${P.W / 2 - WIDE / 2}px,${P.H + 40}px)`
  e.getBoundingClientRect()
  grab(e, {
    tap: () => tapped(own),
    hold: () => { if (mode === 'up') { drop(own); hands.read?.(own.card) } else hands.low?.() }, drop: () => hands.closed?.(),
    start: f => { if (mode === 'up') { if (raised && raised !== own) lower(); own.held = true; own.from = raised === own ? -RAISE : 0; e.classList.add('held') } else hands.low?.() },
    move: f => { if (own.held) pull(own, f) },
    end: f => { if (own.held) release(own, f) },
    cancel: () => drop(own)
  })
  return own
}

// A card that is gone: played ones fly up to the TV, others down into the deck.
function leave(own) {
  own.gone = true
  if (own.held || own.part) shine(null, 0)
  own.e.classList.add('gone')
  own.e.classList.remove('held', 'ready')
  if (!own.flown) own.e.style.transform = `translate(${own.x ?? P.W / 2}px,${P.H + 60}px) scale(.7)`
  setTimeout(() => own.e.remove(), 460)
}

// ---- looking: a tap raises a card, another one lowers it
const RAISE = 40
function tapped(own) {
  if (mode !== 'up') return hands.low?.()
  if (raised === own) return lower()
  lower(true)
  raised = own
  buzz('tick')
  lay()
  hands.lift?.(own.card, .55)
}
export function lower(quiet) {
  if (!raised) return
  raised = null
  if (!quiet) { hands.lift?.(null, 0); lay() }
}

// ---- pulling
function pull(own, f) {
  own.dx = f.dx * .35; own.dy = Math.min(26, f.dy) + own.from
  const up = -own.dy, ready = up > READY && !!own.card.k
  if (ready !== !!own.ready) { own.ready = ready; own.e.classList.toggle('ready', ready); if (ready) buzz('ready') }
  const part = Math.max(0, Math.min(1, (up - PEEK) / (READY - PEEK))), step = own.card.k ? Math.round(part * 12) / 12 : 0
  if (step !== own.part) { own.part = step; hands.lift?.(step > 0 ? own.card : null, ready ? 1 : Math.min(step, .95)) }
  shine(own, part)
  lay()
}
function release(own, f) {
  const flick = f.vy < -.55 && -own.dy > READY * .45 && !!own.card.k
  if (own.ready || flick) {
    buzz('done')
    own.flown = true; own.held = false; own.part = 0
    shine(null, 0)
    own.e.classList.remove('held', 'ready')
    own.e.classList.add('flies')
    own.e.style.transform = `translate(${P.W / 2 - WIDE / 2}px,${-HIGH - 90}px) scale(1.16)`
    if (flick && !own.ready) hands.lift?.(own.card, 1)
    raised = null
    hands.play?.(own.card)
    // If the game says no, it comes back.
    own.back = setTimeout(() => { if (!own.gone) { own.flown = false; own.e.classList.remove('flies'); drop(own) } }, 900)
  } else drop(own)
}
export function refuse() {
  for (const own of cards) if (own.flown) { clearTimeout(own.back); own.flown = false; own.e.classList.remove('flies'); drop(own) }
}
function drop(own) {
  const told = own.part > 0 || raised === own
  own.held = own.ready = false; own.dx = own.dy = own.part = 0
  own.e.classList.remove('held', 'ready')
  if (raised === own) raised = null
  shine(null, 0)
  if (told) hands.lift?.(null, 0)
  lay()
}

// Light towards the TV above the card that comes up.
function shine(own, part) {
  if (!light) light = el('beam', root, '<i></i><i></i><i></i>')
  light.style.opacity = part
  if (own) light.style.left = P.W / 2 - WIDE / 2 + (own.mid || 0) + own.dx + WIDE / 2 - 180 + 'px'
}

function lay() {
  const n = cards.length, active = cards.find(c => c.held) || raised, lifted = cards.find(c => c.held && c.part > 0)
  const step = mode === 'up' ? Math.min(158, (P.W - 2 * P.M - 40 - WIDE) / Math.max(1, n - 1)) : 62
  cards.forEach((own, i) => {
    if (own.flown) return
    const d = i - (n - 1) / 2, bow = Math.abs(d) * Math.abs(d)
    let x, y, a, k, z = i
    if (mode === 'up') { x = d * step; y = P.H - 262 + bow * 5; a = d * 3.6; k = 1 } else { x = d * step; y = mode === 'low' ? P.H - 36 + bow * 2 : P.H + 46; a = d * 2.6; k = .72 }
    own.mid = x
    if (own.held) { x += own.dx; y += own.dy; a *= Math.max(0, 1 + own.dy / 90); k = 1.03; z = 20 } else if (own === raised) { y -= RAISE; a *= .5; k = 1.03; z = 20 } else if (lifted) { y += 70 * lifted.part; k = 1 - .05 * lifted.part }
    own.x = P.W / 2 - WIDE / 2 + x
    own.e.style.zIndex = z
    own.e.style.transform = `translate(${own.x}px,${y}px) rotate(${a}deg) scale(${k})`
    own.e.classList.toggle('back', !!active && active !== own && (!!lifted || !!raised))
  })
}

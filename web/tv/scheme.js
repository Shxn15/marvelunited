// The cards of the villain on the phone of whoever leads him: his Master Plans, and beside them his
// Super Villain cards of which one may go along. Only this phone ever gets them. The same page shows
// a hero his own Super Hero card, and before the match the four cards the villain chooses three from.
import {$, GOLD, GOLD_KEY, RED_KEY, SOFT, PINK, el, place, text, key, media, safe, fit, read} from './kit.js'
import {P, buzz, onLayout} from './screen.js'
import {grab} from './touch.js'
import {picture} from './figure.js'

const root = $('page')
let shown = null, told = '', plan = -1, card = '', asked = '', lifted = '', act = () => {}

onLayout(() => { if (shown) { const s = shown; told = ''; showScheme(s, act) } })

export function hideScheme() {
  if (!shown) return
  shown = null
  told = asked = ''
  root.classList.remove('on')
}
export const showing = () => !!shown
// The game did not take the answer: everything is as before.
export const again = () => { told = '' }

const way = (p, c) => shown.ways?.[`${shown.wants ? p : -1}|${c}`]

export function showScheme(s, does) {
  act = does
  shown = s
  if (s.n !== asked) {
    asked = s.n
    card = ''
    plan = s.plans.findIndex((p, i) => way(i, ''))
  }
  const now = JSON.stringify([s, plan, card, lifted, P.W, P.H])
  if (now === told) return
  told = now
  root.dataset.now = ''
  root.replaceChildren()
  root.classList.add('on')
  if (s.head) {
    fit(text(root, 't shade', safe(s.title), 'left:50%;transform:translateX(-50%);top:14px'), 32, P.W - 2 * P.M)
    fit(text(root, 't shade', safe(s.words), `left:50%;transform:translateX(-50%);top:50px;color:${GOLD}`), 16, P.W - 2 * P.M)
  }
  if (s.veil && lifted !== s.n) return veil(s)
  draw(s)
}
const refresh = () => { told = ''; showScheme(shown, act) }

function veil(s) {
  fit(text(root, 't shade', 'WEGSCHAUEN!', `left:50%;transform:translateX(-50%);top:${P.H * .34}px`), 56, P.W - 2 * P.M)
  fit(text(root, 't shade', 'NUR DER SCHURKE SIEHT JETZT AUF DAS HANDY', `left:50%;transform:translateX(-50%);top:${P.H * .34 + 62}px;color:${PINK}`), 17, P.W - 2 * P.M)
  grab(key(root, P.W / 2 - 115, P.H * .68, 230, 52, 'KARTEN ZEIGEN', {...GOLD_KEY, size: 26}), {tap: () => { buzz('tap'); lifted = s.n; refresh() }})
}

function face(art, x, y, w, h, on, open, tap) {
  const e = el('card print' + (on ? ' ready' : '') + (open ? '' : ' shut'), root)
  e.style.cssText += `width:${w}px;height:${h}px;transform:translate(${x}px,${y}px)`
  picture(art).then(() => { e.style.backgroundImage = `url(${media(art)})` }, () => {})
  if (tap) grab(e, {tap})
  return e
}

function draw(s) {
  const plans = s.plans.length, cards = s.cards.length, y = s.head ? 80 : 66
  const high = plans ? (plans > 2 ? 214 : 244) : 250, wide = Math.round(high * .702)
  plans && s.plans.forEach((p, i) => {
    const open = s.free || !!way(i, '')
    face(p.pic, P.M + i * (wide + 9), y, wide, high, !s.free && i === plan, open, open && !s.free ? () => {
      buzz('tick')
      plan = i
      if (card && !way(i, card)) card = ''
      refresh()
    } : null)
  })
  const left = P.M + (plans ? plans * (wide + 9) + 20 : 0), room = P.W - P.M - left
  if (cards) extra(s, left, room, y, plans > 0)
  if (s.left !== undefined && plans) text(root, 't shade', `NOCH ${s.left} IM STAPEL`, `left:${P.M}px;top:${y + high + 14}px;font-size:15px;color:${PINK}`)
  const right = (w, word, look, back) => { const e = key(root, P.W - P.M - w, P.H - 62, w, 50, word, look); if (back) grab(e, {tap: () => { buzz('tap'); back() }}); else e.classList.add('faint') }
  if (s.close) right(150, 'ZURÜCK', {size: 22}, s.close)
  else if (s.next !== undefined) { if (s.next) right(190, 'SPIELEN', {...GOLD_KEY, size: 28}, () => act(s.next)) }
  else if (!s.free) {
    const k = way(plan, card)
    right(190, safe(s.go), {...GOLD_KEY, size: 28}, k ? () => act(k) : null)
    if (s.skip) grab(key(root, P.W - P.M - 400, P.H - 58, 196, 42, safe(s.skip_word), {...RED_KEY, size: 18}), {tap: () => { buzz('tap'); act(s.skip) }})
  }
}

// The Super Villain cards beside the plans, or alone and large.
function extra(s, x, room, y, beside) {
  const n = s.cards.length, high = beside ? 132 : s.head ? 232 : 250, wide = Math.round(high * .719), step = Math.min(wide + 9, (room - wide) / Math.max(1, n - 1))
  if (beside) {
    place(el('', root), x - 13, y, 1.5, 250).style.cssText += ';position:absolute;background:rgba(255,120,110,.5)'
    fit(text(root, 't shade', s.free ? 'SCHURKENKARTEN' : 'DAZU? HÖCHSTENS 1', `left:${x}px;top:${y}px;color:${PINK}`), 18, room)
  }
  const top = beside ? y + 26 : y, from = beside ? x : P.W / 2 - (step * (n - 1) + wide) / 2
  s.cards.forEach((c, i) => {
    const on = s.kept ? s.kept.includes(c.id) : c.id === card, open = s.free || (s.kept ? on || s.kept.length < s.most : !!way(plan, c.id))
    face(c.pic, from + i * step, top, wide, high, on, open, open || on ? () => {
      buzz('tick')
      if (s.kept) return act(c.k)
      card = card === c.id ? '' : c.id
      refresh()
    } : null)
  })
  const told = s.cards.find(c => c.id === card)
  if (beside) read(root, x, top + high + 12, room, told ? `${told.name}: ${told.text}` : s.free ? '' : 'Dunkle Karten passen gerade nicht.', 13.5, told ? undefined : SOFT)
  else if (told && !s.kept) read(root, P.M, top + high + 10, Math.min(room, P.W - 2 * P.M - 210), `${told.name}: ${told.text}`, 13.5)
}

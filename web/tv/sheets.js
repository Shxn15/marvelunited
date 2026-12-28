// Pages of glass over everything else: a card or a place to read, the menu, the log, a question
// before something is lost.
import {$, HOT, GOLD, SOFT, PAPER, PINK, MUTED, GREEN_KEY, VIOLET_KEY, RED_KEY, GOLD_KEY, el, place, text, read, bar, glass, icon, key, pic, media, safe, bold, outline, fit} from './kit.js'
import {P} from './screen.js'
import {grab, scroller} from './touch.js'
import {mug} from './figure.js'

const root = $('sheet')
let kind = '', onShut = null
export const open = () => kind

function lift(name, shut, veil = true) {
  root.replaceChildren()
  kind = name
  onShut = shut || null
  const v = el(veil ? 'veil' : 'veil clear', root)
  grab(v, {tap: () => close()})
  root.classList.add('on')
  return root
}
export function close() {
  if (!kind) return
  kind = ''
  root.classList.remove('on')
  const f = onShut
  onShut = null
  f?.()
}
// A pane in the middle of the page, or where `o.x` says.
function pane(w, h, o = {}) {
  const e = place(el('pane', root), o.x ?? (P.W - w) / 2, o.y ?? (P.H - h) / 2, w, h)
  glass(e, w, h, {cut: [18, 0, 18, 0], solid: .95, arm: 60, ...o})
  grab(e, {})
  return e
}
function cross(e, w) {
  const x = place(el('cross', e), w - 52, 6, 46, 44)
  x.innerHTML = icon('close', 22, 2.2)
  grab(x, {tap: close})
}

// ---------------------------------------------------------------- reading

export function readCard(card) {
  lift('card')
  const x = P.W / 2 - 272, h = Math.min(326, P.H - 40), w = h * 172 / 244
  const e = el('print', root)
  e.style.cssText = `left:${x}px;top:${(P.H - h) / 2}px;width:${w}px;height:${h}px;background-image:url(${media(card.img)})`
  const tx = x + w + 40
  const title = text(root, 't shade', safe(card.name), `left:${tx}px;top:${P.H / 2 - 117}px`)
  fit(title, 46, P.W - tx - 24)
  bar(root, tx + 2, P.H / 2 - 65)
  const words = read(root, tx + 1, P.H / 2 - 45, Math.min(310, P.W - tx - 24), card.text || 'Keine Spezialfähigkeit.', card.text ? 18 : 16, card.text ? PAPER : SOFT)
  const y = P.H / 2 - 45 + words.offsetHeight + 18
  text(root, 'row', card.sym.map(s => pic(s + '_sticker', 44)).join(''), `left:${tx}px;top:${y}px;gap:8px`)
  text(root, 't', 'LOSLASSEN SCHLIESST', `left:${tx + 1}px;top:${Math.min(P.H - 34, y + 62)}px;font-size:14px;color:${SOFT}`)
}

// A place: who is there, what threatens it, and what it does at the end of a turn, as long as that is known.
export function readPlace(p) {
  lift('place')
  const w = 430, e = pane(w, 100, {x: (P.W - w) / 2, y: 20}), inner = 26
  let y = 106
  if (p.threat) {
    const t = p.threat, s = place(el('strip', e), 14, y, w - 28, 32)
    glass(s, w - 28, 32, {cut: [0, 0, 8, 0], top: '#4a2290', fill: '#2a1156', line: '#7b4fd0', light: '#c9a2ff', solid: 1})
    text(s, 't shade', safe(t.name), 'left:12px;top:6px;font-size:20px')
    const state = t.life ? `<img src="${media('life')}" width="20" height="20" style="vertical-align:-3px"> ${t.life[0]}/${t.life[1]}` : (t.need || []).map(([sym, have, of]) => `<img src="${media(sym + '_sticker')}" width="24" height="24" style="vertical-align:-6px"> ${have}/${of}`).join('&nbsp; ')
    text(s, 't shade', state, 'right:14px;top:6px;font-size:18px')
    y += 44
    text(e, 't', safe(t.when), `left:${inner}px;top:${y}px;font-size:14px;color:#c9a2ff`)
    y += 18 + read(e, inner, y + 18, w - 2 * inner, t.text || 'Kein weiterer Effekt.', 16).offsetHeight + 10
  }
  text(e, 't', 'ZUGENDE', `left:${inner}px;top:${y}px;font-size:14px;color:${SOFT}`)
  if (p.secret) { text(e, 't', '? ? ?', `left:${inner}px;top:${y + 18}px;font-size:20px;color:#6f8fae`); y += 48 } else y += 18 + read(e, inner, y + 18, w - 2 * inner, p.end || 'Nichts Besonderes.', 16).offsetHeight + 14
  const h = Math.min(P.H - 16, y + 6)
  place(e, (P.W - w) / 2, (P.H - h) / 2, w, h)
  glass(e, w, h, {cut: [18, 0, 18, 0], solid: .95, arm: 60})
  e.insertAdjacentHTML('afterbegin', `<svg width="${w}" height="92" style="position:absolute;left:0;top:0"><defs><clipPath id="ok"><path d="${outline(w, h, [18, 0, 18, 0])}"/></clipPath><linearGradient id="og" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#071528" stop-opacity=".25"/><stop offset="1" stop-color="#071528"/></linearGradient></defs><g clip-path="url(#ok)"><image href="${media(p.img)}" width="${w}" height="230" y="-62" preserveAspectRatio="xMidYMid slice"/><rect width="${w}" height="92" fill="url(#og)"/></g></svg>`)
  fit(text(e, 't shade', safe(p.name), 'left:24px;top:16px'), 32, w - 48)
  const row = text(e, 'row', p.things.filter(t => !t.on.startsWith('threat')).map(t => pic(t.pic, 30) + ((t.on === 'crisis' || t.on === 'bomb') && t.life > 1 ? `<b class="t">×${t.life}</b>` : '')).join('') || `<span class="t" style="font-size:15px;color:${SOFT}">LEER</span>`, 'left:24px;top:57px;gap:6px')
  row.style.alignItems = 'center'
  const who = text(e, 'row', '', 'right:22px;top:54px;gap:5px')
  for (const h of p.heads) who.appendChild(mug(h.fig, 34, {foe: h.foe, dark: h.ko}))
}

// The villain: life, plot, missions and what a BAM! does.
export function readFoe(foe, missions) {
  lift('foe')
  const w = 500, e = pane(w, 120), left = 156
  e.appendChild(Object.assign(mug(foe.fig, 112, {foe: true, thick: 2.4}))).style.cssText += ';position:absolute;left:22px;top:22px'
  fit(text(e, 't shade', safe(foe.name), `left:${left}px;top:16px`), 34, w - left - 24)
  const facts = [foe.life ? `<img src="${media('life')}" width="22" height="22" style="vertical-align:-4px"> ${foe.life[0]}/${foe.life[1]}` : '', `<img src="${media('masterplan')}" width="22" height="22" style="vertical-align:-4px"> ${foe.plans}`, foe.plot ? `${safe(foe.plot[0])} ${foe.plot[1]}/${foe.plot[2]}` : ''].filter(Boolean)
  fit(text(e, 't shade', facts.join('&nbsp;&nbsp;&nbsp;'), `left:${left}px;top:56px;color:${PINK}`), 20, w - left - 24)
  let y = 88
  for (const m of missions) {
    const done = m.done >= m.of
    text(e, 't', safe(m.name), `left:${left}px;top:${y}px;font-size:15.5px;color:${done ? GOLD : PAPER}`)
    text(e, 't', done ? 'ERFÜLLT' : `${m.done}/${m.of}`, `right:24px;top:${y}px;font-size:15.5px;color:${done ? GOLD : SOFT}`)
    y += 21
  }
  y = Math.max(y + 8, 146)
  if (foe.bam) { text(e, 't', 'BAM!', `left:24px;top:${y}px;font-size:16px;color:${GOLD}`); y += 20 + read(e, 24, y + 20, w - 48, foe.bam, 14.5).offsetHeight + 8 }
  if (foe.overflow) { text(e, 't', 'ÜBERLAUF', `left:24px;top:${y}px;font-size:16px;color:#ff9584`); y += 20 + read(e, 24, y + 20, w - 48, foe.overflow, 14.5).offsetHeight + 12 }
  const h = Math.min(P.H - 12, y + 4)
  place(e, (P.W - w) / 2, (P.H - h) / 2, w, h)
  glass(e, w, h, {cut: [18, 0, 18, 0], solid: .95, arm: 60, line: '#a5404b', light: '#ff9a92'})
}

// Longer words with a title, such as the special rule of an opponent.
export function readWords(title, parts) {
  lift('words')
  const w = 460, e = pane(w, 120)
  fit(text(e, 't shade', safe(title), 'left:24px;top:18px'), 34, w - 48)
  bar(e, 26, 58)
  let y = 76
  for (const [head, words] of parts) {
    if (!words) continue
    text(e, 't', safe(head), `left:26px;top:${y}px;font-size:14px;color:${SOFT}`)
    y += 18 + read(e, 26, y + 18, w - 52, words, 15.5).offsetHeight + 10
  }
  const h = Math.min(P.H - 12, y + 8)
  place(e, (P.W - w) / 2, (P.H - h) / 2, w, h)
  glass(e, w, h, {cut: [18, 0, 18, 0], solid: .95, arm: 60})
}

// ---------------------------------------------------------------- what the played card and the place can do

// `special`: {name, text, why, k}, `more`: other things to do now. go(k) does it.
export function special(s, more, go) {
  lift('special')
  const w = 440, e = pane(w, 120, {line: '#7b4fd0', light: '#c9a2ff'})
  cross(e, w)
  let y = 20
  const list = [...(s ? [{name: s.name, text: s.text, k: s.k, why: s.why}] : []), ...more.map(m => ({name: m.name, text: '', k: m.k, why: ''}))]
  for (const one of list) {
    fit(text(e, 't shade', safe(one.name), `left:26px;top:${y}px`), 30, w - 90)
    bar(e, 28, y + 36, HOT.special)
    y += 50
    if (one.text) y += read(e, 26, y, w - 52, one.text, 16.5).offsetHeight + 12
    if (one.k) {
      const b = key(e, 26, y, 178, 44, 'EINSETZEN', {...VIOLET_KEY, size: 21})
      grab(b, {tap: () => { close(); go(one.k) }})
      y += 58
    } else if (one.why) y += read(e, 26, y, w - 52, one.why, 14.5, PINK).offsetHeight + 14
  }
  const h = Math.min(P.H - 12, y + 6)
  place(e, (P.W - w) / 2, (P.H - h) / 2, w, h)
  glass(e, w, h, {cut: [18, 0, 18, 0], solid: .96, arm: 60, line: '#7b4fd0', light: '#c9a2ff'})
}

export function local(l, left, go) {
  lift('local')
  const w = 440, e = pane(w, 120)
  cross(e, w)
  fit(text(e, 't shade', safe(l.name), 'left:26px;top:20px'), 30, w - 90)
  bar(e, 28, 56, '#46e08a')
  let y = 72
  y += read(e, 26, y, w - 52, l.text, 17).offsetHeight + 12
  if (left) y += text(e, 't', `NOCH ${safe(left)} ÜBRIG`, `left:26px;top:${y}px;font-size:16px;color:${PINK}`).offsetHeight + 10
  const b = key(e, 26, y, 178, 44, 'AUSFÜHREN', {...GREEN_KEY, size: 21})
  grab(b, {tap: () => { close(); go(l.k) }})
  text(e, 't', 'DANACH ENDET DEIN ZUG', `left:220px;top:${y + 14}px;font-size:14.5px;color:${SOFT}`)
  const h = y + 64
  place(e, (P.W - w) / 2, (P.H - h) / 2, w, h)
  glass(e, w, h, {cut: [18, 0, 18, 0], solid: .96, arm: 60, line: '#4fae83', light: '#b8ffd9'})
}

// ---------------------------------------------------------------- the menu

// `rows`: [icon, words, state, action, red]
export function menu(title, rows) {
  lift('menu')
  const w = 300, step = Math.min(48, (P.H - 92) / rows.length), h = Math.min(P.H - 12, 72 + rows.length * step)
  const e = pane(w, h, {x: P.W - P.M - w, y: Math.max(6, Math.min(12, P.H - h - 6))})
  e.classList.add('from-right')
  text(e, 't shade', safe(title), 'left:24px;top:16px;font-size:30px')
  bar(e, 26, 50)
  cross(e, w)
  rows.forEach(([sign, words, state, action, red], i) => {
    const y = 62 + i * step, row = place(el('menu-row', e), 12, y, w - 24, step)
    text(row, '', icon(sign, 25, 1.9), `left:14px;top:${step / 2 - 13}px;color:${red ? '#ff8478' : '#bfe6fb'}`)
    text(row, 't', safe(words), `left:54px;top:${step / 2 - 10}px;font-size:20px;color:${red ? PINK : PAPER}`)
    if (state) text(row, 't', safe(state), `right:14px;top:${step / 2 - 9}px;font-size:17px;color:${MUTED}`)
    if (i < rows.length - 1) el('rule', row)
    grab(row, {tap: () => { close(); action() }, down: () => row.classList.add('down'), up: () => row.classList.remove('down')})
  })
}

// A question before something is lost.
export function confirm(title, words, word, action) {
  lift('confirm')
  const w = 420, e = pane(w, 190, {line: '#a5404b', light: '#ff9a92'})
  fit(text(e, 't shade', safe(title), 'left:26px;top:20px'), 32, w - 52)
  bar(e, 28, 58, '#ff5a50')
  read(e, 26, 74, w - 52, words, 16)
  grab(key(e, 26, 132, 150, 42, 'ZURÜCK', {size: 19}), {tap: close})
  grab(key(e, 190, 132, w - 216, 42, word, {...RED_KEY, size: 21}), {tap: () => { close(); action() }})
}

const TONES = {bam: GOLD, bad: '#ff8478', good: '#8ff0b8', warn: '#ffb37a', quiet: MUTED}
export function log(turns) {
  lift('log')
  const w = Math.min(560, P.W - 2 * P.M), h = P.H - 24, e = pane(w, h, {y: 12})
  text(e, 't shade', 'PROTOKOLL', 'left:24px;top:14px;font-size:28px')
  bar(e, 26, 46)
  cross(e, w)
  const view = place(el('view', e), 14, 60, w - 28, h - 74), inner = el('inner', view)
  for (const t of turns) {
    const part = el('turn', inner)
    const head = el('turn-head', part)
    if (t.fig) head.appendChild(mug(t.fig, 28, {foe: t.foe}))
    el('t', head, safe(t.title)).style.color = t.foe ? '#ff9a92' : GOLD
    for (const [words, tone, symbols] of t.lines) el('read line', part, bold(words) + (symbols || []).map(s => ' ' + pic(s + '_sticker', 19)).join('')).style.color = TONES[tone] || PAPER
  }
  scroller(view, inner, {more: 10})
}

// ---------------------------------------------------------------- small windows of the selection

// Rows to choose from below something, `x` its middle.
export function choices(x, y, rows) {
  lift('choices', null, false)
  const w = 190, h = 14 + rows.length * 42, e = pane(w, h, {x: Math.max(8, Math.min(P.W - w - 8, x - w / 2)), y, cut: [12, 0, 12, 0], solid: .97})
  rows.forEach(([sign, words, action, red], i) => {
    const row = place(el('menu-row', e), 7, 7 + i * 42, w - 14, 42)
    text(row, '', icon(sign, 21, 2), `left:11px;top:10px;color:${red ? '#ff8478' : '#bfe6fb'}`)
    text(row, 't', safe(words), `left:42px;top:12px;font-size:18px;color:${red ? PINK : PAPER}`)
    if (i < rows.length - 1) el('rule', row)
    grab(row, {tap: () => { close(); action() }})
  })
}

// How hard it gets and what else holds. set(name) changes something; it stays open and is drawn anew.
export function rules(s, set) {
  const at = kind === 'rules' ? ruler?.at || 0 : 0
  lift('rules')
  const w = Math.min(620, P.W - 2 * P.M), h = P.H - 24, e = pane(w, h, {y: 12})
  text(e, 't shade', 'REGELN', 'left:24px;top:14px;font-size:28px')
  bar(e, 26, 46)
  cross(e, w)
  const view = place(el('view', e), 14, 60, w - 28, h - 74), inner = el('inner', view), wide = w - 28
  ruler = scroller(view, inner, {more: 12})
  const levels = place(el('levels', inner), 0, 0, wide, 48), n = s.levels.length, lw = (wide - 8 * (n - 1)) / n
  s.levels.forEach(([name], i) => {
    const b = key(levels, i * (lw + 8), 0, lw, 44, safe(name), i === s.level ? {...GOLD_KEY, size: 19} : {size: 19})
    grab(b, ruler.hand({tap: () => set('level/' + i)}))
  })
  read(inner, 4, 52, wide - 8, s.levels[s.level][1], 14.5, SOFT)
  let y = 84
  for (const r of s.extra) {
    const steps = r.steps.length ? r.steps : ['AN'], row = place(el('rule-row', inner), 0, y, wide, 60), room = wide - 24 - steps.length * 52 - 58
    row.classList.toggle('on', r.on > 0)
    text(row, 't', safe(r.name), `left:12px;top:0;font-size:19px;color:${r.on ? GOLD : PAPER}`)
    const words = read(row, 12, 21, room, r.text, 12.5, SOFT)
    ;['AUS', ...steps].forEach((word, i) => {
      const b = key(row, wide - 8 - (steps.length + 1 - i) * 52, 6, 47, 36, word, r.on === i ? {...(i ? GOLD_KEY : {top: '#25476b', fill: '#17304f', line: '#8fc9ec'}), size: 16} : {size: 16, solid: .7, light: null})
      grab(b, ruler.hand({tap: () => set(`rule/${r.id}/${i}`)}))
    })
    const high = Math.max(56, 27 + words.offsetHeight)
    row.style.height = high + 'px'
    y += high + 8
  }
  inner.style.height = y + 'px'
  ruler.to(at)
}
let ruler = null

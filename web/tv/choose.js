// Before a match: the way in, the team and the opponent. One stands large on the table; swiping to the
// side brings the next one, pulling up takes him. The TV shows the same.
import {$, GOLD, GOLD_KEY, SOFT, PAPER, MUTED, LIGHT, LINE, el, place, text, glass, icon, key, cells, safe, fit, media, frame, upwards, bar} from './kit.js'
import {P, buzz, onLayout} from './screen.js'
import {grab, onGround, onCamera, scroller} from './touch.js'
import {learnFaces, mug} from './figure.js'
import * as stage from './stage.js'
import * as sheets from './sheets.js'
import * as line from './line.js'

const root = $('page'), phone = $('phone')
const lists = {}
// Who is in sight on each of the two pages, and only favourites.
const seen = {hero: '', villain: ''}, stars = {hero: false, villain: false}
let S = null, on = false, told = '', band = null, sending = 0, ahead = 0

export const learnList = m => { lists[m.kind] = m.items; learnFaces(Object.fromEntries(m.items.map(i => [i.fig, i.head]))); if (on && S) { told = ''; draw() } }

export function update(state) {
  S = state
  learnFaces(S.faces)
  draw()
}
export function enter() { on = true; phone.classList.add('choosing'); onGround(ground); onCamera(null) }
export function leave() {
  on = false
  S = null
  told = ''
  band = null
  phone.classList.remove('choosing', 'red')
  root.replaceChildren()
  root.classList.remove('on')
}
onLayout(() => { if (on && S) { told = ''; draw() } })

const kind = () => S.list || 'hero'
const items = () => { const all = lists[kind()] || [], some = stars[kind()] ? all.filter(i => i.star) : all; return some.length ? some : all }
const now = () => items().find(i => i.id === seen[kind()]) || items()[0]
const act = k => { buzz('tap'); line.send({t: 'do', k}) }

// ---------------------------------------------------------------- drawing

function draw() {
  if (S.page === 'home') return home()
  if (!lists[kind()]) return
  const foes = S.page === 'foe'
  if (foes && (!S.leads || !seen.villain)) seen.villain = S.id
  // Several phones begin with different ones.
  if (!foes && !seen.hero) seen.hero = (free()[S.me - 1] || items()[0]).id
  const stamp = JSON.stringify([S, stars, P.W, P.H, items().length])
  if (stamp !== told) { told = stamp; build(foes) }
  look(true)
}
const taken = () => S.seats.filter(s => s.fig).map(s => s.fig)
const free = () => items().filter(i => !taken().includes(i.fig))

let person = null, shownId = ''
function build(foes) {
  root.replaceChildren()
  root.classList.add('on')
  phone.classList.toggle('red', foes)
  shownId = ''
  const round = (x, sign, tap, lit) => {
    const e = place(el('round', root), x, 12, 46, 40)
    glass(e, 46, 40, {cut: [0, 10, 0, 10], solid: .8, ...(lit ? {line: '#a98638', light: GOLD} : {})})
    e.innerHTML = icon(sign, 22, 1.9)
    if (lit) e.style.color = GOLD
    grab(e, {tap: () => { buzz('tick'); tap() }})
  }
  if (!foes || S.leads) round(P.M, 'back', () => act('back'))
  let x = P.W - P.M - 46
  if (!foes || S.leads) {
    round(x, 'search', everybody); x -= 54
    if (foes) round(x, 'dice', () => act('dice')); else round(x, 'star', () => { stars[kind()] = !stars[kind()]; told = ''; draw() }, stars[kind()])
    x -= 54
  }
  round(x, 'phone', () => act('code'))
  person = el('person', root)
  if (foes) opponent(); else team()
  if (!foes || S.leads) {
    faces()
    if (!foes) {
      const e = grab(text(root, 't shade take', '<span>NEHMEN</span>', `left:${P.W / 2 - 214}px;top:${P.H / 2 - 42}px;color:${GOLD}`), {tap: take})
      upwards(e, 60, 44, GOLD, 34)
    }
  }
}

// Everybody in one row below; the one in sight is larger.
function faces() {
  const all = items(), w = 46, h = 50, wide = Math.min(P.W - 2 * P.M - (S.page === 'foe' ? 330 : 200), 480)
  const view = place(el('band', root), P.W / 2 - wide / 2, P.H - 74, wide, 66), inner = el('inner row', view)
  inner.style.cssText = `width:${all.length * (w + 5) + wide - w}px;height:66px`
  const run = scroller(view, inner, {across: true})
  const own = band = {run, all, w: w + 5, wide, cells: all.map((one, i) => {
    const e = place(el('face', inner), wide / 2 - w / 2 + i * (w + 5), 12, w, h, )
    e.dataset.small = one.small
    grab(e, run.hand({tap: () => { buzz('tick'); go(one.id) }}))
    return e
  })}
  const load = () => {
    const from = Math.floor((run.at - wide) / own.w), to = Math.ceil((run.at + wide * 1.2) / own.w)
    for (let i = Math.max(0, from); i < Math.min(all.length, to); i++) {
      const e = own.cells[i]
      if (!e.firstChild) e.innerHTML = `<u style="background-image:url(${media(all[i].small)})"></u><s style="background-image:${frame(w, h, [10, 0, 10, 0], '#5c90b4', 1.1).replace(/"/g, "'")}"></s>`
    }
  }
  view.addEventListener('pointermove', load)
  own.load = load
}

function look(quiet) {
  const one = now()
  if (!one) return
  seen[kind()] = one.id
  const foes = S.page === 'foe', same = shownId === one.id
  shownId = one.id
  stage.show({red: foes, cast: [{fig: one.fig, x: foes ? .47 : .47, y: .98, high: .655 * P.H, ghost: !foes && !taken().includes(one.fig)}]})
  if (band && (!foes || S.leads)) {
    const i = band.all.findIndex(o => o.id === one.id)
    band.cells.forEach((e, j) => { e.classList.toggle('on', j === i); e.classList.toggle('used', !foes && taken().includes(band.all[j].fig)) })
    band.run.to(i * band.w, !quiet)
    band.load()
    setTimeout(band.load, 200)
  }
  const hint = root.querySelector('.take')
  if (hint) { const there = taken().includes(one.fig); hint.classList.toggle('there', there); hint.classList.toggle('full', !there && S.turn >= S.size); hint.firstChild.textContent = there ? 'IM TEAM' : S.seats[S.turn]?.fig ? 'TAUSCHEN' : 'NEHMEN' }
  if (same && person.firstChild) return
  worth(one, foes)
  // Whoever a swipe brings next is there already.
  const list = items(), at = list.indexOf(one)
  clearTimeout(ahead)
  ahead = setTimeout(() => stage.prepare([1, -1, 2].map(way => list[(at + way + list.length) % list.length].fig)), 350)
  clearTimeout(sending)
  // Only where the finger stops the TV follows.
  sending = setTimeout(() => {
    if (!on || !S) return
    if (S.page === 'foe') { if (S.leads && one.id !== S.id) line.send({t: 'foe', k: one.id}) } else line.send({t: 'look', k: one.id})
  }, quiet ? 0 : 130)
}

const SIGNS = {hero: [['attack', 'attack_sticker'], ['move', 'move_sticker'], ['heroic', 'heroic_sticker'], ['wild', 'wild_sticker']], villain: [['attack', 'bam'], ['move', 'move_sticker'], ['heroic', 'thug'], ['special', 'special_sticker']]}
function worth(one, foes) {
  const x = Math.min(P.W / 2 + 128, P.W - P.M - 210), y = P.H / 2 - (foes ? 110 : 104), room = P.W - P.M - x
  person.replaceChildren()
  fit(text(person, 't shade', safe(one.name), `left:${x}px;top:${y}px`), 44, room - (one.health ? 62 : 0))
  if (one.health) text(person, 't shade', `<img src="${media('life')}" width="24" height="24" style="vertical-align:-4px"> ${safe(one.health)}`, `right:${P.M}px;top:${y + 12}px;font-size:25px`)
  one.worth.forEach((n, i) => {
    const [sort, sign] = SIGNS[foes ? 'villain' : 'hero'][i], top = y + 52 + i * 35, w = Math.min(14, (room - 74) / Math.max(1, n) - 3)
    const row = text(person, 'worth', `<img src="${media(sign)}" width="32" height="32"><b class="t shade">${n}</b>${n ? cells(n, sort, {w, h: 14, gap: 3}) : ''}`, `left:${x}px;top:${top}px`)
    row.style.setProperty('--n', i)
    if (!n) row.classList.add('none')
  })
  if (foes) grab(text(person, 't shade', 'HALTEN = LESEN', `left:${x}px;top:${y + 196}px;font-size:12.5px;color:${SOFT}`), {})
}

// ---- the places of the team
function team() {
  const n = S.seats.length, w = 104, gap = 8, extra = (S.less ? 40 : 0) + (S.more ? 40 : 0), all = n * (w + gap) - gap + extra
  let x = Math.max(P.M + 54, P.W / 2 - all / 2)
  S.seats.forEach((s, i) => {
    const turn = i === S.turn, e = place(el('seat', root), x, 12, w, 40)
    glass(e, w, 40, {cut: [10, 0, 10, 0], solid: .8, light: turn ? GOLD : LIGHT, line: turn ? '#a98638' : LINE})
    if (s.fig) e.appendChild(mug(s.fig, 40, {line: null}))
    else text(e, 't', i + 1, `left:14px;top:8px;font-size:24px;color:${turn ? GOLD : MUTED}`)
    const name = s.fig ? s.name : s.me ? 'DU' : s.by || 'FREI', sub = s.fig ? s.by || 'BEREIT' : s.me ? (turn ? 'WÄHLST …' : 'DANACH') : s.by ? 'WÄHLT …' : 'BOT SPIELT'
    fit(text(e, 't shade', safe(name), `left:${s.fig ? 47 : 38}px;top:6px;color:${turn ? GOLD : PAPER}`), 14.5, w - (s.fig ? 52 : 43))
    fit(text(e, 't', safe(sub), `left:${s.fig ? 46 : 37}px;top:22px;color:${SOFT}`), 11.5, w - (s.fig ? 50 : 42))
    const mid = x + w / 2
    grab(e, {tap: () => { if (s.fig) { buzz('tick'); seatMenu(s, mid) } }})
    x += w + gap
  })
  const small = (sign, k) => {
    const e = place(el('round', root), x, 12, 34, 40, )
    glass(e, 34, 40, {cut: [0, 8, 0, 8], solid: .7})
    e.innerHTML = icon(sign, 18, 2.2)
    grab(e, {tap: () => act(k)})
    x += 40
  }
  if (S.less) small('less', S.less)
  if (S.more) small('more', S.more)
  if (S.next) grab(key(root, P.W - P.M - 140, P.H - 58, 140, 42, 'WEITER', {...GOLD_KEY, size: 24}), {tap: () => act('next')})
}
function seatMenu(s, x) {
  const at = what => () => line.send({t: 'place', k: what, i: s.i}), rows = [['again', 'WECHSELN', at('change')]]
  if (S.phones.filter(p => p[1]).length > 1 && (s.me || s.by === 'BOT')) rows.push(s.me ? ['bot', 'BOT SPIELT IHN', at('who')] : ['face', 'ICH SPIELE IHN', at('who')])
  rows.push(['close', 'RAUS', at('out'), true])
  sheets.choices(x, 58, rows)
}

function opponent() {
  fit(text(root, 't shade', S.leads ? 'EUER GEGNER' : `${S.by} WÄHLT DEN GEGNER`, 'left:50%;transform:translateX(-50%);top:18px'), 27, P.W - 2 * P.M - 320)
  if (!S.leads) return
  if (S.go) grab(key(root, P.W - P.M - 140, P.H - 58, 140, 42, safe(S.word), {...GOLD_KEY, size: 24}), {tap: () => act('go')})
  grab(key(root, P.M, P.H - 58, 160, 42, 'REGELN: ' + safe(S.rules), {size: 17}), {tap: () => { buzz('tick'); rules() }})
}
const rules = () => sheets.rules(S, k => act(k))
export function refreshSheets() { if (sheets.open() === 'rules' && S?.page === 'foe') rules() }

// ---- everybody at once, with the letters at the side
function everybody() {
  const list = [...(lists[kind()] || [])].sort((a, b) => a.name.localeCompare(b.name, 'de')), foes = S.page === 'foe'
  sheets.close()
  const sheet = $('sheet'), v = el('veil', null)
  sheet.replaceChildren(v)
  sheet.classList.add('on')
  // Pictures that are still on their way are not needed any more.
  const shut = () => { sheet.classList.remove('on'); all = false; setTimeout(() => { if (v.isConnected && !all) sheet.replaceChildren() }, 200) }
  all = true
  grab(v, {tap: shut})
  const w = P.W - 2 * P.M, h = P.H - 20, e = place(el('pane', sheet), P.M, 10, w, h)
  glass(e, w, h, {cut: [18, 0, 18, 0], solid: .95, arm: 60})
  grab(e, {})
  text(e, 't shade', foes ? 'ALLE GEGNER' : 'ALLE HELDEN', 'left:24px;top:13px;font-size:28px')
  bar(e, 26, 45)
  const x = place(el('cross', e), w - 52, 6, 46, 44)
  x.innerHTML = icon('close', 22, 2.2)
  grab(x, {tap: shut})
  const view = place(el('view', e), 14, 56, w - 58, h - 68), inner = el('inner', view), columns = Math.floor((w - 58) / 88), cw = (w - 58) / columns, ch = (cw - 8) * 1.095, high = ch + 24, run = scroller(view, inner, {more: 8, moved: () => load()})
  const marks = {}, all_ = []
  // Only the pictures in sight are asked for.
  const load = () => all_.forEach((c, i) => { const top = Math.floor(i / columns) * high; if (!c.dataset.there && top > run.at - high * 1.5 && top < run.at + h) { c.dataset.there = 1; c.firstChild.style.backgroundImage = `url(${media(list[i].small)})` } })
  list.forEach((one, i) => {
    const row = Math.floor(i / columns), c = place(el('hero', inner), (i % columns) * cw, row * high, cw - 8, high - 6)
    c.innerHTML = `<u style="height:${ch}px"></u><b class="t shade">${safe(one.name)}</b>${one.star ? `<i>${icon('star', 13, 2.4)}</i>` : ''}`
    fit(c.children[1], 13, cw - 10, 8)
    all_.push(c)
    c.classList.toggle('used', !foes && taken().includes(one.fig))
    const letter = one.name[0].toUpperCase()
    marks[letter] ??= row * high
    grab(c, run.hand({tap: () => { buzz('tap'); shut(); stars[kind()] = false; told = ''; seen[kind()] = one.id; draw(); look() }, hold: () => { buzz('ready'); line.send({t: 'star', k: one.id}); c.animate([{transform: 'scale(1)'}, {transform: 'scale(1.12)'}, {transform: 'scale(1)'}], 260) }}))
  })
  inner.style.height = Math.ceil(list.length / columns) * high + 'px'
  load()
  const letters = Object.keys(marks), strip = place(el('letters', e), w - 42, 56, 34, h - 68), lh = (h - 68) / letters.length
  letters.forEach((l, i) => text(strip, 't', l, `left:0;right:0;top:${i * lh}px;height:${lh}px;line-height:${lh}px;text-align:center;font-size:${Math.min(16, lh * .95)}px`))
  let last = -1
  const jump = f => { const i = Math.max(0, Math.min(letters.length - 1, Math.floor((f.y - 10 - 56) / lh))); if (i !== last) { last = i; buzz('tick'); run.to(marks[letters[i]]) } }
  grab(strip, {down: jump, move: jump, up: () => { last = -1 }})
}
let all = false

// ---------------------------------------------------------------- fingers on the stage

function go(id) { if (id === seen[kind()]) return; seen[kind()] = id; look() }
function step(way) {
  const list = items(), i = list.findIndex(o => o.id === seen[kind()])
  buzz('tick')
  go(list[(i + way + list.length) % list.length].id)
}
function take() {
  if (S.page !== 'team') return
  const one = now()
  if (taken().includes(one.fig)) return buzz('no')
  if (S.turn >= S.size) { buzz('no'); return say('Das Team ist voll. Tippe oben einen an, um ihn zu wechseln.') }
  buzz('done')
  line.send({t: 'pick', k: one.id})
  // The next one who is still free, for the next place.
  const list = items(), i = list.findIndex(o => o.id === one.id), rest = [...list.slice(i + 1), ...list.slice(0, i)].filter(o => !taken().includes(o.fig))
  const e = document.querySelector('#stage .one:not(.gone) .figure')
  e?.animate([{transform: 'none', filter: 'brightness(1)'}, {transform: 'translateY(-24px) scale(1.06)', filter: 'brightness(1.8)', offset: .4}, {transform: 'none', filter: 'brightness(1)'}], {duration: 420, easing: 'ease-out'})
  setTimeout(() => { if (on && S?.page === 'team' && S.alone && !S.next && rest[0]) go(rest[0].id) }, 620)
}
let say = () => {}
export const onSay = f => { say = f }
const ground = {
  move: f => {
    if (S?.page === 'home' || !on || (S.page === 'foe' && !S.leads)) return
    const e = document.querySelector('#stage .one:not(.gone) .figure')
    if (e && Math.abs(f.dx) > Math.abs(f.dy)) e.style.transform = `translateX(${f.dx * .4}px)`
    else if (e && S.page === 'team') e.style.transform = `translateY(${Math.max(-60, Math.min(0, f.dy * .5))}px)`
  },
  end: f => {
    const e = document.querySelector('#stage .one:not(.gone) .figure')
    if (e) e.style.transform = ''
    if (!on || !S || S.page === 'home' || (S.page === 'foe' && !S.leads)) return
    if (Math.abs(f.dx) > 36 && Math.abs(f.dx) > Math.abs(f.dy)) return step(f.dx < 0 ? 1 : -1)
    if (f.dy < -46) take()
  },
  cancel: () => { const e = document.querySelector('#stage .one:not(.gone) .figure'); if (e) e.style.transform = '' },
  hold: () => {
    if (!on || S?.page !== 'foe') return
    buzz('tick')
    const one = now()
    sheets.readWords(one.name, one.id === S.id ? [['ZIEL', S.text], ['BAM!', S.bam], ['LEBEN', S.health]] : [['', 'Gleich steht hier, was der Gegner kann.']])
  },
  drop: () => sheets.close(),
  tap: () => {}
}

// ---------------------------------------------------------------- the way in

function home() {
  const stamp = JSON.stringify([S, P.W, P.H])
  if (stamp === told) return
  told = stamp
  root.replaceChildren()
  root.classList.add('on')
  phone.classList.remove('red')
  stage.show({red: false, cast: [{fig: S.fig, x: .5, y: .97, high: .60 * P.H}]})
  text(root, 't shade', 'STORYLINE HEROES', `left:50%;transform:translateX(-50%);top:24px;font-size:44px`)
  text(root, 't shade', 'DEIN HANDY IST DER CONTROLLER', `left:50%;transform:translateX(-50%);top:72px;font-size:16px;color:${SOFT}`)
  if (S.resume) {
    grab(key(root, P.W - P.M - 214, P.H - 126, 214, 60, 'WEITERSPIELEN', {...GOLD_KEY, size: 26, sub: S.against ? 'GEGEN ' + safe(S.against).toUpperCase() : ''}), {tap: () => act('resume')})
    grab(key(root, P.W - P.M - 214, P.H - 56, 214, 42, 'NEUE PARTIE', {size: 20}), {tap: () => act('play')})
  } else grab(key(root, P.W - P.M - 190, P.H - 78, 190, 58, 'SPIELEN', {...GOLD_KEY, size: 30}), {tap: () => act('play')})
  grab(key(root, P.M, P.H - 56, 178, 42, 'WEITERES HANDY', {icon: 'phone', size: 17}), {tap: () => act('code')})
}

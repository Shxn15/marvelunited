// A match on the phone. Which part is in sight follows from what the game says (match_page.gd); here is
// only what the fingers do with it: pulling cards up, aiming with the thumb, looking around.
import {$, HOT, SOFT, GOLD, PINK, PAPER, RED_KEY, GOLD_KEY, el, place, text, glass, icon, key, safe, fit} from './kit.js'
import {P, buzz, onLayout} from './screen.js'
import {grab, onGround, onCamera} from './touch.js'
import {learnFaces, fetchAhead, mug} from './figure.js'
import * as table from './table.js'
import * as keys from './keys.js'
import * as near from './near.js'
import * as hand from './hand.js'
import * as stage from './stage.js'
import * as sheets from './sheets.js'
import * as ask from './ask.js'
import * as scheme from './scheme.js'
import * as line from './line.js'

let S = null, on = false
// Looking at the table instead of the cards, the own hand up to read, reactions in sight.
// Looking at the own secret cards: those of the villain, or the Super Hero cards.
let secret = false
let peek = false, up = false, moods = false, joker = false, camera = -1, handed = ''
let aim = null, stood = {}, beat = '', learnt = +(line.recall('turns') || 0)
const phone = $('phone'), say = $('say'), head = $('head')
const DEED = {move: 'move', harm: 'attack', help: 'heroic'}

const act = k => { buzz('tap'); if (camera !== -1) camera = -1; line.send({t: 'do', k}) }
const mode = () => S.mode
const hero = () => S.hero ? S.table.heroes[S.hero.i] : null
const whose = () => S.turn && S.turn.i >= 0 ? S.table.heroes[S.turn.i] : null
const MINE = ['play', 'act', 'discard', 'pick', 'ask', 'scheme']
const mine = () => MINE.includes(S?.mode)

// ---------------------------------------------------------------- what the game says

export function update(state) {
  const before = S
  S = state
  learnFaces(S.faces)
  fetchAhead(S.soon)
  const now = S.stamp + S.mode + (S.ask?.n || '')
  if (now !== beat) {
    if (!before || before.mode !== S.mode || before.stamp !== S.stamp) { peek = up = moods = secret = false; if (before && S.mode === 'act' && before.mode === 'play') learnt++ }
    if (mine() && !(before && MINE.includes(before.mode) && before.hero?.i === S.hero?.i)) buzz(S.mode === 'discard' ? 'hit' : 'turn')
    else if (S.mode === 'discard') buzz('hit')
    if (S.mode === 'play' && S.stamp !== handed) { handed = S.stamp; line.keep('turns', learnt) }
    beat = now
    joker = false
    if (sheets.open() && !['menu', 'log', 'confirm'].includes(sheets.open())) sheets.close()
  }
  if (S.mode !== 'act' || !S.keys?.wild.have) joker = false
  if (S.table.foe && S.turn?.foe) camera = -1
  refreshAim()
  draw()
  walk()
}
export function enter() { on = true; phone.classList.add('match'); onGround(ground); onCamera(pair) }
export function leave() {
  on = false
  S = null
  stood = {}
  beat = ''
  dropAim()
  phone.classList.remove('match', 'dim', 'far', 'red', 'busy')
  hand.setHand([], {mode: 'off'}); keys.showKeys(false); keys.showFlat([]); near.hideNear(); ask.hideAsk(); scheme.hideScheme(); keys.drawPad(null)
  $('board').classList.remove('on'); $('ring').classList.remove('on')
  say.replaceChildren(); head.replaceChildren(); $('page').classList.remove('on')
  said = headed = ''
}

// Whoever has moved on the TV jumps on this table too.
function walk() {
  for (const h of S.table.heroes) {
    if (stood[h.i] !== undefined && stood[h.i] !== h.at) table.hop(h.fig, stood[h.i], h.at)
    stood[h.i] = h.at
  }
}

// ---------------------------------------------------------------- what is in sight

function draw() {
  if (!on || !S) return
  const m = mode(), schemes = !peek && (m === 'scheme' || secret), red = m === 'villain' || m === 'discard' || schemes && !!S.lead, quiet = ['wait', 'villain', 'watch', 'opening', 'end'].includes(m) && !peek && !schemes
  const places = m === 'ask' && S.ask.places.length > 0, pictures = m === 'ask' && !places, seats = m === 'seat'
  const cards = (m === 'play' && !peek) || m === 'discard' || m === 'pick' || (up && !quiet) || (up && m !== 'end')
  const board = !quiet && !pictures && !seats && !schemes, turn = whose()
  phone.classList.toggle('red', red)
  phone.classList.toggle('dim', board && cards)
  phone.classList.toggle('far', !!aim?.local)
  phone.classList.toggle('busy', !!S.busy)
  table.setRed(red)
  $('board').classList.toggle('on', board); $('ring').classList.toggle('on', !quiet && !schemes)
  table.update(S.table, {...lit(), here: turn ? turn.at : -1, camera: aim ? -1 : camera})
  if (quiet) setStage(m, red); else stage.hide()
  // The hand
  const show = m === 'end' || m === 'opening' || seats || pictures || schemes || !S.hand ? 'off' : cards && !aim ? 'up' : 'low'
  hand.setHand(S.hand || [], {mode: show, red: m === 'discard', choosing: m === 'play' || m === 'discard' || m === 'pick'})
  // The keys
  const acting = m === 'act' && !up && !schemes, question = places ? DEED[S.ask.deed] || 'move' : ''
  if (acting) keys.drawKeys(S.keys, {held: aim?.kind, joker})
  else if (question) keys.drawKeys({[question]: {have: 1, spent: 0, ways: S.ask.places}}, {held: aim?.kind, plain: true, word: 'WÄHLEN'})
  if (!gives) keys.showKeys(acting || !!question, question ? [question] : null)
  keys.showFlat(acting ? [S.special || S.more.length ? 'special' : '', S.undo ? 'undo' : '', S.local.k ? 'local' : '', S.end.k ? 'end' : ''].filter(Boolean) : [])
  keys.faintFlat(!!aim)
  if (schemes) { ask.hideAsk(); scheme.showScheme(secret ? closer(S.lead ? S.plot : S.aid) : S.scheme, act) } else scheme.hideScheme()
  if (schemes) {} else if (pictures) ask.showAsk(S.ask); else if (seats) ask.showAsk(seatAsk()); else ask.hideAsk()
  if (!schemes) drawPage(m, places)
  drawHead(m)
  drawSay(m)
}

const closer = s => ({...s, close: () => { secret = false; draw() }})
const lit = () => {
  if (aim && !aim.local) return {go: new Map(aim.ways.map(w => [w.at, w.cost || 1])), ink: HOT[aim.joker ? 'wild' : aim.kind], now: aim.way?.at}
  if (S.mode === 'ask' && S.ask.places.length) return {go: new Map(S.ask.places.map(p => [p.at, 1])), ink: HOT[DEED[S.ask.deed] || 'move'], now: aim?.way?.at}
  return {}
}

function setStage(m, red) {
  const foe = S.table.foe
  if (m === 'end') {
    const team = S.table.heroes.filter(h => !h.out).slice(0, 4), n = team.length, many = n > 2, high = (many ? .50 : .60) * P.H, gap = many ? .19 : .23
    stage.show({red: !S.won, cast: S.won ? team.map((h, i) => ({fig: h.fig, x: .5 + (i - (n - 1) / 2) * gap, y: many ? .80 : .90, high})) : [{fig: foe.fig, x: .5, y: .96, high: .66 * P.H}]})
  } else if (m === 'opening') stage.show({red: false, cast: []})
  else if (red || S.lead && !hero()) stage.show({red: true, cast: [{fig: foe.fig, x: .5, y: .97, high: .645 * P.H}]})
  else { const h = whose() || hero(); stage.show({red: false, cast: h ? [{fig: h.fig, x: .5, y: .97, high: .645 * P.H}] : []}) }
}

// ---- the line of words above
let said = ''
function drawSay(m) {
  let words = '', small = '', ink = PAPER, soft = SOFT, top = 17, size = 27, sign = ''
  const turn = whose(), foe = S.table.foe.name
  if (aim) {
    words = aim.way ? aim.way.name : aim.kind === 'move' ? 'WOHIN?' : aim.ways.length ? (aim.kind === 'attack' ? 'WEN?' : 'WAS?') : 'KEIN ZIEL'
    small = !aim.ways.length ? why(aim.kind) : aim.way?.note ? aim.way.note : aim.sticky ? (aim.local ? 'ZIEL ANTIPPEN' : 'ORT ANTIPPEN') : aim.way ? (aim.kind === 'move' && S.mode === 'act' ? (aim.way.cost > 1 ? `${aim.way.cost} SCHRITTE` : '1 SCHRITT') : 'LOSLASSEN = ' + {attack: 'ZUSCHLAGEN', heroic: 'HELDENTAT', move: 'WÄHLEN', wild: 'WÄHLEN'}[aim.kind]) : 'DAUMEN SCHIEBEN'
    soft = aim.kind === 'move' && aim.way ? HOT.move : SOFT; top = 10
  } else if (warn) { words = `NOCH ${warn} ÜBRIG`; small = holding ? 'WEITER HALTEN = TROTZDEM BEENDEN' : 'HALTEN = TROTZDEM BEENDEN'; soft = PINK; top = 10 }
  else if (secret) { const s = S.lead ? S.plot : S.aid; words = s.title; small = s.words; top = 10 }
  else if (m === 'play') { if (peek) words = ''; else { words = 'WÄHL EINE KARTE'; if (learnt < 3) { small = 'HOCHZIEHEN SPIELT SIE AUS · HALTEN = LESEN'; top = 12 } } }
  else if (m === 'act') { if (joker) { words = 'JOKER'; small = 'WOFÜR SETZT DU IHN EIN?'; soft = HOT.wild; top = 10 } else if (learnt < 3 && !up) { small = 'TASTE HALTEN · SCHIEBEN · LOSLASSEN'; top = -8 } }
  else if (m === 'discard') { words = 'WIRF 1 KARTE AB'; small = S.ask.out ? 'LETZTE KARTE: DANN BIST DU K.O.' : S.ask.steps > 1 ? `KARTE ${S.ask.step} VON ${S.ask.steps}` : `${foe} TRIFFT DICH`; soft = PINK; top = 10 }
  else if (m === 'pick' || m === 'ask') { words = S.ask.title; small = S.ask.from || (S.ask.places.length ? 'LEUCHTENDEN ORT ANTIPPEN' : ''); top = small ? 10 : 17 }
  else if (m === 'seat') { words = 'WEN SPIELST DU?'; small = 'HOCHZIEHEN NIMMT IHN'; top = 10 }
  else if (peek) words = ''
  else if (m === 'scheme') { words = S.scheme.title; small = S.scheme.words; soft = GOLD; top = 10 }
  else if (m === 'wait') { words = `${turn.name} IST DRAN`; small = S.turn.by; top = small ? 10 : 17 }
  else if (m === 'villain') { words = `${foe} IST DRAN`; ink = '#ffd0c9'; small = S.turn.by }
  else if (m === 'opening') words = 'DER TISCH WIRD GEDECKT'
  else if (m === 'watch') words = 'WIEDERHOLUNG'
  const now = [words, small, ink, soft, top, P.W, sign].join('|')
  if (now === said) return
  said = now
  say.replaceChildren()
  const room = P.W - 2 * (P.M + 178)
  if (words) fit(text(say, 't shade', safe(words), `left:50%;transform:translateX(-50%);top:${top}px;color:${ink}`), size, room)
  if (small) fit(text(say, 't shade', safe(small), `left:50%;transform:translateX(-50%);top:${top + size + 3}px;color:${soft}`), 14.5, room)
}
const why = kind => kind === 'move' ? 'HIER KOMMST DU NICHT WEG' : kind === 'attack' ? 'HIER IST NIEMAND, DEN DU TREFFEN KANNST' : 'HIER GIBT ES NICHTS ZU TUN'

// ---- who this phone plays, and the keys at the top
let headed = ''
const ROLES = {scheme: 'DU BIST DRAN', play: 'DU BIST DRAN', act: 'DU BIST DRAN', discard: 'SCHADEN', pick: 'DU BIST DRAN', ask: 'DU BIST DRAN', villain: 'SCHURKENZUG', wait: 'GLEICH DRAN', opening: 'GLEICH GEHT ES LOS', watch: ''}
function drawHead(m) {
  const h = hero(), eye = ['play', 'wait', 'villain', 'scheme'].includes(m) && !up && !secret, own = S.lead ? S.plot : S.aid?.cards.length ? S.aid : null, all = m === 'ask' && !S.alone && !whose(), now = [m, all, h?.fig, S.hero?.bot, S.hero?.for, eye, peek, moods, up, secret, !!own, S.lead, P.W, P.M].join()
  if (now === headed) return
  headed = now
  head.replaceChildren()
  if (h && m !== 'end' && m !== 'seat') {
    const e = place(el('who', head), P.M, 12, 158, 40)
    glass(e, 158, 40, {cut: [10, 0, 10, 0], solid: .8})
    e.appendChild(mug(h.fig, 40, {line: null}))
    fit(text(e, 't shade', safe(h.name), 'left:49px;top:5px'), 18, 102)
    const role = all ? 'IHR ENTSCHEIDET' : S.hero.bot ? 'BOT SPIELT' : S.hero.for ? 'DU VERTRITTST' : ROLES[m]
    text(e, 't', role, `left:48px;top:23px;font-size:12.5px;color:${m === 'discard' || m === 'villain' ? '#ff8478' : ['play', 'act', 'pick', 'ask'].includes(m) ? GOLD : SOFT}`)
    grab(e, {tap: () => { up = !up; hand.lower(); draw() }})
  }
  else if (S.lead && !['end', 'seat'].includes(m)) {
    const e = place(el('who', head), P.M, 12, 158, 40)
    glass(e, 158, 40, {cut: [10, 0, 10, 0], solid: .8, line: '#a5443f'})
    e.appendChild(mug(S.table.foe.fig, 40, {line: null}))
    fit(text(e, 't shade', safe(S.table.foe.name), 'left:49px;top:5px'), 18, 102)
    text(e, 't', m === 'villain' || mine() ? 'DU BIST DRAN' : 'DU SPIELST IHN', 'left:48px;top:23px;font-size:12.5px;color:#ff8478')
  }
  let x = P.W - P.M - 46
  const round = (sign, tap) => {
    const e = place(el('round', head), x, 12, 46, 40, icon(sign, 22, 1.9))
    glass(e, 46, 40, {cut: [0, 10, 0, 10], solid: .8})
    e.innerHTML = icon(sign, 22, 1.9)
    grab(e, {tap: () => { buzz('tick'); tap() }})
    x -= 54
  }
  if (m !== 'end') round('menu', menu)
  if (own && !up && !['end', 'seat', 'scheme'].includes(m)) round('lock', () => { secret = !secret; if (secret) peek = false; draw() })
  if (eye) round(peek ? 'cards' : 'table', () => { peek = !peek; hand.lower(); if (!peek && camera !== -1) lookAt(-1); draw() })
  if (up) round('close', () => { up = false; draw() })
}

// ---- keys that only some moments have
function drawPage(m, places) {
  const root = $('page')
  if (['ask', 'seat'].includes(m) && !places) return
  const now = [m, S.skip, S.back, moods, peek, up, S.next, S.why, (places || m === 'pick') && S.ask.n, P.W, P.H, S.moods?.join()].join('|')
  if (root.dataset.now === now && root.classList.contains('on')) return
  root.dataset.now = now
  root.replaceChildren()
  root.classList.add('on')
  const right = (w, h, y, word, look) => key(root, P.W - P.M - w, P.H - y, w, h, word, look)
  if (S.skip && !up) grab(right(132, 48, 66, 'WEITER', m === 'villain' ? {...RED_KEY, size: 23} : {size: 23}), {tap: () => act(S.skip)})
  else if (S.back && !up) grab(right(172, 48, 66, 'SELBST SPIELEN', {...GOLD_KEY, size: 21}), {tap: () => act(S.back)})
  if ((m === 'wait' || moods) && S.moods && !peek && !up) drawMoods(root)
  // Cards out of the hand, or none of them.
  if (m === 'pick') { const n = S.ask.plain.length, w = Math.min(200, (P.W - 2 * P.M) / Math.max(1, n) - 10); S.ask.plain.forEach((p, i) => grab(key(root, P.W / 2 - n * (w + 10) / 2 + 5 + i * (w + 10), 66, w, 38, safe(p.name), {size: 17}), {tap: () => act(p.k)})) }
  if (places) S.ask.plain.forEach((p, i) => grab(key(root, P.M, P.H - 58 - i * 47, 150, 40, safe(p.name), {size: 18}), {tap: () => act(p.k)}))
  if (m === 'end') {
    fit(text(root, 't shade', safe(S.title), `left:50%;transform:translateX(-50%);top:6px;color:${S.won ? GOLD : '#ff8478'}`), 74, P.W - 2 * P.M)
    fit(text(root, 't shade', safe(S.why), `left:50%;transform:translateX(-50%);top:78px;color:${SOFT}`), 16, P.W - 2 * P.M)
    // A large team needs the whole width: then all keys are in one row below it.
    const low = S.won && S.table.heroes.filter(h => !h.out).length > 2 && S.leave.includes('team')
    if (S.next) grab(right(186, low ? 44 : 50, low || !S.leave.includes('team') ? 56 : 112, safe(S.next), {...GOLD_KEY, size: 23}), {tap: () => act('next')})
    if (S.leave.includes('team')) grab(key(root, P.W - P.M - (low ? 340 : 186), P.H - (low ? 56 : 54), low ? 142 : 186, low ? 44 : 40, 'NEUES TEAM', {size: 18}), {tap: () => act('team')})
    if (S.leave.includes('menu')) grab(key(root, P.M, P.H - (low ? 56 : 54), 150, low ? 44 : 40, 'HAUPTMENÜ', {size: 18}), {tap: () => act('menu')})
  }
}

const MOODS = ['SUPER!', 'HILFE!', 'STOPP!', 'LOS!']
function drawMoods(root) {
  MOODS.forEach((word, i) => {
    const z = 62, e = place(el('mood', root), P.W - P.M - z - (i % 2) * (z + 10), P.H - 176 + Math.floor(i / 2) * (z + 14) - (S.skip || S.back ? 62 : 0), z, z)
    e.innerHTML = `<u style="background-image:url(/media/${S.moods[i]})"></u><s></s><b class="t">${word}</b>`
    grab(e, {tap: () => { buzz('tap'); line.send({t: 'mood', n: i}); e.animate([{transform: 'scale(1)'}, {transform: 'scale(1.22) rotate(-4deg)'}, {transform: 'scale(1)'}], {duration: 300, easing: 'ease-out'}); if (moods) { moods = false; setTimeout(draw, 320) } }})
  })
}

function menu() {
  const rows = [], has = name => S.menu?.includes(name)
  rows.push(['book', 'PROTOKOLL', '', () => line.send({t: 'log'})])
  if (S.moods) rows.push(['face', 'REAGIEREN', '', () => { moods = !moods; draw() }])
  if (has('bot')) rows.push(['bot', 'BOT SPIELT FÜR MICH', S.bot ? 'AN' : 'AUS', () => act('bot')])
  rows.push(['phone', 'WEITERES HANDY', '', () => act('code')])
  if (has('lead')) rows.push(['face', 'ICH SPIELE DEN SCHURKEN', S.lead ? 'AN' : 'AUS', () => act('lead')])
  if (has('save')) rows.push(['save', 'SPEICHERN', '', () => line.send({t: 'save'})])
  if (has('again')) rows.push(['again', 'NEU STARTEN', '', () => sheets.confirm('NEU STARTEN?', 'Gleiches Team, gleicher Gegner, alles von vorn.', 'NEU STARTEN', () => act('again'))])
  if (has('menu')) rows.push(['door', 'HAUPTMENÜ', '', () => sheets.confirm('PARTIE BEENDEN?', 'Zurück zum Hauptmenü. Ohne Speichern geht dort nur der Anfang deines letzten Zugs weiter.', 'BEENDEN', () => act('menu')), true])
  sheets.menu('MENÜ', rows)
}

const seatAsk = () => ({n: 'seat', cards: S.seats.map(s => ({...S.table.heroes[s.i], k: s.k, note: s.by || 'BOT SPIELT'})), plain: []})

// ---------------------------------------------------------------- the hand

let gives = null
hand.hands.lift = (card, part) => {
  line.send({t: 'lift', k: card?.k || '', h: Math.round(part * 100) / 100})
  say.classList.toggle('away', part > .15)
  if (mode() !== 'play') return
  const next = card?.gives && part > .25 ? card : null
  if (next === gives) return
  gives = next
  // To the left and right: what this card would bring.
  if (gives) keys.drawKeys(Object.fromEntries(['heroic', 'move', 'wild', 'attack'].map(kind => [kind, {have: gives.gives[kind] || 0, spent: 0}])), {gives: true})
  keys.showKeys(!!gives)
}
hand.hands.play = card => { gives = null; peek = up = false; say.classList.remove('away'); line.send({t: 'do', k: card.k}) }
hand.hands.read = card => { buzz('tick'); sheets.readCard(card) }
hand.hands.closed = () => sheets.close()
hand.hands.low = () => { if (aim) return; buzz('tick'); if (mode() === 'play') peek = false; else up = true; draw() }
ask.hands.look = k => line.send({t: 'aim', k})
ask.hands.choose = act
ask.hands.up = on => say.classList.toggle('away', on)
export const refuse = () => { hand.refuse(); ask.again(); scheme.again(); buzz('no'); if (aim) dropAim(); draw() }

// ---------------------------------------------------------------- aiming

// The ways of a key now: with the joker only what it can pay for.
const waysOf = kind => {
  if (S.mode === 'ask') return S.ask.places.map(p => ({...p, on: 'place'}))
  const all = S.keys[kind].ways
  return joker ? all.filter(w => w.w).map(w => ({...w, k: w.w})) : all
}
function begin(kind, x, y) {
  const ways = waysOf(kind), local = S.mode === 'act' && (kind !== 'move' || ways.some(w => w.on !== 'place'))
  aim = {kind, ways, local, joker, way: null, x, y, pushed: false, sticky: false, from: performance.now(), wide: false}
  if (local && ways.length) {
    const spots = near.showNear(S.table.places[hero().at], ways, joker ? 'wild' : kind, way => { if (aim) finish(way) })
    const n = spots.length
    aim.spots = spots.map((s, i) => ({...s, angle: n === 1 ? -Math.PI / 2 : -Math.PI / 2 + (i - (n - 1) / 2) * Math.min(1.4, 2.7 / (n - 1))}))
  } else aim.spots = ways.map(way => ({way, angle: table.wayTo(way.at), ...table.middleOf(way.at)}))
  if (ways.length === 1) choose(aim.spots[0])
}
function refreshAim() {
  if (!aim) return
  if (!['act', 'ask'].includes(S.mode) || (S.mode === 'act' && !S.keys[aim.kind])) return dropAim()
  const now = waysOf(aim.kind).map(w => w.k).join(), before = aim.ways.map(w => w.k).join()
  if (now !== before) dropAim()
}
function choose(spot) {
  if ((spot?.way || null) === aim.way) return
  aim.way = spot?.way || null
  aim.spot = spot || null
  if (aim.way) buzz('tick')
  near.markNear(aim.way)
  line.send({t: 'aim', k: aim.way?.k || ''})
}
function dropAim() {
  if (!aim) return
  if (aim.way) line.send({t: 'aim', k: ''})
  aim = null
  near.hideNear()
  keys.drawPad(null)
}
function finish(way) {
  const k = way.k
  aim.way = null
  dropAim()
  joker = false
  buzz('done')
  camera = -1
  line.send({t: 'do', k})
  draw()
}
function pad(f) {
  if (!aim || aim.sticky || !aim.ways.length) return keys.drawPad(null)
  const s = aim.spot, color = HOT[aim.joker ? 'wild' : aim.kind]
  let beam = null
  if (s && f) {
    const dx = s.x - f.x, dy = s.y - f.y, far = Math.hypot(dx, dy) || 1, stop = s.z ? s.z / 2 + 12 : 26
    beam = {from: {x: f.x + dx / far * 26, y: f.y + dy / far * 26}, to: {x: s.x - dx / far * stop, y: s.y - dy / far * stop}}
  }
  keys.drawPad({x: aim.x, y: aim.y, color, ways: aim.spots.map(o => [o.angle, o.way === aim.way]), beam})
}
keys.hands.down = (kind, f) => {
  if (S.busy || (aim && !aim.sticky)) return
  if (kind === 'wild') return
  const again = aim?.sticky && aim.kind === kind
  dropAim()
  if (again) { f.over = true; return draw() }
  buzz('tap')
  begin(kind, f.x, f.y)
  pad(f)
  draw()
}
keys.hands.move = (kind, f) => {
  if (!aim || aim.sticky || aim.kind !== kind || !aim.ways.length) return
  const dx = f.x - aim.x, dy = f.y - aim.y, far = Math.hypot(dx, dy)
  if (far > 16) {
    aim.pushed = true
    const to = Math.atan2(dy, dx)
    let best = null, least = 1.15
    for (const s of aim.spots) {
      const off = Math.abs(Math.atan2(Math.sin(to - s.angle), Math.cos(to - s.angle))) - (s === aim.spot ? .12 : 0)
      if (off < least) { least = off; best = s }
    }
    choose(best)
  } else if (aim.pushed && far < 11) choose(null)
  pad(f)
  drawAll()
}
keys.hands.up = (kind, f) => {
  if (kind === 'wild') return toggleJoker()
  if (!aim || aim.sticky || aim.kind !== kind) return
  const quick = performance.now() - aim.from < 260
  if (aim.way && (aim.pushed || aim.ways.length === 1)) return finish(aim.way)
  if (quick && !aim.pushed && aim.ways.length > 1) { aim.sticky = true; keys.drawPad(null); return draw() }
  if (!aim.ways.length) { buzz('no'); setTimeout(() => { dropAim(); draw() }, 900); return }
  dropAim()
  draw()
}
keys.hands.cancel = kind => { if (aim && !aim.sticky && aim.kind === kind) { dropAim(); draw() } }
function drawAll() { table.update(S.table, {...lit(), here: whose()?.at ?? -1, camera: -1}); drawSay(S.mode) }

function toggleJoker() {
  if (S.mode !== 'act' || !S.keys.wild.have) return buzz('no')
  joker = !joker
  buzz('tick')
  dropAim()
  draw()
}

// ---- the flat keys
let warn = '', holding = 0
keys.hands.special = () => sheets.special(S.special, S.more, act)
keys.hands.undo = () => act(S.undo)
keys.hands.local = () => sheets.local(S.local, S.end.left, act)
keys.hands.end = () => { if (!S.end.left) act(S.end.k); else { warn = S.end.left; drawSay(S.mode); setTimeout(() => { if (!holding) { warn = ''; if (S) drawSay(S.mode) } }, 1500) } }
keys.hands.flatDown = (name, f) => {
  if (name !== 'end' || !S.end.left) return
  const e = keys.flatKey('end'), k = S.end.k
  e.classList.add('fills')
  setTimeout(() => { if (holding) { warn = S?.end?.left || ''; if (S) drawSay(S.mode) } }, 160)
  holding = setTimeout(() => { stopHold(); f.over = true; warn = ''; buzz('done'); act(k) }, 900)
}
keys.hands.flatUp = name => { if (name === 'end' && holding) { stopHold(); setTimeout(() => { if (!holding && warn) { warn = ''; if (S) drawSay(S.mode) } }, 900) } }
function stopHold() { clearTimeout(holding); holding = 0; keys.flatKey('end').classList.remove('fills') }

// ---------------------------------------------------------------- looking around

function lookAt(at) {
  camera = at
  line.send({t: 'view', at})
  table.look(at)
}
table.hands.tap = i => {
  if (!S) return
  const way = i >= 0 && (aim && !aim.local ? aim.ways : S.mode === 'ask' ? S.ask.places : []).find(w => w.at === i)
  if (way) { if (aim) return finish(way); return act(way.k) }
  if (aim) { dropAim(); return draw() }
  if (up) { up = false; return draw() }
  if (S.mode === 'play' && !peek) return
  buzz('tick')
  lookAt(camera === i ? -1 : i)
  if (!mine() && i >= 0) sheets.readPlace(S.table.places[i])
}
table.hands.hold = i => {
  if (!S || aim || (S.mode === 'play' && !peek)) return
  buzz('tick')
  if (i < 0) sheets.readFoe(S.table.foe, S.table.missions); else sheets.readPlace(S.table.places[i])
}
table.hands.drop = () => sheets.close()
// To the neighbour that lies where the finger goes.
table.hands.swipe = f => {
  if (!S || camera < 0 || !mine() || aim) return
  const n = S.table.places.length, from = table.middleOf(camera)
  const [next] = [1, n - 1].map(step => { const to = (camera + step) % n, m = table.middleOf(to), x = m.x - from.x, y = m.y - from.y; return {to, fits: (x * f.dx + y * f.dy) / Math.hypot(x, y)} }).sort((a, b) => b.fits - a.fits)
  if (next.fits <= 0) return
  buzz('tick')
  lookAt(next.to)
}
const ground = {table: true, tap: () => {
  if (!on || !S) return
  if (aim) { dropAim(); draw() } else if (up) { up = false; draw() } else if (camera !== -1) { buzz('tick'); lookAt(-1) } else hand.lower()
}, end: f => { if (on && Math.hypot(f.dx, f.dy) > 34) table.hands.swipe(f) }}

let turned = {x: 0, y: 0, z: 1}, sending = 0
const pair = {
  begin: () => { if (aim) { dropAim(); draw() } },
  turn: by => {
    if (!on || !mine()) return
    turned.x += by.x; turned.y += by.y; turned.z *= by.zoom
    if (sending) return
    sending = setTimeout(() => {
      sending = 0
      line.send({t: 'turn', x: Math.round(turned.x * 13) / 10, y: Math.round(turned.y * 13) / 10, z: Math.round(turned.z * 1000) / 1000})
      turned = {x: 0, y: 0, z: 1}
    }, 33)
  }
}

onLayout(() => { said = headed = ''; if (on && S) { dropAim(); draw() } })

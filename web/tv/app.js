// The phone as the controller of the game on the TV: what the game says decides which page is in sight.
import {$, GOLD, GOLD_KEY, SOFT, PAPER, el, place, text, glass, icon, key, safe, fit} from './kit.js'
import {P, isApp, isApple, canFill, buzz, onLayout} from './screen.js'
import {grab, onGround} from './touch.js'
import {learnFaces} from './figure.js'
import * as stage from './stage.js'
import * as line from './line.js'
import * as match from './match.js'
import * as choose from './choose.js'
import * as sheets from './sheets.js'
import * as scheme from './scheme.js'

const root = $('page'), phone = $('phone')
let S = null, shown = '', words = null, later = 0, seenOnce = line.recall('ready') === '1'
const MINE = ['play', 'act', 'discard', 'pick', 'ask', 'scheme']

// ---------------------------------------------------------------- which page

function turnTo(name) {
  if (shown === name) return
  if (shown === 'match') match.leave()
  if (shown === 'choose') choose.leave()
  if (!['match', 'choose'].includes(name)) { root.replaceChildren(); root.classList.add('on'); phone.classList.remove('red') }
  sheets.close()
  if (name !== 'deal') scheme.hideScheme()
  shown = name
  if (name === 'match') { root.replaceChildren(); match.enter() }
  if (name === 'choose') { root.replaceChildren(); choose.enter() }
  if (!['match', 'choose'].includes(name)) onGround({})
}

line.on('state', state => {
  clearTimeout(later)
  const before = S
  S = state
  words = null
  // His own action still shows on the TV: the page stays for a moment, it would only flicker.
  if (state.page === 'match' && before?.page === 'match' && MINE.includes(before.mode) && !MINE.includes(state.mode) && state.mode !== 'end') {
    later = setTimeout(show, 480)
    return
  }
  show()
})

function show() {
  phone.classList.remove('lost')
  if (words) return plate(...words)
  if (!S) return
  if (S.page === 'match') { turnTo('match'); return match.update(S) }
  if (['home', 'team', 'foe'].includes(S.page)) { turnTo('choose'); choose.update(S); return choose.refreshSheets() }
  if (S.page === 'hello') return hello()
  if (S.page === 'deal') return deal()
  if (S.page === 'code') return plate('WEITERES HANDY?', 'Scanne den Code am Fernseher. Bis zu vier können mitspielen.', 'WEITER', () => line.send({t: 'do', k: 'code/off'}))
  if (S.page === 'paused') return plate('AM PC IST EIN FENSTER OFFEN', 'Danach geht es hier weiter.', S.close ? 'SCHLIESSEN' : '', () => line.send({t: 'do', k: S.close}))
  plate('GLEICH GEHT ES LOS', '')
}

// Before a Super Villain match: the villain chooses on his phone, all others look at the TV.
function deal() {
  const send = k => line.send({t: 'do', k})
  if (!S.scheme) return plate(S.title, S.words, S.next ? 'SPIELEN' : '', () => send(S.next))
  turnTo('deal')
  stage.show({red: true, cast: []})
  phone.classList.add('red')
  scheme.showScheme(S.scheme, send)
}

// Only words on the empty stage, and perhaps a key.
function plate(title, more, word, action) {
  const now = [title, more, word, P.W, P.H].join('|')
  if (shown === now) return
  turnTo(now)
  root.replaceChildren()
  stage.show({red: false, cast: []})
  const y = P.H * .30
  fit(text(root, 't shade', safe(title), `left:50%;transform:translateX(-50%);top:${y}px`), 40, P.W - 2 * P.M)
  if (more) text(root, 'read shade', safe(more), `left:${P.W / 2 - 230}px;width:460px;top:${y + 52}px;text-align:center;font-size:17px;line-height:1.4;color:${SOFT}`)
  if (word) grab(key(root, P.W / 2 - 95, P.H * .62, 190, 50, word, {...GOLD_KEY, size: 26}), {tap: () => { buzz('tap'); action() }})
}

// ---------------------------------------------------------------- the first time

function ready() {
  seenOnce = true
  line.keep('ready', '1')
  line.send({t: 'ready'})
}
function hello() {
  if (seenOnce || isApp || !(isApple || canFill)) return ready()
  if (shown === 'hello' + P.W) return
  turnTo('hello' + P.W)
  stage.show({red: false, cast: []})
  const middle = (words, y, size, color) => fit(text(root, 't shade', words, `left:50%;transform:translateX(-50%);top:${y}px;color:${color}`), size, P.W - 2 * P.M)
  if (!isApple) {
    middle('DEIN HANDY IST VERBUNDEN', P.H * .26, 40, PAPER)
    middle('EINMAL ANTIPPEN, DANN HAST DU DAS GANZE BILD', P.H * .26 + 48, 17, SOFT)
    return grab(key(root, P.W / 2 - 110, P.H * .52, 220, 60, 'LOS GEHT’S', {...GOLD_KEY, size: 32}), {tap: () => { buzz('done'); ready() }})
  }
  const y = Math.max(16, P.H / 2 - 158)
  middle('DEIN HANDY IST VERBUNDEN', y, 36, PAPER)
  middle('EINMAL EINRICHTEN, DANN IST ES WIE EINE APP', y + 42, 17, SOFT)
  const steps = [['share', 'TEILEN', 'im Browser antippen'], ['plus', 'ZUM HOME-BILDSCHIRM', 'in der Liste wählen'], ['tv', 'VOM SYMBOL STARTEN', 'ganzes Bild, ohne Leiste']], w = Math.min(206, (P.W - 2 * P.M) / 3 - 12)
  steps.forEach(([sign, word, sub], i) => {
    const e = place(el('', root), P.W / 2 - 1.5 * w - 12 + i * (w + 12), y + 82, w, 146)
    e.style.position = 'absolute'
    glass(e, w, 146, {cut: [16, 0, 16, 0], solid: .88})
    text(e, 't', i + 1, `left:16px;top:12px;font-size:25px;color:${GOLD}`)
    text(e, '', icon(sign, 56, 1.5), `left:${w / 2 - 28}px;top:22px;color:#d9f1ff`)
    fit(text(e, 't', word, 'left:0;right:0;top:92px;text-align:center'), 18.5, w - 12)
    text(e, 'read', sub, `left:0;right:0;top:115px;text-align:center;font-size:12.5px;color:${SOFT}`)
  })
  grab(key(root, P.W / 2 - 158, y + 256, 150, 44, 'FERTIG', {...GOLD_KEY, size: 23}), {tap: () => { buzz('done'); ready() }})
  grab(key(root, P.W / 2 + 8, y + 256, 150, 44, 'SPÄTER', {size: 21}), {tap: () => { buzz('tap'); ready() }})
}

// ---------------------------------------------------------------- everything else the game says

line.on('list', m => choose.learnList(m))
line.on('no', () => { scheme.again(); if (shown === 'match') match.refuse(); else buzz('no') })
line.on('note', m => note(m.text))
line.on('log', m => { learnFaces(m.faces); sheets.log(m.turns) })
line.on('open', () => phone.classList.remove('lost'))
line.on('away', () => { phone.classList.add('lost'); if (!S && !words) { words = ['SPIEL NICHT GEFUNDEN', 'Läuft es am PC, und ist das Handy im selben WLAN? Ich suche weiter.']; show() } })
line.on('closed', reason => {
  S = null
  words = {
    code: ['NEUER CODE NÖTIG', 'Öffne am PC den TV-Modus und scanne den Code mit der Handykamera.'],
    full: ['VIER HANDYS SIND SCHON DABEI', 'Am PC kannst du im TV-Modus einen neuen Code machen.'],
    off: ['TV-MODUS IST AUS', 'Sobald er am PC wieder an ist, geht es hier weiter.'],
    elsewhere: ['HIER IST PAUSE', 'Der Controller ist auf diesem Handy noch einmal offen.', 'HIER SPIELEN', () => { words = null; line.takeBack() }]
  }[reason]
  show()
})

choose.onSay(note)
let fading = 0
function note(words_) {
  const e = $('note')
  e.replaceChildren()
  const box = el('t shade', e, safe(words_))
  box.style.fontSize = '18px'
  e.classList.add('on')
  clearTimeout(fading)
  fading = setTimeout(() => e.classList.remove('on'), 2600)
}
onLayout(() => { if (shown && !['match', 'choose', 'deal'].includes(shown)) { shown = '-'; show() } })
Promise.all([document.fonts.load('18px Comic'), document.fonts.load('18px Read')]).catch(() => {}).finally(() => { if (!S && !words) { words = ['VERBINDE …', '']; show(); words = null } line.start() })

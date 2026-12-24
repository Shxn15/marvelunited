'use strict'

// The PC owns the game. A button can only send a number from the current view.
const app = document.querySelector('#app')
const overlay = document.querySelector('#overlay')
const statusBar = document.querySelector('#status')
const notice = document.querySelector('#notice')
const labels = {move:'Bewegung', heroic:'Heldentat', attack:'Angriff', wild:'Joker', special:'Spezial'}
const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;', "'":'&#39;'}[c]))
const clean = text => esc(text.replace(/\[\/?(?:b|i|color(?:=#[\da-f]+)?)\]/gi, ''))
const img = (key, cls = '', lazy = false) => `<img class="${cls}" alt="" draggable="false" ${lazy?'loading="lazy"':''} src="/media/${encodeURIComponent(key)}">`
const sticker = s => img(s+'_sticker','sticker')
const command = id => Number.isInteger(id) && id >= 0 ? `data-cmd="${id}"` : 'disabled'
const button = (text, attr, cls = 'paper') => `<button type="button" class="btn ${cls}" ${attr}>${text}</button>`
const action = (name, text, cls = 'paper') => button(text, `data-action="${name}"`, cls)
const wait = ms => new Promise(resolve => setTimeout(resolve, ms))
let state, sending = false, filter = '', favorites = false, symbol = '', alternate = false
let touch, toastTimer, poll, pendingRevision = -1
// After pairing the PC may be running a new game that counts from the start again.
let fresh = true

function toast(text) {
  clearTimeout(toastTimer)
  notice.textContent = text
  notice.hidden = false
  toastTimer = setTimeout(() => { notice.hidden = true }, 2000)
}

function disconnect(message) {
  statusBar.hidden = !message
  statusBar.textContent = message
  if (message) cancelGesture()
}

async function request(path, options = {}) {
  const controller = new AbortController()
  const timer = setTimeout(() => controller.abort(), 9500)
  if (!options.method) poll = controller
  try {
    const res = await fetch(path, {cache:'no-store', signal:controller.signal, ...options})
    if (res.status === 403) throw Error('unpaired')
    if (res.status === 409) throw Error('stale')
    if (!res.ok) throw Error('offline')
    return res.status === 204 ? null : await res.json()
  } finally {
    clearTimeout(timer)
    if (poll === controller) poll = null
  }
}

async function connect() {
  let ticket = location.hash.slice(1)
  let known = new URLSearchParams(location.search).get('k')
  let delay = 300
  for (;;) {
    try {
      if (ticket) {
        const answer = await request('/pair', {method:'POST', headers:{'X-TV':'1','X-Ticket':ticket}})
        ticket = ''
        // The address stays valid, so that an icon on the home screen finds its way back.
        known = answer?.key ?? known
        history.replaceState(null, '', known ? '/?k=' + known : '/')
        fresh = true
      }
      const next = await request('/state/' + (fresh ? -1 : state.rev))
      disconnect('')
      delay = 300
      if (next && (fresh || next.rev > state.rev)) {
        fresh = false
        const sameScreen = state?.page === next.page
        cancelGesture()
        closeOverlay()
        if (!sameScreen) { filter = ''; favorites = false }
        state = next
        pendingRevision = -1
        symbol = ''
        alternate = false
        render(sameScreen)
        askInstall()
      }
    } catch (err) {
      if (err.message === 'unpaired' && known && ticket !== known) {
        // An icon on the home screen, or a PC that has been started again.
        ticket = known
        await wait(delay)
        delay = Math.min(delay*1.6, 3000)
        continue
      }
      if (err.message === 'unpaired') {
        disconnect('Bitte am PC „TV-Modus“ öffnen und den neuen QR-Code scannen.')
        return
      }
      if (document.hidden) {
        await new Promise(resolve => document.addEventListener('visibilitychange', resolve, {once:true}))
      } else {
        disconnect('Verbindung unterbrochen · Verbinde erneut …')
        await wait(delay)
        delay = Math.min(delay*1.6, 3000)
      }
    }
  }
}

async function send(id) {
  if (sending || fresh || pendingRevision === state.rev || !statusBar.hidden || !(id >= 0)) return
  const rev = state.rev
  sending = true
  pendingRevision = rev
  document.body.classList.add('sending')
  closeOverlay()
  try {
    if (navigator.vibrate && navigator.userActivation?.isActive) navigator.vibrate(12)
    await request(`/do/${rev}/${id}`, {method:'POST', headers:{'X-TV':'1'}})
  } catch (err) {
    // A lost response may have been committed. Never replay a swipe automatically.
    pendingRevision = -1
    if (err.message === 'stale') toast('Spielstand hat sich geändert.')
    else if (state.rev === rev) toast('Eingabe nicht bestätigt. Bitte Spielstand prüfen.')
    if (state.rev === rev) render(true)
  } finally {
    sending = false
    document.body.classList.remove('sending')
  }
}

// Without the address bar the phone has room for the whole table. Android fills the screen on
// a tap (a browser allows it only then), an iPhone only from its home screen.
const apple = 'standalone' in navigator
const install = document.querySelector('#install')
let asked = false

function fillScreen() {
  const page = document.documentElement
  if (apple || !page.requestFullscreen || document.fullscreenElement || !matchMedia('(pointer:coarse)').matches) return
  page.requestFullscreen({navigationUI:'hide'}).catch(() => {})
}

function askInstall() {
  if (asked || !apple || navigator.standalone || !matchMedia('(pointer:coarse)').matches) return
  asked = true
  install.innerHTML = `<section class="modal" role="dialog" aria-modal="true" aria-label="Vollbild">
    <div class="dialog-top"><h2>Vollbild auf dem iPhone</h2>${button('Später','data-install="later"')}</div>
    <p class="line">1. Tippe im Browser auf <b>Teilen</b> (Quadrat mit Pfeil). Fehlt es, steckt es hinter den drei Punkten.</p>
    <p class="line">2. Wähle <b>Zum Home-Bildschirm</b> und <b>Hinzufügen</b>.</p>
    <p class="line">3. Öffne ab jetzt das Symbol <b>Marvel United</b>.</p></section>`
  install.hidden = false
}
install.addEventListener('click', e => {
  if (e.target === install || e.target.closest('[data-install]')) install.hidden = true
})
document.addEventListener('click', e => { if (e.target.type !== 'search') fillScreen() }, true)

function render(keepScroll = false) {
  const oldScroll = keepScroll ? app.querySelector('.grid')?.scrollTop : 0
  const page = state.page
  document.body.dataset.page = page
  if (page === 'heroes' || page === 'foes') {
    app.innerHTML = roster()
    filterItems()
    app.querySelector('.grid').scrollTop = oldScroll || 0
    return
  }
  if (page === 'paused' || page === 'loading') {
    const title = page === 'paused' ? 'Menü am PC geöffnet' : 'Partie wird geladen …'
    app.innerHTML = `<div class="center">${img('logo','big-logo')}<h1>${title}</h1></div>`
    return
  }
  if (page === 'end') {
    app.innerHTML = `<div class="center">${img('logo','big-logo')}<h1>${state.points!=null ? esc(state.rank) : state.won?'Sieg!':'Niederlage'}</h1>
      <p>${esc(state.prompt)}</p>${button('Neues Team',command(state.back),'primary')}</div>`
    return
  }
  const inHand = page === 'discard' || (page === 'hand' && !alternate) || (page === 'board' && alternate)
  const view = inHand ? hand() : (page === 'choice' && !mapChoice() ? choices() : board())
  app.innerHTML = `<div class="play">${header(inHand)}${view}</div>`
}

function roster() {
  const foes = state.page === 'foes'
  const size = state.size
  const mode = state.mode ? button(esc(state.mode.name),command(state.mode.cmd)) : ''
  const team = Array.from({length:size}, (_,i) => {
    const who = state.team[i]
    if (!who) return `<span class="slot empty">${i+1}</span>`
    return `<button class="slot" ${command(who.cmd)} aria-label="${esc(who.name)} entfernen">${img(who.image)}<b>${i+1}</b></button>`
  }).join('')
  const tiles = state.items.map((item, i) => {
    const picked = foes ? item.id === state.selected : item.order > 0
    return `<button class="tile" data-index="${i}" aria-pressed="${picked}" ${command(item.cmd)}>
      <span class="photo">${img(item.image, '', true)}
        ${picked?`<b>${foes?'✓':item.order}</b>`:''}${item.favorite?'<i>★</i>':''}</span>
      <span>${esc(item.name)}</span></button>`
  }).join('')
  const sizes = state.sizes.map((id,i)=>button(i+2,command(id)+` aria-pressed="${size===i+2}"`,size===i+2?'primary':'paper')).join('')
  return `<section class="setup">
    <header>${img('logo','logo')}<div class="heading"><small>TV-MODUS &nbsp; / &nbsp; ${foes?'02':'01'} VON 02</small>
      <h1>${foes?'Schurken wählen':'Helden wählen'}</h1></div>
      ${foes?action('back','‹ Team'):`<div class="sizes" aria-label="Teamgröße">${sizes}</div>`}</header>
    <div class="tools"><input type="search" autocapitalize="off" autocomplete="off" spellcheck="false"
      placeholder="${foes?'Schurken':'Helden'} suchen …" aria-label="Suchen" value="${esc(filter)}">
      ${button('★',`data-action="favorite" aria-label="Favoriten" aria-pressed="${favorites}"`,'star')}
      <span id="matches"></span>${!foes?button('Zufall',command(state.random)):mode}</div>
    <div class="grid">${tiles}<p class="empty-note" hidden>Keine Treffer. Ändere die Suche oder den Favoritenfilter.</p></div>
    <footer>${foes?`<button class="opponent" data-action="foe-info">${face(state.info, true)}
        <span><small>${esc(state.info.health)}</small>${esc(state.info.name)} &nbsp; ⓘ</span></button>`:
      `<div class="team">${team}</div><div class="order"><small>Zugfolge</small>${state.team.length} / ${size}</div>`}
      ${button(foes?'Spielen »':'Weiter »',command(state.next),'primary next')}
    </footer></section>`
}

function filterItems() {
  const normalize = s => s.toLowerCase().replace(/[-_ '’]/g,'')
  const query = normalize(filter)
  let count = 0
  app.querySelectorAll('.tile').forEach(tile => {
    const item = state.items[tile.dataset.index]
    tile.hidden = (favorites && !item.favorite) ||
      ![item.name,item.id,...item.alias].some(name => normalize(name).includes(query))
    if (!tile.hidden) count++
  })
  app.querySelector('#matches').textContent = count + ' / ' + state.items.length
  app.querySelector('.empty-note').hidden = count > 0
}

function face(actor, enemy = false) {
  return `<span class="face">${img(actor.image,'portrait')}${img('portrait_frame_'+(enemy||actor.warm?'ruby':'arctic'),'frame')}</span>`
}

function header(inHand) {
  const h = state.hero, f = state.foe
  const turn = h || f
  const change = !state.picking && (state.page === 'hand' || state.page === 'board')
  return `<header class="gamebar">
    <div class="player">${face(turn,!h)}<span><small>${!h?'TV-MODUS':state.page==='discard'?'Schaden':state.page==='choice'?'Entscheidung':'Am Zug'}</small>${esc(turn.name)}</span></div>
    ${h?`<div class="piles"><small>Hand · Deck</small>${h.hand} &nbsp; / &nbsp; ${h.deck}</div>`:''}
    <div class="nav">${change?action('toggle',inHand?'Brett':'Hand'):''}${state.undo>=0?button('↶ Zurück',command(state.undo)):''}
      ${action('log','Verlauf')}</div>
    ${h?`<div class="enemy"><span><small>${f.six||f.immortal?'':`${f.hp} LP · `}${f.plans} Pläne</small>${esc(f.name)}${state.points!=null?' · '+state.points+' Pkt.':''}</span>${face(f,true)}</div>`:''}
  </header>`
}

function hand() {
  const discarding = state.page === 'discard'
  const readOnly = state.page === 'board'
  const verb = discarding ? 'Abwerfen' : state.picking ? 'Auswählen' : 'Ausspielen'
  let title = readOnly ? 'Deine Hand' : state.prompt || 'Welche Karte spielst du?'
  if (discarding) title = `Schaden · ${state.step} abwerfen ${state.danger?'· K.O. droht':''}`
  const fan = state.hand.map((c,i) => {
    const delta = i - (state.hand.length-1)/2
    const a = delta * Math.min(5, 32/Math.max(1,state.hand.length-1))
    return `<button type="button" class="card" data-index="${i}" aria-label="${esc(c.name)}" style="--tilt:${a}deg;--rise:${Math.abs(a)*.23}vh">
      ${img(c.image,'front')}<span class="substitute">${esc(c.name)}<span>${c.symbols.map(sticker).join('')}</span></span></button>`
  }).join('')
  const hint = readOnly?'Zum Lesen gedrückt halten':state.picking?`Antippen zum ${verb} · Halten zum Lesen`:'Halten zum Lesen · Zum Ausspielen nach oben wischen ↑'
  return `<section class="hand ${discarding?'damage':''}" style="--hue:${state.hero.color}">
    <h2>${esc(title)}</h2><div class="fan" style="--n:${Math.max(state.hand.length,1)}">${fan||'Keine Karten auf der Hand'}</div>
    <div class="hint">${hint}</div></section>`
}

function preview(index, held) {
  const c = state.hand[index]
  const verb = state.page === 'discard' ? 'Abwerfen' : state.picking ? 'Auswählen' : 'Ausspielen'
  const confirm = c.cmd<0 ? '' : button(verb, command(c.cmd), 'primary')
  overlay.innerHTML = `<div class="preview ${held?'held':''}"><div class="shine">${img(c.image,'full')}</div>
    <article><h2>${esc(c.name)}</h2>
      <div class="symbols">${c.symbols.map(sticker).join('')}${c.shared?.length?' + '+c.shared.map(sticker).join(''):''}</div>
      ${c.down?'<strong>Wird verdeckt gespielt</strong>':''}${c.minus?'<strong>Ein Symbol entfällt</strong>':''}
      <p>${esc(c.text)}</p>${held?'':`<div>${action('close','Zurück')}${confirm}</div>`}</article></div>`
  overlay.hidden = false
}

function cancelGesture() {
  if (!touch) return
  clearTimeout(touch.timer)
  touch.card.classList.remove('drag','ready')
  touch.card.style.removeProperty('--dy')
  if (touch.held) closeOverlay()
  touch = null
}

app.addEventListener('pointerdown', e => {
  const card = e.target.closest('.card')
  if (!card || touch || sending || !statusBar.hidden || !e.isPrimary || e.button !== 0) return
  card.setPointerCapture(e.pointerId)
  const index = Number(card.dataset.index)
  const gesture = {card, index, id:e.pointerId, x:e.clientX, y:e.clientY, rev:state.rev}
  touch = gesture
  gesture.timer = setTimeout(() => {
    if (touch !== gesture) return
    gesture.held = true
    preview(index, true)
  }, 285)
})
function swiped(e, t) {
  const up = t.y - e.clientY
  return state.page === 'hand' && !state.picking && up > Math.max(42, Math.min(78, innerHeight*.15))
    && up > Math.abs(e.clientX-t.x)*1.3
}
app.addEventListener('pointermove', e => {
  if (touch?.id !== e.pointerId) return
  const t = touch
  if (Math.hypot(e.clientX-t.x,e.clientY-t.y)<10) return
  clearTimeout(t.timer)
  t.moved = true
  if (state.page !== 'hand' || state.picking) return
  if (t.held && t.y-e.clientY>16) { t.held = false; closeOverlay() }
  t.card.classList.add('drag')
  t.card.classList.toggle('ready',swiped(e,t))
  t.card.style.setProperty('--dy',Math.min(0,e.clientY-t.y)+'px')
})
app.addEventListener('pointerup', e => {
  const t = touch
  if (!t || t.id !== e.pointerId) return
  cancelGesture()
  if (t.rev !== state.rev) return
  if (swiped(e,t)) {
    t.card.classList.add('played')
    send(state.hand[t.index].cmd)
  } else if (!t.held && !t.moved && Math.hypot(e.clientX-t.x, e.clientY-t.y)<12) preview(t.index,false)
})
for (const event of ['pointercancel','lostpointercapture']) {
  app.addEventListener(event, e => { if (touch?.id===e.pointerId) cancelGesture() })
}
app.addEventListener('contextmenu', e => { if (e.target.closest('.card')) e.preventDefault() })
window.addEventListener('blur',cancelGesture)
document.addEventListener('visibilitychange', () => { if (document.hidden) { cancelGesture(); poll?.abort() } })

function mapChoice() {
  return state.page === 'choice' && state.options.some(o => o.at >= 0 && o.at < state.locations.length)
}

function choices() {
  return `<section class="decide"><h2>${esc(state.prompt)}</h2><div class="answers">${state.options.map(optionButton).join('')}</div></section>`
}

function optionButton(item) {
  const icon = item.symbol ? sticker(item.symbol) : ''
  const cost = item.cost > 1 ? `<b>×${item.cost}</b>` : ''
  const info = item.details ? `<small>${esc(item.details)}</small>` : ''
  const cmd = symbol==='wild' && item.wild>=0 ? item.wild : item.cmd
  return button(`${icon}${cost}<span>${esc(item.name)}${info}</span>`,command(cmd),'choice')
}

function matches(key) {
  if (!key || !state.symbols[key]?.left) return []
  return state.actions.filter(a => a.symbol===key || (key==='wild' && a.wild>=0))
}

function control(key) {
  const count = state.symbols[key]
  if (!count || !count.left && !count.spent) return ''
  const enabled = matches(key).length>0
  return `<button class="control ${key}" data-symbol="${key}" aria-pressed="${symbol===key}" ${enabled?'':'disabled'}>
    ${img('wedge_'+(enabled?key:'muted'),'wedge')}${sticker(key)}
    <span>${labels[key]}</span><b>${count.left || '✓'}</b></button>`
}

function mission(m) {
  return `<span class="meter ${m.done>=m.total?'complete':''}" title="${esc(m.name)}">${img(m.symbol)}${m.done}/${m.total}</span>`
}

function board() {
  const {locations, missions, hero, page} = state
  const playing = page==='board'
  const picking = mapChoice()
  const acting = !!symbol || picking
  const actions = picking ? state.options : matches(symbol)
  const tiles = locations.map((loc,i) => {
    const target = actions.filter(a=>a.at===i)
    const here = hero?.location===i
    // Same clockwise ring as the PC, starting just to the right of twelve.
    const angle = 2*Math.PI*(i+.5)/locations.length
    const x = 50 + Math.sin(angle)*34
    const y = 50 - Math.cos(angle)*39
    const people = loc.people.map(actor=>`<span class="pawn ${actor.foe?'bad':''} ${actor.ko?'ko':''}">${img(actor.image)}</span>`).join('')
    const tokens = ['civilian','thug','crisis'].filter(key=>loc[key]).map(key=>`<span>${img(key)}${loc[key]}</span>`).join('')
    let tag = ''
    if (target.length) tag = target.length>1 ? `${target.length} Ziele` : target[0].kind==='move'?`×${target[0].cost}`:'✓'
    return `<button class="place ${here?'here':''} ${target.length?'eligible':''}" style="--x:${x}%;--y:${y}%"
      data-place="${i}" aria-label="${esc(loc.name)}${here?', hier':''}" ${acting && !target.length?'disabled':''}>
      ${img(loc.image,'place-art')}<span class="place-name">${loc.chaos?"CHAOS · ":""}${esc(loc.name)}</span>
      <span class="tokens">${tokens}${loc.threat?img('threat'):''}</span>
      <span class="pawns">${people}</span>${tag?`<b class="target-tag">${tag}</b>`:''}</button>`
  }).join('')
  let hint = playing ? 'Aktion wählen' : 'Brett ansehen'
  if (playing && !Object.keys(labels).some(k => matches(k).length)) hint = 'Keine Aktion mehr möglich'
  if (symbol) hint = labels[symbol] + ' · Ziel antippen'
  if (picking) hint = state.prompt
  if (page==='wait') hint = state.villainTurn ? state.foe.name+' ist am Zug …' : 'Aktion läuft …'
  const extras = actions.filter(a=>a.at<0 || a.at>=locations.length)
  const extra = extras.length ? action('extras',picking?'Weitere Optionen':'Weitere Ziele') : ''
  const end = state.end>=0 ? action('end','Zug beenden','primary') : ''
  const skip = state.skip>=0 ? button('Weiter »',command(state.skip)) : ''
  const local = state.local>=0 ? action('local','Ortsaktion') : ''
  const count = missions.length<=3 ? missions.map(mission).join('') : `${img('threat')} Schwachstellen`
  return `<section class="table">
    <aside>${control('move')}${control('heroic')}${control('special')}${extra}</aside>
    <div class="ring ${locations.length===6?'six':'other'}">${tiles}
      <button class="missions" data-action="missions"><small>${state.foe.six?'Sinister Six':'Missionen'}</small><div>${count}</div></button>
    </div>
    <aside>${control('attack')}${control('wild')}${local}${end}${skip}</aside>
    <button class="hint" data-action="hint">${esc(hint)}${symbol?' &nbsp; ×':''}</button>
  </section>`
}

function modal(title, content) {
  overlay.innerHTML = `<section class="modal" role="dialog" aria-modal="true" aria-label="${esc(title)}">
    <div class="dialog-top"><h2>${esc(title)}</h2>${action('close','Schließen')}</div>${content}</section>`
  overlay.hidden = false
}

function closeOverlay() {
  overlay.hidden = true
  overlay.replaceChildren()
}

function pickSymbol(key) {
  symbol = symbol===key ? '' : key
  render()
  if (symbol && matches(symbol).every(a=>a.at<0)) extras()
}

function extras() {
  const list = (mapChoice()?state.options:matches(symbol)).filter(a=>a.at<0 || a.at>=state.locations.length)
  modal(state.prompt || labels[symbol], list.map(optionButton).join(''))
}

function place(index) {
  const loc = state.locations[index]
  const targets = (mapChoice()?state.options:matches(symbol)).filter(a=>a.at===index)
  if (targets.length===1 && !(targets[0].cost>1) && !['special','weak_spot','power_up','reveal_threat'].includes(targets[0].kind)) {
    const item = targets[0]
    send(symbol==='wild' && item.wild>=0 ? item.wild : item.cmd)
    return
  }
  const people = loc.people.map(p=>esc(p.name)+(p.foe?' · '+p.hp+' LP':p.ko?' · K.O.':'')).join(' / ')
  const detail = `<div class="detail">${img(loc.image)}<div><strong>${esc(loc.threat || 'Ortsaktion')}</strong>
    <p>${esc(loc.detail)}</p><b>${esc(loc.progress)}</b><p>${people}</p>
    ${loc.civilian} Zivilisten · ${loc.thug} Handlanger · ${loc.slots} Plätze</div></div>`
  modal(loc.name,targets.map(optionButton).join('')+detail)
}

function endTurn(local) {
  const id = local ? state.local : state.end
  if (!state.warning && !local && state.local<0) return send(id)
  const text = local ? state.localText : state.local>=0 ? 'Der Ort bietet noch eine Ortsaktion.' : ''
  const alternateEnd = !local && state.local>=0 ? action('local','Ortsaktion ansehen') : ''
  modal('Zug beenden?',`<p>${esc(text)}</p><p>${esc(state.warning)}</p>${alternateEnd}
    ${button(local?'Ortsaktion & beenden':'Zug beenden', command(id),'primary')}`)
}

function showMissions() {
  const list = state.missions.map(m=>`<div class="progress">${mission(m)}${esc(m.name)}<progress value="${m.done}" max="${m.total}"></progress></div>`)
  modal(state.foe.six?'Schwachstellen':'Missionen',list.join(''))
}

const ui = {
  close: closeOverlay, back: () => send(state.back), end: () => endTurn(false), local: () => endTurn(true),
  extras, missions:showMissions, toggle: () => { alternate = !alternate; symbol = ''; render() },
  log: () => modal('Letzte Ereignisse',state.log.map(line=>`<p class="line">${clean(line)}</p>`).join('')),
  'foe-info': () => modal(state.info.name,`<p>${esc(state.info.text)}</p><strong>BAM!</strong><p>${esc(state.info.bam)}</p>`),
  favorite: () => { favorites = !favorites; render() },
  hint: () => {
    if (symbol) { symbol=''; render() }
    else if (mapChoice()) modal(state.prompt,state.options.map(optionButton).join(''))
    else ui.log()
  }
}

document.addEventListener('click', e => {
  if (e.target===overlay) { closeOverlay(); return }
  const b = e.target.closest('button')
  if (!b || b.disabled || sending || !statusBar.hidden) return
  if (b.classList.contains('card') && e.detail===0) { preview(Number(b.dataset.index),false); return }
  if ('cmd' in b.dataset) send(Number(b.dataset.cmd))
  else if ('symbol' in b.dataset) pickSymbol(b.dataset.symbol)
  else if ('place' in b.dataset) place(Number(b.dataset.place))
  else if (b.dataset.action) ui[b.dataset.action]()
})
app.addEventListener('input',e => {
  if (e.target.type!=='search') return
  filter=e.target.value
  filterItems()
  app.querySelector('.grid').scrollTop=0
})
document.addEventListener('keydown',e => { if (e.key==='Escape') closeOverlay() })
document.addEventListener('error',e => {
  if (e.target.tagName==='IMG') e.target.hidden=true
},true)
connect()

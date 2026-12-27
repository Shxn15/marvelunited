// The way to the game: being let in once, then one open line for everything that is said. It comes
// back by itself after a break. The game remembers this phone by a secret name of its own.
const heard = {}
export const on = (kind, f) => { heard[kind] = f }
const tell = (kind, data) => heard[kind]?.(data)

const asked = new URLSearchParams(location.search)
const secret = () => [...crypto.getRandomValues(new Uint8Array(16))].map(b => b.toString(16).padStart(2, '0')).join('')
const shelf = {
  get(name) { try { return localStorage.getItem('storyline-' + name) } catch (e) { return null } },
  set(name, value) { try { localStorage.setItem('storyline-' + name, value) } catch (e) { /* only for this visit, then */ } }
}
export const recall = shelf.get, keep = shelf.set

let ticket = location.hash.slice(1)
let me = asked.get('p') || shelf.get('phone') || secret()
if (!/^[0-9a-f]{32}$/.test(me)) me = secret()
let word = asked.get('k') || shelf.get('key') || ''
shelf.set('phone', me)

let socket = null, tries = 0, timer = 0, alive = 0, stopped = false, last = 0, busy = false

async function enter(with_) {
  const stop = new AbortController(), late = setTimeout(() => stop.abort(), 4000)
  const answer = await fetch('/pair', {method: 'POST', headers: {'X-TV': '1', 'X-Ticket': with_, 'X-Phone': me}, cache: 'no-store', signal: stop.signal})
  clearTimeout(late)
  if (!answer.ok) return answer.status
  word = (await answer.json()).key
  ticket = ''
  shelf.set('key', word)
  // What the icon on the home screen will open.
  history.replaceState(null, '', `/?k=${word}&p=${me}`)
  return 200
}

async function connect() {
  clearTimeout(timer)
  if (stopped || busy || document.hidden) return
  busy = true
  let state = 403
  try {
    if (ticket) state = await enter(ticket)
    if (state === 403 && word) state = await enter(word)
  } catch (e) { state = 0 }
  busy = false
  if (state === 200) return open()
  if (state === 409) tell('closed', 'full')
  else if (state) tell('closed', 'code')
  else again()
}

function open() {
  if (socket) { socket.onclose = null; socket.close() }
  const s = socket = new WebSocket(`ws://${location.host}/line`)
  s.onopen = () => { tries = 0; last = Date.now(); tell('open') }
  s.onmessage = e => {
    last = Date.now()
    const m = JSON.parse(e.data)
    tell(m.t, m)
  }
  s.onclose = e => {
    if (socket !== s) return
    socket = null
    if (e.code === 4001) { stopped = true; return tell('closed', 'elsewhere') }
    if (e.code === 4003) { tell('closed', 'off'); tries = Math.max(tries, 4) }
    again()
  }
}

function again() {
  tries++
  if (tries > 1) tell('away')
  timer = setTimeout(connect, [150, 400, 800, 1500, 2500][Math.min(tries, 4)])
}

export function send(message) {
  if (socket?.readyState !== 1) return false
  socket.send(JSON.stringify(message))
  return true
}

// After the phone has slept the line may look open and be dead: a question tells.
function look() {
  if (document.hidden || stopped) return
  if (!socket || socket.readyState > 1) { tries = 0; return connect() }
  send({t: 'hi'})
  clearTimeout(alive)
  const then = Date.now()
  alive = setTimeout(() => { if (last < then && socket) { socket.onclose = null; socket.close(); socket = null; tries = 0; connect() } }, 1400)
}
document.addEventListener('visibilitychange', look)
addEventListener('pageshow', look)
addEventListener('online', look)
setInterval(() => { if (socket?.readyState === 1 && Date.now() - last > 5000) look() }, 5000)
on('hi', () => {})

export const start = connect
export function takeBack() { stopped = false; tries = 0; connect() }

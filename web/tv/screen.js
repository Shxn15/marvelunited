// The glass of this phone: how large the page is, which way up it is held, the whole screen for it,
// and what can be felt.
import {$, el} from './kit.js'

// W x H units, k pixels each. M: from the edge to the keys, past notch and rounded corners.
export const P = {W: 844, H: 390, M: 50, k: 1, turned: false, vw: 0}
const watchers = []
const phone = $('phone'), probe = $('safe')

export const onLayout = f => { watchers.push(f); f() }

function layout() {
  const vw = innerWidth, vh = innerHeight, turned = vh > vw * 1.05
  const w = turned ? vh : vw, h = turned ? vw : vh
  const edge = getComputedStyle(probe), inset = side => parseFloat(edge['padding' + side]) || 0
  const k = Math.min(h / 390, w / 690), sides = turned ? [inset('Top'), inset('Bottom')] : [inset('Left'), inset('Right')]
  Object.assign(P, {W: Math.round(w / k), H: Math.round(h / k), k, turned, vw})
  P.M = Math.round(Math.max(14, Math.max(...sides) / k + 3))
  phone.style.width = P.W + 'px'; phone.style.height = P.H + 'px'
  // Held upright, or locked that way: the page turns itself, its upper edge to the right.
  phone.style.transform = turned ? `translate(${vw}px,0) rotate(90deg) scale(${k})` : `scale(${k})`
  for (const f of watchers) f()
}
let waiting = 0
function later() { clearTimeout(waiting); layout(); waiting = setTimeout(layout, 260) }
addEventListener('resize', later)
addEventListener('orientationchange', later)
document.addEventListener('fullscreenchange', later)
layout()

export const toPage = e => P.turned ? {x: e.clientY / P.k, y: (P.vw - e.clientX) / P.k} : {x: e.clientX / P.k, y: e.clientY / P.k}

// ---- the whole screen
export const isApp = matchMedia('(display-mode: standalone)').matches || matchMedia('(display-mode: fullscreen)').matches || navigator.standalone === true
export const isApple = /iPhone|iPod/.test(navigator.userAgent) || (/Macintosh/.test(navigator.userAgent) && navigator.maxTouchPoints > 1)
const root = document.documentElement
export const canFill = !isApp && !isApple && !!root.requestFullscreen && matchMedia('(pointer: coarse)').matches
export async function fill() {
  if (!canFill || document.fullscreenElement) return
  try {
    await root.requestFullscreen({navigationUI: 'hide'})
    await screen.orientation?.lock?.('landscape')
  } catch (e) { /* the browser does not want to; the page works in its window too */ }
}

// The gesture for "back" begins at the edge, where the thumbs are: it does not leave the game.
let staying = false
export function stay() {
  if (staying) return
  staying = true
  history.pushState(null, '', location.href)
  addEventListener('popstate', () => history.pushState(null, '', location.href))
}

// ---- what can be felt
const FEEL = {tick: 7, tap: 13, ready: 20, no: [10, 40, 10], done: [16, 34, 24], turn: [26, 60, 34], hit: [70, 45, 90]}
let bump = null
if (!navigator.vibrate && isApple) {
  // An iPhone lets no page shake it, but a switch gives a tick.
  bump = el('', document.body, '<label><input type="checkbox" switch tabindex="-1"></label>')
  bump.style.cssText = 'position:fixed;left:-200px;top:0;opacity:0;pointer-events:none'
  bump.setAttribute('aria-hidden', 'true')
}
export function buzz(kind) {
  try {
    if (navigator.vibrate) navigator.vibrate(FEEL[kind])
    else if (bump) bump.firstChild.click()
  } catch (e) { /* nothing to feel, then */ }
}

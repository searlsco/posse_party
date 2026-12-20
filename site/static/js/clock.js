const clock = document.querySelector('[data-clock]')
const start = clock && Date.parse(`1970-01-01T${clock.dateTime}:00Z`)
const minute = 60000
const visitKey = 'possy.timeOnSite'
let elapsed = 0
let visibleSince
let timer

function tick () {
  const timeOnSite = elapsed + (performance.now() - visibleSince)
  const now = new Date(start + timeOnSite)
  const hour = now.getUTCHours()
  clock.dateTime = now.toISOString().slice(11, 16)
  clock.firstElementChild.textContent = `${hour % 12 || 12}:${clock.dateTime.slice(3)}`
  clock.lastElementChild.textContent = hour < 12 ? 'AM' : 'PM'
  timer = setTimeout(tick, Math.ceil(minute - timeOnSite % minute))
}

// Count visible time across the guides and homepage, even on back/forward navigation.
function resume () {
  if (document.hidden || visibleSince != null) return
  visibleSince = performance.now()
  try {
    elapsed = Number(window.sessionStorage.getItem(visitKey)) || elapsed
  } catch {} // Without storage the clock still works on this page.
  if (clock) tick()
}

function pause () {
  if (visibleSince == null) return
  clearTimeout(timer)
  elapsed += performance.now() - visibleSince
  visibleSince = null
  try {
    window.sessionStorage.setItem(visitKey, elapsed)
  } catch {}
}

document.addEventListener('visibilitychange', () => document.hidden ? pause() : resume())
window.addEventListener('pagehide', pause)
window.addEventListener('pageshow', resume)
resume()

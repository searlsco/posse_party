const clock = document.querySelector('[data-clock]')
const start = clock && Date.parse(`1970-01-01T${clock.dateTime}:00Z`)
const minute = 60000
const visitKey = 'possy.timeOnSite'
let elapsed = 0
let visibleSince
let timer

function duration (minutes) {
  const words = ['zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine']
  const hours = 3 + Math.floor(minutes / 60)
  const remainder = minutes % 60
  const extra = remainder ? ` and ${words[remainder] ?? remainder} minute${remainder === 1 ? '' : 's'}` : ''
  return `${words[hours] ?? hours} hours${extra}`
}

function tick () {
  const timeOnSite = elapsed + (performance.now() - visibleSince)
  const minutes = Math.floor(timeOnSite / minute)
  document.querySelector('[data-duration]').textContent = duration(minutes)
  if (minutes >= 5) offerCertificate(minutes)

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

function offerCertificate (minutes) {
  const station = document.querySelector('[data-station]')
  if (!station) return
  station.querySelector('[data-wait]').textContent = minutes
  if (!station.hidden) return

  station.hidden = false
  if (!window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    station.animate({ opacity: [0, 1], transform: ['translateY(8%)', 'none'] }, { duration: 500 })
  }
  const ticket = document.querySelector('dialog')
  station.querySelector('[data-decline]').onclick = () => station.remove()
  station.querySelector('[data-accept]').onclick = () => {
    ticket.querySelector('[data-delay]').textContent = station.querySelector('[data-wait]').textContent
    ticket.querySelector('time').textContent = new Date().toLocaleDateString('ja-JP', { dateStyle: 'long' })
    ticket.showModal()
  }
  ticket.querySelector('button').onclick = () => window.print()
}

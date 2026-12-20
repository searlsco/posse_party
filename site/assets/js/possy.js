import { idle } from './idle.js'
import './horn.js'
import { watchReader } from './gaze.js'

const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)')

// Run only the scenes currently on screen. Each one returns its own cleanup.
function scene (element, play, { rootMargin = '0px', threshold = 0 } = {}) {
  let stop
  let visible = false

  function update () {
    if (visible && !document.hidden && !reducedMotion.matches) {
      stop ??= play(element)
    } else if (stop) {
      stop()
      stop = null
    }
  }

  const observer = new window.IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting && entry.intersectionRatio >= threshold
    update()
  }, { rootMargin, threshold })
  observer.observe(element)
  reducedMotion.addEventListener('change', update)
  document.addEventListener('visibilitychange', update)
}

function notifications (clear) {
  const phone = document.querySelector('[data-phone]')
  const badge = document.querySelector('[data-notifications]')
  const opening = [1, 4, 13, 42]
  let count = 0
  let step = 0
  let timeout
  let awaySince
  let restartAt = 0
  let paused = false
  let muted = false

  // iPhone Safari gives a native switch a single haptic tap when silenced.
  if (navigator.maxTouchPoints && 'switch' in clear && !navigator.vibrate) {
    clear.type = 'checkbox'
    clear.switch = true
  }

  function vibrate (pattern) {
    if (!muted && navigator.userActivation?.hasBeenActive) navigator.vibrate?.(pattern)
  }

  function stop () {
    clearTimeout(timeout)
    phone.getAnimations().forEach(animation => animation.cancel())
    badge.getAnimations().forEach(animation => animation.cancel())
    vibrate(0)
  }

  function tick (missed = 0) {
    const first = step < opening.length
    count = opening[step++] ?? Math.min(99999, count + missed + 1 + Math.floor(Math.random() ** 4 * 30))
    badge.hidden = false
    badge.textContent = count.toLocaleString('en-US')
    badge.animate({
      transform: ['scale(.8)', first ? 'scale(1.4) rotate(7deg)' : 'scale(1.15)', 'none']
    }, { duration: first ? 330 : 170, easing: 'ease-out' })
    phone.animate({
      transform: ['none', 'translate(4px, -1px) rotate(2deg)', 'translateX(-4px) rotate(-1.6deg)',
        'translate(3px, -1px) rotate(1.4deg)', 'translateX(-2px) rotate(-1deg)', 'none']
    }, { duration: 165 })
    vibrate([24, 48, 32])
    if (count < 99999) {
      timeout = setTimeout(tick, first ? 390 : 180 + Math.random() ** 3 * 1950)
    }
  }

  function play (missed = 0) {
    if (paused || count >= 99999) return
    const delay = restartAt - performance.now()
    if (delay > 0) timeout = setTimeout(tick, delay)
    else tick(missed)
  }

  function setPaused (value) {
    paused = value
    badge.title = paused ? 'Resume phone notifications' : 'Pause phone notifications'
    badge.setAttribute('aria-label', badge.title)
    if (paused) stop()
    else play()
  }

  badge.addEventListener('click', () => setPaused(!paused))
  clear.addEventListener('click', () => {
    stop()
    muted = true
    clear.type = 'button'
    clear.setAttribute('aria-label', 'Clear phone notifications')
    badge.hidden = true
    badge.textContent = ''
    count = step = 0
    restartAt = performance.now() + 3000
    setPaused(false)
  })

  return () => {
    clear.disabled = false
    badge.disabled = false
    // Catch up on return without running a timer the whole time we're away.
    play(awaySince ? Math.floor((performance.now() - awaySince) / 100) : 0)
    return () => {
      awaySince = performance.now()
      stop()
      clear.disabled = true
      badge.disabled = true
    }
  }
}

// A scroll impulse tugs the sleeping arm and tail. Each swings freely
// around its own joint until friction brings it back to rest.
function pendulum (limb, frequency, pull) {
  const pose = limb.animate({ transform: ['rotate(-40deg)', 'rotate(40deg)'] }, 80)
  pose.pause()
  pose.currentTime = 40
  let angle = 0
  let speed = 0

  return (pixels, dt) => {
    speed += pull * pixels - (frequency ** 2 * Math.sin(angle) + 3.6 * speed) * dt
    speed = Math.max(-5, Math.min(5, speed))
    angle += speed * dt
    pose.currentTime = 40 + 34 * Math.tanh(angle * 1.7)
    return Math.abs(angle) + Math.abs(speed) > 0.005
  }
}

function nap (possy) {
  const arm = pendulum(possy.querySelector('[data-leg]'), 7.5, 0.018)
  const tail = pendulum(possy.querySelector('[data-tail]'), 5.7, -0.013)
  let frame
  let lastTime
  let lastY = window.scrollY

  function swing (now) {
    const pixels = window.scrollY - lastY
    const dt = Math.max(0, Math.min(0.04, (now - lastTime) / 1000))
    lastY = window.scrollY
    lastTime = now
    const armMoving = arm(pixels, dt)
    const tailMoving = tail(pixels, dt)
    frame = armMoving || tailMoving ? window.requestAnimationFrame(swing) : null
  }

  function start () {
    if (frame) return
    lastTime = performance.now()
    frame = window.requestAnimationFrame(swing)
  }

  window.addEventListener('scroll', start)
  return () => {
    window.removeEventListener('scroll', start)
    window.cancelAnimationFrame(frame)
    possy.getAnimations({ subtree: true }).forEach(animation => animation.cancel())
  }
}

function reachOverCard (possy) {
  possy.classList.remove('motion-safe:invisible')
  if (reducedMotion.matches) return
  const head = possy.querySelector('[data-head]')
  const paws = possy.querySelectorAll('[data-paw]')
  const grip = [
    { transform: 'translateY(40%) scale(.5)', opacity: 0 },
    { transform: 'translateY(-25%) scale(.95)', opacity: 1, offset: 0.55 },
    { transform: 'translateY(0) scale(1)' }
  ]
  paws[0].animate(grip, { duration: 350 })
  paws[1].animate(grip, { duration: 350, delay: 240, fill: 'backwards' })

  possy.querySelector('[data-body]').animate([
    { transform: 'translateY(100%) rotate(12deg)' },
    { transform: 'translateY(24%) rotate(10deg)', offset: 0.31 },
    { transform: 'translateY(27%) rotate(9deg)', offset: 0.51 },
    { transform: 'translateY(-2%) rotate(-2deg)', offset: 0.8 },
    { transform: 'none' }
  ], { duration: 1600, delay: 320, fill: 'backwards', easing: 'ease-in-out' })

  possy.closest('fieldset').addEventListener('change', () => {
    if (reducedMotion.matches) return
    paws.forEach((paw, index) => {
      paw.animate({ transform: ['none', 'translateY(-45%) rotate(-10deg)', 'none'] },
        { duration: 280, delay: index * 200, easing: 'ease-in-out' })
    })
    head.animate([
      { transform: 'none' },
      { transform: 'translateY(12%) rotate(9deg)' },
      { transform: 'none' }
    ], { duration: 500, easing: 'ease-in-out' })
  })
}

const peek = document.querySelector('[data-peek]')
if (!reducedMotion.matches) {
  peek.classList.add('motion-safe:invisible')
  const arrival = new window.IntersectionObserver(([entry]) => {
    if (entry.intersectionRatio < 0.65) return
    arrival.disconnect()
    reachOverCard(peek)
  }, { threshold: 0.65, rootMargin: '0px 0px -68px' })
  arrival.observe(peek)
}

const clearPhone = document.querySelector('[data-clear-phone]')
const hero = document.querySelector('[data-morning]')
scene(hero, idle(hero), { threshold: 0.4 })
scene(clearPhone, notifications(clearPhone))
scene(peek, watchReader(peek))
scene(document.querySelector('[data-sleep]'), nap, { rootMargin: '160px' })

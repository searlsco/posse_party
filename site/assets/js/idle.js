import { morning } from './morning.js'

// Each movement eases in, holds, then eases out. Times are in seconds.
function ease (t) {
  const x = Math.max(0, Math.min(1, t))
  return x * x * (3 - 2 * x)
}

function nodOff (move) {
  const nod = move(0.36, 1.85, 1.94, 2.17)
  const catchUp = move(1.94, 2.2, 2.25, 2.87)
  return {
    blink: move(0.06, 0.86, 1.99, 2.13) - catchUp + move(2.6, 2.69, 2.7, 2.92),
    pitch: 0.194 * nod - 0.09 * catchUp,
    roll: -0.092 * nod,
    drop: 48 * nod - 23 * catchUp,
    breath: -0.42 * nod + 0.62 * catchUp,
    flop: 0.32 * nod - 0.72 * move(2.04, 2.31, 2.32, 2.6) + 0.23 * move(2.36, 2.65, 2.68, 3)
  }
}

function checkPhone (move) {
  const glance = move(0.13, 0.26, 2.2, 2.34)
  const turn = move(0.26, 0.96, 1.93, 2.92)
  return {
    x: -glance,
    y: 0.88 * glance,
    yaw: -0.205 * turn,
    pitch: 0.123 * turn,
    roll: 0.072 * turn,
    left: 0.37 * move(0.05, 0.21, 0.25, 0.58),
    blink: move(1.58, 1.92, 2.2, 2.55) - 0.48 * move(0.1, 0.32, 0.8, 1.51)
  }
}

function smellCoffee (move) {
  const lean = move(0.18, 1.02, 2.05, 2.99)
  const sniff = move(0.99, 1.14, 1.18, 1.36) + move(1.4, 1.56, 1.62, 1.94)
  return {
    y: move(0.07, 0.24, 1.98, 2.42),
    pitch: 0.14 * lean - 0.052 * sniff,
    drop: 29 * lean - 9 * sniff,
    sniff,
    breath: sniff * 0.56,
    blink: move(0.61, 0.96, 1.9, 2.38),
    right: 0.28 * move(1.5, 1.72, 1.8, 2.14)
  }
}

function checkTime (move) {
  const glance = move(0.12, 0.26, 1.63, 1.78)
  const sigh = move(1.29, 1.72, 1.94, 2.97)
  const lift = move(0.2, 0.93, 1.79, 2.51)
  return {
    x: -0.37 * glance,
    y: -glance,
    pitch: -0.18 * lift + 0.076 * sigh,
    roll: 0.075 * lift,
    drop: -28 * lift + 23 * sigh,
    breath: 0.89 * lift - 0.63 * sigh,
    blink: -0.88 * glance + move(1.61, 1.84, 2.25, 2.91)
  }
}

function sneeze (move) {
  const inhale = move(0.43, 1.31, 1.45, 1.62)
  const achoo = move(1.44, 1.66, 1.72, 2.33)
  const shake = move(1.88, 2.26, 2.32, 2.88)
  return {
    sniff: move(0.06, 0.24, 0.27, 0.5) + move(0.52, 0.69, 0.72, 0.9),
    blink: Math.max(0.42 * inhale, move(1.42, 1.62, 2.15, 2.57)),
    pitch: -0.154 * inhale + 0.22 * achoo,
    roll: -0.074 * inhale + 0.07 * achoo,
    drop: -28 * inhale + 48 * achoo,
    breath: inhale - 0.71 * achoo,
    left: -0.48 * achoo + 0.24 * shake,
    right: -0.42 * achoo + 0.37 * move(2.12, 2.33, 2.41, 2.65),
    flop: 0.9 * move(1.54, 1.86, 1.9, 2.16) - 0.45 * shake
  }
}

const gestures = [nodOff, checkPhone, smellCoffee, checkTime, sneeze]

export function idle (hero) {
  const image = hero.querySelector('img')
  const canvas = hero.querySelector('canvas')
  let render, timer, frame
  let visible = false
  let next = 0
  let wait = 4200

  function rest () {
    window.cancelAnimationFrame(frame)
    canvas.hidden = true
    image.classList.remove('opacity-0')
  }

  canvas.addEventListener('webglcontextlost', event => {
    event.preventDefault()
    clearTimeout(timer)
    render = null
    rest()
  })
  canvas.addEventListener('webglcontextrestored', () => {
    render = undefined
    if (visible) timer = setTimeout(play, wait)
  })

  function play () {
    if (!image.naturalWidth) {
      if (!image.complete) timer = setTimeout(play, 500)
      return
    }
    try {
      render ??= morning(canvas, image)
    } catch (error) {
      render = null
      console.warn('Keeping the still portrait', error)
      return
    }
    if (!render) return

    const gesture = gestures[next]
    next = (next + 1) % gestures.length
    wait = 18000 + Math.random() * 4000
    timer = setTimeout(play, wait)
    const start = performance.now()

    function draw (now) {
      const t = (now - start) / 1000
      if (t >= 3.2) return rest()
      const move = (a, b, c, d) => ease((t - a) / (b - a)) - ease((t - c) / (d - c))
      render(gesture(move), move(0, 0.2, 3, 3.2))
      if (canvas.hidden) {
        image.classList.add('opacity-0')
        canvas.hidden = false
      }
      frame = window.requestAnimationFrame(draw)
    }
    frame = window.requestAnimationFrame(draw)
  }

  return () => {
    visible = true
    if (render !== null) timer = setTimeout(play, wait)
    return () => {
      visible = false
      clearTimeout(timer)
      rest()
    }
  }
}

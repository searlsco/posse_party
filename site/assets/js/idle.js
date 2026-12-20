import { morning } from './morning.js'

// Each movement eases in, holds, then eases out. Times are in seconds.
function ease (t) {
  const x = Math.max(0, Math.min(1, t))
  return x * x * (3 - 2 * x)
}

function nodOff (move) {
  const nod = move(.36, 1.85, 1.94, 2.17)
  const catchUp = move(1.94, 2.2, 2.25, 2.87)
  return {
    blink: move(.06, .86, 1.99, 2.13) - catchUp + move(2.6, 2.69, 2.7, 2.92),
    pitch: .194 * nod - .09 * catchUp,
    roll: -.092 * nod,
    drop: 48 * nod - 23 * catchUp,
    breath: -.42 * nod + .62 * catchUp,
    flop: .32 * nod - .72 * move(2.04, 2.31, 2.32, 2.6) + .23 * move(2.36, 2.65, 2.68, 3)
  }
}

function checkPhone (move) {
  const glance = move(.13, .26, 2.2, 2.34)
  const turn = move(.26, .96, 1.93, 2.92)
  return {
    x: -glance, y: .88 * glance,
    yaw: -.205 * turn, pitch: .123 * turn, roll: .072 * turn,
    left: .37 * move(.05, .21, .25, .58),
    blink: move(1.58, 1.92, 2.2, 2.55) - .48 * move(.1, .32, .8, 1.51)
  }
}

function smellCoffee (move) {
  const lean = move(.18, 1.02, 2.05, 2.99)
  const sniff = move(.99, 1.14, 1.18, 1.36) + move(1.4, 1.56, 1.62, 1.94)
  return {
    y: move(.07, .24, 1.98, 2.42),
    pitch: .14 * lean - .052 * sniff,
    drop: 29 * lean - 9 * sniff,
    sniff, breath: sniff * .56,
    blink: move(.61, .96, 1.9, 2.38),
    right: .28 * move(1.5, 1.72, 1.8, 2.14)
  }
}

function checkTime (move) {
  const glance = move(.12, .26, 1.63, 1.78)
  const sigh = move(1.29, 1.72, 1.94, 2.97)
  const lift = move(.2, .93, 1.79, 2.51)
  return {
    x: -.37 * glance, y: -glance,
    pitch: -.18 * lift + .076 * sigh, roll: .075 * lift,
    drop: -28 * lift + 23 * sigh,
    breath: .89 * lift - .63 * sigh,
    blink: -.88 * glance + move(1.61, 1.84, 2.25, 2.91)
  }
}

function sneeze (move) {
  const inhale = move(.43, 1.31, 1.45, 1.62)
  const achoo = move(1.44, 1.66, 1.72, 2.33)
  const shake = move(1.88, 2.26, 2.32, 2.88)
  return {
    sniff: move(.06, .24, .27, .5) + move(.52, .69, .72, .9),
    blink: Math.max(.42 * inhale, move(1.42, 1.62, 2.15, 2.57)),
    pitch: -.154 * inhale + .22 * achoo, roll: -.074 * inhale + .07 * achoo,
    drop: -28 * inhale + 48 * achoo,
    breath: inhale - .71 * achoo,
    left: -.48 * achoo + .24 * shake,
    right: -.42 * achoo + .37 * move(2.12, 2.33, 2.41, 2.65),
    flop: .9 * move(1.54, 1.86, 1.9, 2.16) - .45 * shake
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
      render(gesture(move), move(0, .2, 3, 3.2))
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

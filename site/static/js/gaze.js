import { makeFace } from './face.js'

export function watchReader (peek) {
  const head = peek.querySelector('[data-head]')
  const image = head.querySelector('img')
  const canvas = head.querySelector('canvas')
  let render

  function showPortrait () {
    image.classList.remove('invisible')
    canvas.hidden = true
  }
  canvas.addEventListener('webglcontextlost', event => {
    event.preventDefault()
    showPortrait()
    render = null
  })
  canvas.addEventListener('webglcontextrestored', () => { render = undefined })

  return () => {
    let frame, pointer
    let x = -0.75
    let y = 0
    let yaw = 0
    let pitch = 0
    let glanceX = x
    let glanceY = y
    let last = performance.now()
    let blinkAt = last + 2200
    let glanceAt = last + 1750

    function aim (event) {
      pointer = event
    }
    function lookAway () {
      pointer = null
    }

    function draw (now) {
      if (render === null) return
      frame = window.requestAnimationFrame(draw)
      const dt = Math.min(now - last, 80)
      if (dt < (pointer ? 15 : 30)) return
      last = now
      if (render === undefined && image.naturalWidth) {
        try {
          render = makeFace(canvas, image)
        } catch (error) {
          console.warn('Keeping the still portrait', error)
          render = null
        }
      }
      if (!render) return

      if (pointer && now - pointer.timeStamp < 4500) {
        const box = head.parentElement.getBoundingClientRect()
        const dx = pointer.clientX - box.left - box.width / 2
        const dy = pointer.clientY - box.bottom + box.height / 4
        const distance = Math.hypot(dx, dy, 100)
        glanceX = dx / distance
        glanceY = dy / distance
        glanceAt = now + 500
      } else if (now >= glanceAt) {
        // Check the post below the paws, then glance back at the reader.
        pointer = null
        glanceX = Math.random() * 1.9 - 0.95
        glanceY = Math.random() > 0.4 ? 0.95 : -0.35
        glanceAt = now + 1050 + 2300 * Math.random()
      }

      // Eyes dart ahead. The weight of the head takes longer to catch up.
      const dart = 1 - Math.exp(-dt / 39)
      const turn = 1 - Math.exp(-dt / 235)
      x += (glanceX - x) * dart
      y += (glanceY - y) * dart
      yaw += (x * 0.235 - yaw) * turn
      pitch += (y * 0.117 - pitch) * turn

      const age = now - blinkAt
      const closed = Math.max(0, Math.min(1, age / 95, (345 - age) / 205))
      if (age > 345) blinkAt = now + 2200 + Math.random() * 4200
      render(yaw, pitch + 0.017 * Math.sin(now / 670), -0.21 * yaw + 0.02 * Math.sin(now / 950), x, y, closed)
      if (canvas.hidden) {
        image.classList.add('invisible')
        canvas.hidden = false
      }
    }

    function start () {
      window.cancelAnimationFrame(frame)
      frame = window.requestAnimationFrame(draw)
    }

    start()
    window.addEventListener('pointermove', aim)
    window.addEventListener('pointerdown', aim)
    document.addEventListener('pointerleave', lookAway)
    canvas.addEventListener('webglcontextrestored', start)
    return () => {
      window.cancelAnimationFrame(frame)
      window.removeEventListener('pointermove', aim)
      window.removeEventListener('pointerdown', aim)
      document.removeEventListener('pointerleave', lookAway)
      canvas.removeEventListener('webglcontextrestored', start)
      showPortrait()
    }
  }
}

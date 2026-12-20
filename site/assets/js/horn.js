// Unroll the two RSS arcs, then let the ribbons curl up under the wordmark.
function blow (horn) {
  const waves = horn.querySelector('path[stroke]')
  const floor = horn.lastElementChild
  const still = window.matchMedia('(prefers-reduced-motion: reduce)').matches
  const start = performance.now()
  const pile = Math.min(12, floor.childElementCount / 1.5)
  const distance = Math.random() * 165

  if (!still) {
    waves.getAnimations().forEach(animation => animation.cancel())
    waves.animate([
      { transform: 'translate(12px, 28px) scale(0)' },
      { transform: 'none' }
    ], { delay: 240, duration: 440, fill: 'backwards', easing: 'ease-out' })
  }

  for (const radius of [10, 18]) {
    const ribbon = document.createElementNS(floor.namespaceURI, 'path')
    floor.append(ribbon)
    if (floor.childElementCount > 96) floor.firstElementChild.remove()
    const landing = distance + Math.random() * 32
    const height = 55 - Math.random() * pile
    const phase = Math.random() * Math.PI
    const color = ['#ed342a', '#ff9b19', '#ea4776', '#487de0', '#1aa983'][Math.floor(Math.random() * 5)]
    const tilt = Math.random() * 10 - 5

    function frame (now) {
      const t = still ? 1 : Math.min(1, Math.max(0, (now - start) / 870))
      const unfurl = Math.min(1, t * 4)
      const x = landing * t * (2 - t)
      const y = 21 + (height - 21) * t - 130 * t * (1 - t)
      if (t > 0.25) ribbon.setAttribute('stroke', color)
      const stretch = 34 + 70 * Math.sin(Math.PI * t)
      let path = ''
      for (let i = 0; i <= 32; i++) {
        const u = i / 32
        const angle = u * Math.PI / 2
        const curl = u * 10 + phase
        const dx = 19 + radius * Math.sin(angle) * (1 - unfurl) + (stretch * u + 6 * Math.cos(curl)) * unfurl
        const dy = -radius * Math.cos(angle) * (1 - unfurl) + ((5 + 4 * (1 - t)) * Math.sin(curl) + tilt * (u - 0.5)) * unfurl
        path += (i ? 'L' : 'M') + (x + dx).toFixed(1) + ' ' + (y + dy).toFixed(1)
      }
      ribbon.setAttribute('d', path)
      if (t < 1 && ribbon.isConnected) window.requestAnimationFrame(frame)
    }
    frame(start)
  }
}

let audio
function toot () {
  if (!window.AudioContext) return
  audio ??= new window.AudioContext()
  const reed = audio.createOscillator()
  const volume = audio.createGain()
  const now = audio.currentTime
  reed.type = 'sawtooth'
  reed.frequency.setValueAtTime(370, now)
  reed.frequency.linearRampToValueAtTime(510, now + 0.08)
  reed.frequency.exponentialRampToValueAtTime(162, now + 0.34)
  volume.gain.setValueAtTime(0, now)
  volume.gain.linearRampToValueAtTime(0.035, now + 0.025)
  volume.gain.exponentialRampToValueAtTime(0.0001, now + 0.36)
  reed.connect(volume).connect(audio.destination)
  reed.start()
  reed.stop(now + 0.37)
}

for (const horn of document.querySelectorAll('[data-horn]')) {
  horn.addEventListener('click', () => {
    blow(horn)
    toot()
  })
}

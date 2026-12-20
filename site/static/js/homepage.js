const player = document.querySelector('#demo iframe')
const screenshot = document.querySelector('#demo picture').parentElement
const choices = document.querySelectorAll('#demo [data-video]')

for (const choice of choices) {
  choice.addEventListener('click', event => {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
    event.preventDefault()
    if (choice.hasAttribute('aria-current')) return

    choices.forEach(link => link.removeAttribute('aria-current'))
    choice.setAttribute('aria-current', 'true')
    const video = choice.dataset.video
    screenshot.hidden = !!video
    player.hidden = !video
    if (video) {
      player.src = 'https://www.youtube-nocookie.com/embed/' + video
      player.title = 'POSSE Party demo (' + choice.textContent.trim() + ')'
    } else {
      player.removeAttribute('src')
    }
  })
}

const comment = document.querySelector('[data-comment]')
const message = document.querySelector('[data-message]')
comment.hidden = false
comment.addEventListener('submit', event => {
  event.preventDefault()
  const input = comment.querySelector('input')
  if (input.value.trim().toUpperCase() !== 'OFF') {
    comment.querySelector('p').textContent = 'Great insight! Unfortunately my wife only responds to “OFF”.'
    return
  }
  comment.hidden = true
  message.hidden = false
  message.querySelector('a').focus({ preventScroll: true })
  message.scrollIntoView({ block: 'nearest' })
})

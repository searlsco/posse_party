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

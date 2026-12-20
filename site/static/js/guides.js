if (navigator.clipboard) {
  for (const code of document.querySelectorAll('article pre code')) {
    const button = document.createElement('button')
    button.className = 'ml-auto mb-1 block rounded-lg border bg-white px-3 py-1 text-sm font-bold hover:bg-highlight [&+pre]:mt-0'
    button.textContent = 'Copy'
    code.closest('pre').before(button)
    button.addEventListener('click', async () => {
      try {
        await navigator.clipboard.writeText(code.textContent.trimEnd())
        button.textContent = 'Copied!'
      } catch {
        button.textContent = 'Copy failed'
      }
      setTimeout(() => { button.textContent = 'Copy' }, 2000)
    })
  }
}

const viewer = document.querySelector('#screenshot')
if (viewer) {
  viewer.addEventListener('click', () => viewer.close())
  for (const link of document.querySelectorAll('[data-screenshot]')) {
    link.addEventListener('click', event => {
      if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
      event.preventDefault()
      viewer.querySelector('button').replaceChildren(link.querySelector('img').cloneNode())
      viewer.showModal()
    })
  }
}

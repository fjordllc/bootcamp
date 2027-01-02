import DOMPurify from 'dompurify'

// Reject srcdoc-bearing frames before DOMPurify removes the attribute, so an
// otherwise approved src cannot turn the whole frame into an allowed embed.
DOMPurify.addHook('uponSanitizeElement', (node) => {
  if (node.nodeName !== 'IFRAME') return
  if (node.hasAttribute('srcdoc')) node.remove()
  // Browsers never show the content of a frame, but DOMPurify drops the whole
  // frame when it holds HTML, as it does when </iframe> is missing.
  else node.textContent = ''
})

// Paper::FilingDocumentsController::FRAME_HOSTS must allow these as well.
const ALLOWED_EMBEDS = {
  'www.youtube.com': /^\/embed\/[a-zA-Z0-9_-]+$/,
  'youtube.com': /^\/embed\/[a-zA-Z0-9_-]+$/,
  'www.youtube-nocookie.com': /^\/embed\/[a-zA-Z0-9_-]+$/,
  'player.vimeo.com': /^\/video\/\d+$/,
  'speakerdeck.com': /^\/player\/[a-f0-9]+$/,
  'docs.google.com': /^\/forms\/d\/e\/[a-zA-Z0-9_-]+\/viewform$/,
  'codepen.io': /^\/[a-zA-Z0-9_-]+\/embed\/(preview\/)?[a-zA-Z0-9]+\/?$/
}

const parseEmbedUrl = (src) => {
  try {
    // Embed codes of Speaker Deck and CodePen may start with "//".
    const url = new URL(src.startsWith('//') ? `https:${src}` : src)
    const isPlain = !url.username && !url.password && !url.port
    return url.protocol === 'https:' && isPlain ? url : null
  } catch (_) {
    return null
  }
}

const isAllowedEmbed = (url) =>
  Object.hasOwn(ALLOWED_EMBEDS, url.hostname) &&
  ALLOWED_EMBEDS[url.hostname].test(url.pathname)

const createEmbedLink = (url) => {
  const link = document.createElement('a')
  link.href = url.href
  link.textContent = url.href
  link.target = '_blank'
  link.rel = 'noopener'
  return link
}

export default (html) => {
  const fragment = DOMPurify.sanitize(html, {
    USE_PROFILES: { html: true },
    ADD_TAGS: ['iframe'],
    ADD_ATTR: ['target', 'allow', 'allowfullscreen', 'frameborder'],
    FORBID_TAGS: ['script', 'style', 'form'],
    FORBID_ATTR: ['srcdoc'],
    RETURN_DOM_FRAGMENT: true
  })

  // Leave a plain link in place of an embed that is not allowed, so that the
  // content stays reachable. Build it with DOM APIs, never from an HTML string.
  fragment.querySelectorAll('iframe').forEach((frame) => {
    const url = parseEmbedUrl(frame.getAttribute('src') ?? '')
    if (!url) frame.remove()
    else if (!isAllowedEmbed(url)) frame.replaceWith(createEmbedLink(url))
    else frame.setAttribute('src', url.href)
  })
  fragment.querySelectorAll('input').forEach((input) => {
    if (
      input.type !== 'checkbox' ||
      !input.classList.contains('task-list-item-checkbox')
    ) {
      input.remove()
    }
  })

  const container = document.createElement('div')
  container.appendChild(fragment)
  return container.innerHTML
}

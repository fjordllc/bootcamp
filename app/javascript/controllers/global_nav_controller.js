import { Controller } from '@hotwired/stimulus'

export default class extends Controller {
  static targets = ['toggle']

  connect() {
    this.collapsed = sessionStorage.getItem('global-nav-collapsed') === 'true'
    this.element.querySelectorAll('.global-nav-links__link').forEach((link) => {
      const label = link.querySelector('.global-nav-links__link-label')
      if (!link.title && label) link.title = label.textContent.trim()
    })
    this.render()
  }

  toggle() {
    this.collapsed = !this.collapsed
    sessionStorage.setItem('global-nav-collapsed', String(this.collapsed))
    this.render()
  }

  render() {
    this.element.classList.toggle('is-global-nav-collapsed', this.collapsed)
    this.toggleTargets.forEach((button) => {
      const label = this.collapsed ? '左ナビを開く' : '左ナビを閉じる'
      button.setAttribute('aria-expanded', String(!this.collapsed))
      button.setAttribute('aria-label', label)
      button.title = label
    })
  }
}

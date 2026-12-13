import { Controller } from '@hotwired/stimulus'
import { post } from '@rails/request.js'
import { passkeySupported, passkeyCancelled } from 'passkey'

export default class extends Controller {
  static targets = ['button', 'error']
  static values = { optionsUrl: String, url: String }

  connect() {
    if (passkeySupported()) this.element.hidden = false
  }

  async login() {
    this.errorTarget.textContent = ''
    this.buttonTarget.disabled = true

    try {
      const optionsResponse = await post(this.optionsUrlValue, {
        responseKind: 'json'
      })
      if (!optionsResponse.ok) throw new Error('options request failed')

      const options = await optionsResponse.json
      const credential = await navigator.credentials.get({
        publicKey: PublicKeyCredential.parseRequestOptionsFromJSON(options)
      })
      const remember = document.getElementById('remember')?.checked

      const response = await post(this.urlValue, {
        body: {
          credential: credential.toJSON(),
          remember: remember ? '1' : ''
        },
        responseKind: 'json'
      })
      const { location } = await response.json
      window.location.assign(location)
    } catch (error) {
      this.buttonTarget.disabled = false
      if (passkeyCancelled(error)) return

      console.error(error)
      this.errorTarget.textContent = 'パスキーでログインできませんでした。'
    }
  }
}

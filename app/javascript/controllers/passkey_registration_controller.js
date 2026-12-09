import { Controller } from '@hotwired/stimulus'
import { post } from '@rails/request.js'
import { passkeySupported, passkeyCancelled } from 'passkey'

const FAILED_MESSAGE =
  'パスキーを登録できませんでした。もう一度お試しください。'

export default class extends Controller {
  static targets = ['name', 'button', 'errors', 'errorItems', 'unsupported']
  static values = { optionsUrl: String, url: String }

  connect() {
    if (!passkeySupported()) {
      this.unsupportedTarget.hidden = false
      this.buttonTarget.disabled = true
    }
  }

  async register() {
    const name = this.nameTarget.value.trim()
    if (name === '') {
      this.#showErrors(['名前を入力してください'])
      return
    }

    this.#showErrors([])
    this.buttonTarget.disabled = true

    try {
      const optionsResponse = await post(this.optionsUrlValue, {
        responseKind: 'json'
      })
      if (!optionsResponse.ok) throw new Error('options request failed')

      const options = await optionsResponse.json
      const credential = await navigator.credentials.create({
        publicKey: PublicKeyCredential.parseCreationOptionsFromJSON(options)
      })

      const response = await post(this.urlValue, {
        body: { name, credential: credential.toJSON() },
        responseKind: 'json'
      })
      const json = await response.json
      if (response.ok) {
        window.location.assign(json.location)
        return
      }

      this.#showErrors(json.errors || [FAILED_MESSAGE])
    } catch (error) {
      if (!passkeyCancelled(error)) {
        console.error(error)
        this.#showErrors([FAILED_MESSAGE])
      }
    }
    this.buttonTarget.disabled = false
  }

  #showErrors(messages) {
    this.errorItemsTarget.replaceChildren(
      ...messages.map((message) => {
        const item = document.createElement('li')
        item.className = 'errors__item'
        item.textContent = message
        return item
      })
    )
    this.errorsTarget.hidden = messages.length === 0
  }
}

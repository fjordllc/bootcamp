// WebAuthnのJSONシリアライズ用API（parse*FromJSON・toJSON）に対応したブラウザーかどうか
export function passkeySupported() {
  return (
    typeof window.PublicKeyCredential === 'function' &&
    typeof PublicKeyCredential.parseCreationOptionsFromJSON === 'function' &&
    typeof PublicKeyCredential.parseRequestOptionsFromJSON === 'function' &&
    typeof PublicKeyCredential.prototype.toJSON === 'function'
  )
}

// 利用者が認証器のダイアログを閉じた・時間切れになったときのエラー
export function passkeyCancelled(error) {
  return error?.name === 'NotAllowedError' || error?.name === 'AbortError'
}

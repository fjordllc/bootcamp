# frozen_string_literal: true

module WebauthnRelyingParty
  extend ActiveSupport::Concern

  private

  # 本番のホストはconfig.hostsで限定しているため、リクエストのホストをRP IDとオリジンに使う。
  def webauthn_relying_party
    @webauthn_relying_party ||= WebAuthn::RelyingParty.new(
      name: 'FJORD BOOT CAMP',
      id: request.host,
      allowed_origins: [request.base_url]
    )
  end

  def webauthn_credential_params
    params.require(:credential).permit(
      :id, :rawId, :type, :authenticatorAttachment,
      response: [:clientDataJSON, :attestationObject, :authenticatorData, :signature, :userHandle,
                 :publicKey, :publicKeyAlgorithm, { transports: [] }],
      clientExtensionResults: {}
    ).to_h
  end
end

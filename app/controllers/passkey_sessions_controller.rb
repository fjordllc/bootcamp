# frozen_string_literal: true

class PasskeySessionsController < ApplicationController
  include LoginRestriction
  include WebauthnRelyingParty

  LOGIN_FAILED_MESSAGE = 'パスキーでログインできませんでした。'

  skip_before_action :require_active_user_login, raise: false

  # パスワードログインと同じ「IPごと」の上限を共有する。
  rate_limit to: 100, within: 3.minutes, only: :create, name: 'ip', scope: 'login', with: -> { head :too_many_requests }
  # チャレンジはDBに記録するため、未ログインでの発行回数もIPごとに制限する。
  rate_limit to: 100, within: 3.minutes, only: :options, name: 'options-ip', with: -> { head :too_many_requests }

  def options
    options = webauthn_relying_party.options_for_authentication(user_verification: 'required')
    WebauthnChallenge.issue!(options.challenge, purpose: 'authentication')
    session[:passkey_authentication_challenge] = options.challenge
    render json: options
  end

  def create
    challenge = session.delete(:passkey_authentication_challenge)
    return render_login_failure(LOGIN_FAILED_MESSAGE) unless WebauthnChallenge.consume(challenge, purpose: 'authentication')

    credential = WebAuthn::Credential.from_get(webauthn_credential_params, relying_party: webauthn_relying_party)
    passkey = Passkey.find_by(external_id: credential.id)
    return render_login_failure(LOGIN_FAILED_MESSAGE) unless passkey && credential.user_handle == passkey.user.webauthn_id

    passkey.with_lock do
      credential.verify(challenge, public_key: passkey.public_key, sign_count: passkey.sign_count, user_verification: true)
      passkey.record_use!(credential.sign_count)
    end
    login_with_passkey(passkey.user)
  rescue WebAuthn::Error
    render_login_failure(LOGIN_FAILED_MESSAGE)
  end

  private

  def login_with_passkey(user)
    message = login_restriction_message(user)
    return render_login_failure(message) if message

    return_to_url = session[:return_to_url]
    reset_session # セッション固定攻撃を防ぐ
    auto_login(user, params[:remember].present?)
    flash[:notice] = 'ログインしました。'
    render json: { location: return_to_url || root_url }
  end

  def render_login_failure(message)
    flash[:alert] = message
    render json: { location: login_path }, status: :unprocessable_entity
  end
end

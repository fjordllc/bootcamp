# frozen_string_literal: true

class CurrentUser::PasskeysController < ApplicationController
  include WebauthnRelyingParty

  REGISTRATION_FAILED_MESSAGE = 'パスキーを登録できませんでした。もう一度お試しください。'

  def index
    @passkeys = current_user.passkeys.order(:created_at)
  end

  def options
    options = webauthn_relying_party.options_for_registration(
      user: { id: current_user.webauthn_id!, name: current_user.login_name, display_name: current_user.login_name },
      exclude: current_user.passkeys.pluck(:external_id),
      authenticator_selection: { resident_key: 'required', user_verification: 'required' }
    )
    WebauthnChallenge.issue!(options.challenge, purpose: 'registration', user: current_user)
    session[:passkey_registration_challenge] = options.challenge
    render json: options
  end

  def create
    challenge = session.delete(:passkey_registration_challenge)
    challenge_valid = WebauthnChallenge.consume(challenge, purpose: 'registration', user: current_user)
    return render_registration_error([REGISTRATION_FAILED_MESSAGE]) unless challenge_valid

    credential = webauthn_relying_party.verify_registration(webauthn_credential_params, challenge, user_verification: true)
    passkey = current_user.passkeys.new(
      name: params[:name],
      external_id: credential.id,
      public_key: credential.public_key,
      sign_count: credential.sign_count
    )

    if passkey.save
      flash[:notice] = 'パスキーを登録しました。'
      render json: { location: current_user_passkeys_path }, status: :created
    else
      render_registration_error(passkey.errors.full_messages)
    end
  rescue WebAuthn::Error
    render_registration_error([REGISTRATION_FAILED_MESSAGE])
  end

  def destroy
    current_user.passkeys.find(params[:id]).destroy!
    redirect_to current_user_passkeys_path, notice: 'パスキーを削除しました。'
  end

  private

  def render_registration_error(messages)
    render json: { errors: messages }, status: :unprocessable_entity
  end
end

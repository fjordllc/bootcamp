# frozen_string_literal: true

require 'test_helper'
require 'webauthn/fake_client'

class PasskeysTest < ActionDispatch::IntegrationTest
  ORIGIN = 'http://www.example.com'

  setup do
    @client = WebAuthn::FakeClient.new(ORIGIN)
  end

  test 'guest cannot open passkeys page' do
    get current_user_passkeys_path

    assert_response :redirect
  end

  test 'user registers passkey and logs in with it' do
    user = users(:kimura)
    login_with_password(user)

    assert_difference -> { user.passkeys.count }, 1 do
      register_passkey(name: 'MacBook')
    end
    assert_response :created
    assert_equal current_user_passkeys_path, response.parsed_body['location']
    passkey = user.passkeys.last
    assert_equal 'MacBook', passkey.name
    assert_not_nil user.reload.webauthn_id

    get current_user_passkeys_path
    assert_select "#passkey_#{passkey.id}", text: /MacBook/

    reset!
    login_with_passkey(user)

    assert_response :ok
    assert_equal root_url, response.parsed_body['location']
    assert_equal user.id.to_s, session[:user_id]
    assert_not_nil passkey.reload.last_used_at
  end

  test 'registration options exclude registered passkeys and require user verification' do
    user = users(:kimura)
    login_with_password(user)
    register_passkey(name: 'MacBook')

    post options_current_user_passkeys_path, as: :json

    options = response.parsed_body
    assert_equal [user.passkeys.last.external_id], options['excludeCredentials'].pluck('id')
    assert_equal 'required', options.dig('authenticatorSelection', 'residentKey')
    assert_equal 'required', options.dig('authenticatorSelection', 'userVerification')
  end

  test 'passkey without name is not registered' do
    login_with_password(users(:kimura))

    assert_no_difference -> { Passkey.count } do
      register_passkey(name: '')
    end
    assert_response :unprocessable_entity
    assert_includes response.parsed_body['errors'], '名前を入力してください'
  end

  test 'passkey created for another origin is not registered' do
    login_with_password(users(:kimura))
    @client = WebAuthn::FakeClient.new('https://evil.example.com')

    assert_no_difference -> { Passkey.count } do
      register_passkey(name: 'MacBook')
    end
    assert_response :unprocessable_entity
  end

  test 'passkey login without user verification fails' do
    user = users(:kimura)
    login_with_password(user)
    register_passkey(name: 'MacBook')
    reset!

    login_with_passkey(user, user_verified: false)

    assert_login_failed
  end

  test 'passkey login with mismatched user handle fails' do
    user = users(:kimura)
    login_with_password(user)
    register_passkey(name: 'MacBook')
    reset!

    login_with_passkey(user, user_handle: WebAuthn.generate_user_id)

    assert_login_failed
  end

  test 'passkey login with unregistered passkey fails' do
    user = users(:kimura)
    login_with_password(user)
    register_passkey(name: 'MacBook')
    user.passkeys.destroy_all
    reset!

    login_with_passkey(user)

    assert_login_failed
  end

  test 'passkey login without challenge fails' do
    user = users(:kimura)
    login_with_password(user)
    register_passkey(name: 'MacBook')
    reset!

    credential = @client.get(challenge: WebAuthn.configuration.encoder.encode(SecureRandom.random_bytes(32)),
                             user_verified: true, user_handle: WebAuthn.configuration.encoder.decode(user.reload.webauthn_id))
    post passkey_sessions_path, params: { credential: }, as: :json

    assert_login_failed
  end

  test 'replaying used challenge with old session cookie fails' do
    user = users(:kimura)
    login_with_password(user)
    register_passkey(name: 'MacBook')
    reset!

    post passkey_session_options_path, as: :json
    old_cookies = cookies.to_hash
    credential = @client.get(challenge: response.parsed_body['challenge'], user_verified: true, sign_count: 0,
                             user_handle: WebAuthn.configuration.encoder.decode(user.reload.webauthn_id))
    post passkey_sessions_path, params: { credential: }, as: :json
    assert_response :ok

    reset!
    old_cookies.each { |name, value| cookies[name] = value }
    post passkey_sessions_path, params: { credential: }, as: :json

    assert_login_failed
  end

  test 'retired user cannot log in with passkey' do
    user = users(:kimura)
    login_with_password(user)
    register_passkey(name: 'MacBook')
    reset!
    user.update_column(:retired_on, Date.current) # rubocop:disable Rails/SkipsModelValidations

    login_with_passkey(user)

    assert_response :unprocessable_entity
    assert_equal '退会したユーザーです。', flash[:alert]
    assert_nil session[:user_id]
  end

  test 'user can delete only own passkey' do
    user = users(:kimura)
    login_with_password(user)
    register_passkey(name: 'MacBook')
    passkey = user.passkeys.last

    reset!
    login_with_password(users(:hajime))
    delete current_user_passkey_path(passkey)
    assert_response :not_found

    reset!
    login_with_password(user)
    assert_difference -> { Passkey.count }, -1 do
      delete current_user_passkey_path(passkey)
    end
    assert_redirected_to current_user_passkeys_path
  end

  test 'passkeys link is shown on profile edit page' do
    login_with_password(users(:kimura))

    get edit_current_user_path

    assert_select 'a[href=?]', current_user_passkeys_path
  end

  private

  def login_with_password(user)
    post user_sessions_path, params: { user: { login: user.login_name, password: 'testtest' } }
  end

  def register_passkey(name:)
    post options_current_user_passkeys_path, as: :json
    options = response.parsed_body
    credential = @client.create(challenge: options['challenge'], user_verified: true)
    post current_user_passkeys_path, params: { name:, credential: }, as: :json
  end

  def login_with_passkey(user, user_handle: user.reload.webauthn_id, user_verified: true)
    post passkey_session_options_path, as: :json
    options = response.parsed_body
    credential = @client.get(challenge: options['challenge'], user_verified:,
                             user_handle: WebAuthn.configuration.encoder.decode(user_handle))
    post passkey_sessions_path, params: { credential:, remember: '1' }, as: :json
  end

  def assert_login_failed
    assert_response :unprocessable_entity
    assert_equal login_path, response.parsed_body['location']
    assert_equal 'パスキーでログインできませんでした。', flash[:alert]
    assert_nil session[:user_id]
  end
end

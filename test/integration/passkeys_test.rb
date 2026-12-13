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

  test 'user registers passkey' do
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
end

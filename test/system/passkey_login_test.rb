# frozen_string_literal: true

require 'application_system_test_case'

class PasskeyLoginTest < ApplicationSystemTestCase
  # WebAuthnのRP IDにIPアドレスは使えないため、localhostで開く。
  setup do
    @original_app_host = Capybara.app_host
    Capybara.app_host = "http://localhost:#{Capybara.current_session.server.port}"
  end

  teardown do
    Capybara.app_host = @original_app_host
  end

  test 'register passkey and log in with it' do
    add_virtual_authenticator

    login_user 'kimura', 'testtest'
    assert_text 'ログインしました。'

    visit '/current_user/passkeys'
    assert_text '登録済みのパスキーはありません。'
    fill_in '名前', with: 'テスト用の認証器'
    click_button 'パスキーを登録する'
    assert_text 'パスキーを登録しました。'
    assert_text 'テスト用の認証器'

    logout
    visit '/login'
    click_button 'パスキーでログイン'
    assert_text 'ログインしました。'
    assert_current_path '/'

    visit '/current_user/passkeys'
    assert_no_text '未使用'
  end

  private

  def add_virtual_authenticator
    page.driver.with_playwright_page do |playwright_page|
      @cdp_session = playwright_page.context.new_cdp_session(playwright_page)
      @cdp_session.send_message('WebAuthn.enable')
      @cdp_session.send_message('WebAuthn.addVirtualAuthenticator', params: {
                                  options: {
                                    protocol: 'ctap2',
                                    transport: 'internal',
                                    hasResidentKey: true,
                                    hasUserVerification: true,
                                    isUserVerified: true,
                                    automaticPresenceSimulation: true
                                  }
                                })
    end
  end
end

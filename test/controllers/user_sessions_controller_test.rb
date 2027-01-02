# frozen_string_literal: true

require 'test_helper'

class UserSessionsControllerTest < ActionDispatch::IntegrationTest
  test 'anonymous users can view the login page' do
    get login_path

    assert_login_page
  end

  test 'JSON requests by Accept header are not acceptable' do
    get login_path, headers: { 'Accept' => 'application/json' }

    assert_not_acceptable_without_exception
  end

  test 'JSON requests by path extension are not acceptable' do
    get login_path(format: :json)

    assert_not_acceptable_without_exception
  end

  test 'JSON requests to the resource route are not acceptable' do
    get new_user_session_path, headers: { 'Accept' => 'application/json' }

    assert_not_acceptable_without_exception
  end

  test 'unregistered format requests are not acceptable' do
    get login_path(format: :unregistered)

    assert_not_acceptable_without_exception
  end

  test 'requests accepting HTML after another format view the login page' do
    get login_path, headers: { 'Accept' => 'application/json, text/html' }

    assert_login_page
  end

  test 'requests accepting any format view the login page' do
    get login_path, headers: { 'Accept' => '*/*' }

    assert_login_page
  end

  test 'failed login still shows the login page with an alert' do
    post user_sessions_path, params: { user: { login: 'kimura', password: 'wrong-password' } }

    assert_login_page
    assert_includes response.body, 'ユーザー名かパスワードが違います。'
  end

  test 'GitHub login rejects a hibernated user and shows a comeback link' do
    get_github_callback(users(:kyuukai))

    assert_nil session[:user_id]
    assert_redirected_to login_path

    follow_redirect!

    assert_login_page
    assert_select '.flash.is-alert .flash__message', text: '休会中です。休会復帰ページから手続きをお願いします。' do
      assert_select "a[href='#{new_comeback_path}']", text: '休会復帰ページ'
    end
  end

  test 'GitHub login rejects a user who has completed training' do
    get_github_callback(users(:kensyuowata))

    assert_nil session[:user_id]
    assert_redirected_to login_path

    follow_redirect!

    assert_login_page
    assert_select '.flash.is-alert .flash__message', text: '研修終了したユーザーです。'
  end

  private

  def get_github_callback(user)
    previous_test_mode = OmniAuth.config.test_mode
    previous_github_mock = OmniAuth.config.mock_auth[:github]
    github_id = '10533'
    user.update!(github_id: github_id)
    OmniAuth.config.test_mode = true
    OmniAuth.config.add_mock(:github, uid: github_id)

    get '/auth/github/callback'
  ensure
    OmniAuth.config.mock_auth[:github] = previous_github_mock
    OmniAuth.config.test_mode = previous_test_mode
  end

  def assert_login_page
    assert_response :success
    assert_equal 'text/html', response.media_type
    assert_select 'h1.auth-form__title', text: 'ログイン'
    assert_select "form[action='#{user_sessions_path}']"
  end

  def assert_not_acceptable_without_exception
    assert_response :not_acceptable
    assert_empty response.body
  end
end

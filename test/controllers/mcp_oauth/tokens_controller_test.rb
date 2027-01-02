# frozen_string_literal: true

require 'test_helper'

class McpOauth::TokensControllerTest < ActionDispatch::IntegrationTest
  setup do
    @application = Doorkeeper::Application.create!(name: 'Token endpoint test', redirect_uri: 'https://example.invalid/callback', scopes: 'read')
  end

  test 'asks the client to retry when the database cannot be reached during a token exchange' do
    grant = create_grant
    warnings = []
    unreachable = ->(*) { raise ActiveRecord::DatabaseConnectionError.hostname_error('/cloudsql/example') }

    Rails.logger.stub(:warn, ->(*arguments) { warnings << arguments.first if arguments.any? }) do
      Doorkeeper::Application.stub(:find_by, unreachable) do
        exchange(grant)
      end
    end

    assert_response :service_unavailable
    assert_equal({ 'error' => 'temporarily_unavailable' }, response.parsed_body)
    expected_warning = {
      'event' => 'oauth_token_database_unavailable',
      'error_class' => 'ActiveRecord::DatabaseConnectionError',
      'request_id' => response.headers['X-Request-Id']
    }
    assert_equal expected_warning, JSON.parse(warnings.grep(/oauth_token_database_unavailable/).sole)

    exchange(grant)
    assert_response :ok
    assert response.parsed_body['access_token'].present?
  end

  test 'keeps the authorization code usable when the database connection drops while issuing the token' do
    grant = create_grant
    dropped = ->(*) { raise ActiveRecord::ConnectionFailed, 'server closed the connection unexpectedly' }

    assert_no_difference -> { Doorkeeper::AccessToken.count } do
      Doorkeeper::AccessToken.stub(:find_or_create_for, dropped) do
        exchange(grant)
      end
    end

    assert_response :service_unavailable
    assert_equal({ 'error' => 'temporarily_unavailable' }, response.parsed_body)
    assert_not grant.reload.revoked?

    exchange(grant)
    assert_response :ok
    assert grant.reload.revoked?
  end

  test 'keeps the token valid when the database cannot be reached during revocation' do
    token = Doorkeeper::AccessToken.create!(application: @application, resource_owner_id: users(:kimura).id, scopes: 'read', expires_in: 7200)
    unreachable = ->(*) { raise ActiveRecord::DatabaseConnectionError.hostname_error('/cloudsql/example') }

    Doorkeeper::Application.stub(:find_by, unreachable) do
      post oauth_revoke_path, params: client_credentials.merge(token: token.token)
    end

    assert_response :service_unavailable
    assert_equal({ 'error' => 'temporarily_unavailable' }, response.parsed_body)
    assert_not token.reload.revoked?
  end

  test 'does not hide other failures during a token exchange' do
    grant = create_grant

    [ActiveRecord::ConnectionTimeoutError, ActiveRecord::StatementInvalid, NoMethodError].each do |error_class|
      assert_raises(error_class) do
        Doorkeeper::Application.stub(:find_by, ->(*) { raise error_class, 'unexpected failure' }) do
          exchange(grant)
        end
      end
    end
  end

  private

  def create_grant
    Doorkeeper::AccessGrant.create!(
      application: @application, resource_owner_id: users(:kimura).id,
      redirect_uri: @application.redirect_uri, scopes: 'read', expires_in: 600
    )
  end

  def exchange(grant)
    post oauth_token_path, params: client_credentials.merge(grant_type: 'authorization_code', code: grant.token, redirect_uri: @application.redirect_uri)
  end

  def client_credentials
    { client_id: @application.uid, client_secret: @application.secret }
  end
end

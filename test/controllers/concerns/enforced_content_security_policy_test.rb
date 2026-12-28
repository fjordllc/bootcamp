# frozen_string_literal: true

require 'test_helper'

class EnforcedContentSecurityPolicyTest < ActiveSupport::TestCase
  # アプリ共通の認証などを挟まず、CSPの宣言だけを確かめる。
  class EnforcedController < ActionController::Base # rubocop:disable Rails/ApplicationController
    include EnforcedContentSecurityPolicy

    enforce_content_security_policy do |policy|
      policy.script_src :report_sample
      policy.style_src :self, :unsafe_inline
    end

    def show
      render plain: content_security_policy_nonce
    end
  end

  test 'enforces its own policy whatever the site-wide policy is' do
    [true, false].each do |report_only|
      headers, nonce = request_with(report_only:)

      assert_predicate nonce, :present?
      assert_equal "script-src 'report-sample' 'nonce-#{nonce}'; style-src 'self' 'unsafe-inline'",
                   headers['content-security-policy']
      assert_nil headers['content-security-policy-report-only']
    end
  end

  test 'uses a different nonce for each request' do
    assert_not_equal request_with(report_only: true).last, request_with(report_only: true).last
  end

  private

  def request_with(report_only:)
    site_policy = ActionDispatch::ContentSecurityPolicy.new do |policy|
      policy.script_src_elem :self, :unsafe_inline
      policy.img_src :none
    end
    env = Rack::MockRequest.env_for('/').merge(
      Rails.application.env_config,
      ActionDispatch::ContentSecurityPolicy::Request::POLICY => site_policy,
      ActionDispatch::ContentSecurityPolicy::Request::POLICY_REPORT_ONLY => report_only
    )
    _status, headers, body = ActionDispatch::ContentSecurityPolicy::Middleware.new(EnforcedController.action(:show)).call(env)
    [headers, body.each.to_a.join]
  end
end

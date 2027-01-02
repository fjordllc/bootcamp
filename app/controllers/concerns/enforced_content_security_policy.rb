# frozen_string_literal: true

# ユーザーが書いた内容を載せる画面で、サイト全体の設定に左右されずにContent Security Policyを強制する。
# Rails標準のcontent_security_policyは全体の設定を引き継ぐため、全体をReport-Onlyにすると強制も外れる。
module EnforcedContentSecurityPolicy
  extend ActiveSupport::Concern

  class_methods do
    # 全体の設定は引き継がないので、必要な許可はすべてブロックに書く。
    def enforce_content_security_policy(**options, &block)
      before_action(**options) do
        request.content_security_policy = ActionDispatch::ContentSecurityPolicy.new(&block)
        request.content_security_policy_report_only = false
        request.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
        # style-srcにもnonceを付けると:unsafe_inlineが無視され、本文のstyle属性が効かなくなる。
        request.content_security_policy_nonce_directives = %w[script-src]
      end
    end
  end
end

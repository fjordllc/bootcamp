# frozen_string_literal: true

# 変更届1回分の書類。印刷画面からPDFにする。
class Paper::FilingDocumentsController < PaperController
  # 受講生も編集できるDocsの本文を載せるため、本文に書かれたスクリプトは実行させない。
  content_security_policy do |policy|
    policy.script_src :strict_dynamic
    policy.object_src :none
    policy.base_uri :none
  end
  before_action :use_script_nonce

  def show
    @course_filing = CourseFiling.find(params[:course_filing_id])
    document = @course_filing.documents.find { |item| item.id == params[:id] }
    raise ActiveRecord::RecordNotFound unless document

    render document.id
  end

  private

  def use_script_nonce
    request.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  end
end

# frozen_string_literal: true

# 変更届1回分の書類。印刷画面からPDFにする。
class Paper::FilingDocumentsController < PaperController
  # 本文に埋め込める外部サイト。このサイト自身を許すと、埋め込んだDocsのスクリプトから書類を操作できてしまう。
  FRAME_HOSTS = %w[https://www.youtube.com https://www.youtube-nocookie.com https://player.vimeo.com
                   https://hatenablog-parts.com].freeze

  # 受講生も編集できるDocsの本文を載せるため、本文に書かれたスクリプトは実行させない。
  # 許すのはnonceの付いたこのサイトのスクリプトだけ。Xの投稿は、外部のスクリプトを読まずに文章のまま載せる。
  content_security_policy do |policy|
    policy.script_src :report_sample
    policy.frame_src(*FRAME_HOSTS)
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

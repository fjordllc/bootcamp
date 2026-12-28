# frozen_string_literal: true

# 変更届1回分の書類。印刷画面からPDFにする。
class Paper::FilingDocumentsController < PaperController
  include EnforcedContentSecurityPolicy

  # 本文に埋め込める外部サイト。markdown-sanitizer.jsのALLOWED_EMBEDSで許可したものは、ここでも許可する。
  # このサイト自身を許すと、埋め込んだDocsのスクリプトから書類を操作できてしまう。
  FRAME_HOSTS = %w[https://www.youtube.com https://youtube.com https://www.youtube-nocookie.com
                   https://player.vimeo.com https://hatenablog-parts.com https://speakerdeck.com/player/
                   https://docs.google.com/forms/d/e/ https://codepen.io].freeze

  # 受講生も編集できるDocsの本文を載せるため、本文に書かれたスクリプトは実行させない。
  # 許すのはnonceの付いたこのサイトのスクリプトだけ。Xの投稿は、外部のスクリプトを読まずに文章のまま載せる。
  enforce_content_security_policy do |policy|
    policy.default_src :self, :https
    policy.script_src :report_sample
    policy.style_src :self, :https, :unsafe_inline
    policy.font_src :self, :https, :data
    policy.img_src :self, :https, :data, :blob
    policy.frame_src(*FRAME_HOSTS)
    policy.frame_ancestors :self
    policy.object_src :none
    policy.base_uri :none
  end

  def show
    @course_filing = CourseFiling.find(params[:course_filing_id])
    document = @course_filing.documents.find { |item| item.id == params[:id] }
    raise ActiveRecord::RecordNotFound unless document

    render document.id
  end
end

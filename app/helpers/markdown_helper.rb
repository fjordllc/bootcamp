# frozen_string_literal: true

module MarkdownHelper
  include ActionView::Helpers::OutputSafetyHelper

  def md2html(text)
    return '' if text.nil?

    html = Kramdown::Document.new(text, input: 'GFM', hard_wrap: true).to_html
    doc = Nokogiri::HTML::DocumentFragment.parse(html)
    # sanitizeはタグだけを外して中身の文字を残すため、先に要素ごと取り除く。
    # 閉じ忘れたタグは続きの本文を中身として取り込んでいるので、文字を残す。
    doc.css('script, style').each { |element| element.remove if closed_in_source?(element, text) }
    doc.css('img').each do |img|
      img.remove_attribute('width')
      img.remove_attribute('height')
      img['style'] = [img['style'], 'max-width: 100%;'].compact.join(' ')
    end
    sanitize(doc.to_html,
             tags: %w[a abbr b blockquote br code dd del details div dl dt em figcaption figure h1 h2 h3 h4 h5 h6 hr i img
                      li ol p pre s small span strong sub summary sup table tbody td th thead tr ul],
             attributes: %w[alt class colspan href rel rowspan src style target title])
  end

  def md_summary(comment, word_count)
    summary = ActionView::Base.full_sanitizer.sanitize(md2html(comment)).gsub(/[\r\n]/, '')
    simple_format(truncate(summary, length: word_count))
  end

  def escape_special_chars(text)
    text.gsub('&', '&amp;')
        .gsub('<', '&lt;')
        .gsub('>', '&gt;')
  end

  def md2plain_text(markdown_content)
    return '' if markdown_content.blank?

    html_content = md2html(markdown_content)
    ActionView::Base.full_sanitizer.sanitize(html_content).strip
  end

  private

  # Kramdownは閉じ忘れたタグを補うので、中身の直後に閉じタグがあるかを元の本文で確かめる。
  # リストや引用の中では字下げと「>」が外れるため、空白と「>」は無視して比べる。
  def closed_in_source?(element, source)
    content, original = [element.text, source].map { |string| string.gsub(/[\s>]/, '').downcase }
    original.include?("#{content}</#{element.name}")
  end
end

# frozen_string_literal: true

module MarkdownHelper
  include ActionView::Helpers::OutputSafetyHelper

  def md2html(text)
    return '' if text.nil?

    html = Kramdown::Document.new(text, input: 'GFM', hard_wrap: true).to_html
    doc = Nokogiri::HTML::DocumentFragment.parse(html)
    remove_closed_scripts_and_styles(doc, text)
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

  # sanitizeはタグだけを外して中身の文字を残すため、先に要素ごと取り除く。
  # ただしKramdownは、閉じ忘れたタグに続きの本文を取り込んで閉じる。そのときは文字を残すため、
  # 中身の直後に閉じタグがあるかを元の本文で確かめる。
  def remove_closed_scripts_and_styles(doc, source)
    elements = doc.css('script, style')
    return if elements.empty?

    original = squeeze_for_comparison(source)
    elements.each { |element| element.remove if original.include?("#{squeeze_for_comparison(element.text)}</#{element.name}") }
  end

  # リストや引用の中では字下げと「>」が外れるため、空白と「>」は無視して比べる
  def squeeze_for_comparison(string)
    string.gsub(/[\s>]/, '').downcase
  end
end

# frozen_string_literal: true

# Markdownの行のうち、コードブロックの外にあるものだけを取り出す。
class CurriculumMarkdown
  LIST_MARKER = /(?:[-*+]|\d+[.)])\s+/
  FENCE = /\A\s*(?:#{LIST_MARKER.source})*(?<mark>`{3,}(?=[^`]*\z)|~{3,})/
  LIST_ITEM = /\A\s*(?:[-*+]|\d+[.)])\s/
  INDENT = /\A(?: {4}|\t)/

  def initialize(lines)
    @lines = lines
  end

  def lines_without_code
    @fence = nil
    @in_list = false
    @after_blank = true
    @lines.reject { |line| fenced?(line) || indented_code?(line) || fence_start?(line) }
  end

  private

  # 閉じていないコードブロックは、リストの中ならリストの終わりまで、それ以外は最後まで続く。
  def fenced?(line)
    @fence = nil if @in_list && line.start_with?(/\S/)
    return false unless @fence

    if line.match?(/\A\s*#{Regexp.escape(@fence)}#{Regexp.escape(@fence[0])}*\s*\z/)
      @fence = nil
      @after_blank = true
    end
    true
  end

  # 空行の後の4文字以上の字下げはコードになる。リストの中では項目の続きなので、コードとみなさない。
  def indented_code?(line)
    return true if @after_blank && !@in_list && line.present? && line.match?(INDENT)

    @after_blank = line.blank?
    @in_list = LIST_ITEM.match?(line) || (@in_list && line.start_with?(/\s/)) unless @after_blank
    false
  end

  def fence_start?(line)
    return false if !@in_list && line.match?(INDENT)

    @fence = line[FENCE, :mark]
    @fence.present?
  end
end

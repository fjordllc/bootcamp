# frozen_string_literal: true

# Markdownの行のうち、コードブロックの外にあるものだけを取り出す。
class CurriculumMarkdown
  FENCE = /\A\s*(?<mark>`{3,}(?=[^`]*\z)|~{3,})/
  LIST_ITEM = /\A\s*(?:[-*+]|\d+[.)])\s/
  INDENT = /\A(?: {4}|\t)/

  def initialize(lines)
    @lines = lines
  end

  def lines_without_code
    @fence = nil
    @in_list = false
    @after_blank = true
    @lines.reject { |line| fenced?(line) || indented_code?(line) }
  end

  private

  # 閉じていないコードブロックは、最後まで続くものとして扱う。
  def fenced?(line)
    if @fence
      @fence = nil if line.match?(/\A\s*#{Regexp.escape(@fence)}#{Regexp.escape(@fence[0])}*\s*\z/)
      true
    else
      @fence = line[FENCE, :mark]
      @fence.present?
    end
  end

  # 空行の後の4文字以上の字下げはコードになる。リストの中では項目の続きなので、コードとみなさない。
  def indented_code?(line)
    return true if @after_blank && !@in_list && line.present? && line.match?(INDENT)

    @after_blank = line.blank?
    @in_list = LIST_ITEM.match?(line) || (@in_list && line.start_with?(/\s/)) unless @after_blank
    false
  end
end

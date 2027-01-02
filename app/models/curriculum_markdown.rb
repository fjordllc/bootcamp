# frozen_string_literal: true

# Markdownの行を、コードブロックの内と外に分けて扱う。
class CurriculumMarkdown
  LIST_MARKER = /(?:[-*+]|\d+[.)])\s+/
  FENCE = /\A\s*(?:#{LIST_MARKER.source})*(?<mark>`{3,}(?=[^`]*\z)|~{3,})/
  LIST_ITEM = /\A\s*(?:[-*+]|\d+[.)])\s/
  INDENT = /\A(?: {4}|\t)/
  HEADING = /\A\#{1,6}\s+(?<text>.+)\z/
  IMAGE = /!\[(?<alt>[^\[\]\n]*)\]\((?<src>[^()\s]+)(?:\s+"[^"\n]*")?\)/
  LINK = /\[(?<text>(?:!\[[^\[\]\n]*\]\([^()\n]*\)|[^\[\]\n])*)\]\(\s*<?(?<url>(?:[^\s<>()]|\([^\s<>()]*\))+)>?(?:\s+"[^"\n]*")?\s*\)/
  # 「\」で打ち消された記号。「\」が続く数の偶奇を間違えないよう、2文字ずつ読む。
  ESCAPED = /(?<escaped>\\[[:punct:]`])/
  CODE = /(?<!`)(?<tick>`+)(?!`)(?<code>.+?)(?<!`)\k<tick>(?!`)/
  HTML_TAG = %r{(?<html></?[a-zA-Z](?:"[^"\n]*"|'[^'\n]*'|[^"'<>\n])*>)}
  TOKEN = /#{ESCAPED.source}|#{CODE.source}|#{HTML_TAG.source}|#{IMAGE.source}|#{LINK.source}/
  STRONG = /\*\*(?=\S)(?<strong>.+?)(?<=\S)\*\*/

  class << self
    # 印刷する書類で読めるよう、強調やリンクの記号を外す。リンク先の変更も見えるように、URLは残す。
    # URLやHTMLの属性にある「**」を太字とみなさないよう、先に取り分けておく。目印のNULはDBの文章には入らない。
    def plain_inline(text)
      kept = []
      marked = text.gsub(TOKEN) do
        kept << plain_token(Regexp.last_match)
        "\0#{kept.size - 1}\0"
      end
      marked.gsub(STRONG, '\k<strong>').gsub(/\0(\d+)\0/) { kept[Regexp.last_match(1).to_i] }
    end

    private

    def plain_token(match)
      kept = match[:escaped] || match[:html]
      return kept if kept
      return match[:code].sub(/\A (.*\S.*) \z/, '\1') if match[:code]
      return match[:alt].present? ? "画像「#{match[:alt]}」（#{match[:src]}）" : "画像（#{match[:src]}）" if match[:src]

      label = plain_inline(match[:text])
      label.blank? || label == match[:url] ? match[:url] : "#{label}（#{match[:url]}）"
    end
  end

  def initialize(lines)
    @lines = lines
  end

  def lines_without_code
    @lines.zip(kinds).filter_map { |line, kind| line if kind == :text }
  end

  # 記号を外した行。元の行と1行ずつ対応する。コードの中身は変えず、囲みの行は空行にする。
  def plain_lines
    @lines.zip(kinds).map do |line, kind|
      case kind
      when :code then line
      when :fence then ''
      else plain_line(line)
      end
    end
  end

  private

  def plain_line(line)
    heading = line[HEADING, :text]
    heading ? "■ #{self.class.plain_inline(heading)}" : self.class.plain_inline(line)
  end

  def kinds
    @fence = nil
    @in_list = false
    @after_blank = true
    @lines.map { |line| kind(line) }
  end

  def kind(line)
    return @fence ? :code : :fence if fenced?(line)
    return :code if indented_code?(line)

    fence_start?(line) ? :fence : :text
  end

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

# frozen_string_literal: true

# 2つの文章を行ごとに比べ、続けて変わった行を1つのまとまりにする。
class CurriculumDiff::TextDiff
  Chunk = Data.define(:heading, :before, :after)
  Line = Data.define(:mark, :text, :plain)
  BLANK_LINE = '（空行）'

  # markdownなら、変更点を記号のない文章にする。
  def initialize(before, after, markdown: false)
    @before = normalize(before)
    @after = normalize(after)
    @markdown = markdown
  end

  def chunks
    return [] if @before == @after

    lines = marked_lines
    groups(lines).filter_map do |indexes|
      before, after = texts(lines.values_at(*indexes))
      Chunk.new(heading: heading(lines[0...indexes.first]), before:, after:) if before != after
    end
  end

  private

  # 記号を外すと違いが見えなくなる変更は、元の書き方のまま載せる。
  def texts(changed)
    sides = %w[+ -].map { |other| changed.reject { |line| line.mark == other } }
    raw, plain = %i[text plain].map { |form| sides.map { |lines| visible_text(lines.map(&form)) } }
    plain.uniq.one? || (plain - raw).include?(BLANK_LINE) ? raw : plain
  end

  # フォームからの保存では改行がCRLFになるため、改行の違いは変更とみなさない。
  def normalize(text)
    lines = text.to_s.gsub(/\r\n?/, "\n").chomp
    lines.empty? ? '' : "#{lines}\n"
  end

  # 前後の空行は省く。字下げはMarkdownの意味が変わるので残す。空行だけの変更は、見て分かるように書く。
  def visible_text(lines)
    return '' if lines.empty?

    lines.join("\n").sub(/\A(?:[ \t]*\n)+/, '').sub(/(?:\n[ \t]*)+\z/, '').then { |text| text.presence || BLANK_LINE }
  end

  def marked_lines
    plain_before, plain_after = [@before, @after].map { |text| plain_lines(text).each }
    # 1行ずつ対応させるため、変わっていない行も省かせない。
    context = [@before, @after].sum { |text| text.count("\n") }
    Diffy::Diff.new(@before, @after, context:).map do |line|
      old_text = plain_before.next unless line[0] == '+'
      new_text = plain_after.next unless line[0] == '-'
      Line.new(mark: line[0], text: line[1..].chomp, plain: new_text || old_text)
    end
  end

  def plain_lines(text)
    lines = text.lines(chomp: true)
    @markdown ? CurriculumMarkdown.new(lines).plain_lines : lines
  end

  # 間に空行しかない変更は、1つのまとまりにする。
  def groups(lines)
    changed = lines.each_index.reject { |i| lines[i].mark == ' ' }
    changed.slice_when { |a, b| lines[(a + 1)...b].any? { |line| line.text.present? } }.map { |indexes| (indexes.first..indexes.last).to_a }
  end

  # 変更した場所より前にある、いちばん近い見出し
  def heading(previous_lines)
    texts = previous_lines.reject { |line| line.mark == '-' }.map(&:text)
    text = CurriculumMarkdown.new(texts).lines_without_code.reverse_each.lazy.filter_map { |line| line[CurriculumMarkdown::HEADING, :text] }.first
    text && CurriculumMarkdown.plain_inline(text)
  end
end

# frozen_string_literal: true

# 2つの文章を行ごとに比べ、続けて変わった行を1つのまとまりにする。
class CurriculumDiff::TextDiff
  Chunk = Data.define(:heading, :before, :after)
  BLANK_LINE = '（空行）'
  HEADING = /\A\#{1,6}\s+(?<text>.+)\z/

  def initialize(before, after)
    @before = normalize(before)
    @after = normalize(after)
  end

  def chunks
    return [] if @before == @after

    lines = marked_lines
    groups(lines).filter_map do |indexes|
      changed = lines.values_at(*indexes)
      before, after = %w[+ -].map { |other| visible_text(changed.reject { |mark, _| mark == other }.map(&:last)) }
      Chunk.new(heading: heading(lines[0...indexes.first]), before:, after:) if before != after
    end
  end

  private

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
    Diffy::Diff.new(@before, @after).map { |line| [line[0], line[1..].chomp] }
  end

  # 間に空行しかない変更は、1つのまとまりにする。
  def groups(lines)
    changed = lines.each_index.reject { |i| lines[i][0] == ' ' }
    changed.slice_when { |a, b| lines[(a + 1)...b].any? { |_, text| text.present? } }.map { |indexes| (indexes.first..indexes.last).to_a }
  end

  # 変更した場所より前にある、いちばん近い見出し
  def heading(previous_lines)
    texts = previous_lines.reject { |mark, _| mark == '-' }.map(&:last)
    CurriculumMarkdown.new(texts).lines_without_code.reverse_each.lazy.filter_map { |text| text[HEADING, :text] }.first
  end
end

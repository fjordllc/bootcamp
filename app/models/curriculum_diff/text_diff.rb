# frozen_string_literal: true

# 2つの文章を行ごとに比べ、続けて変わった行を1つのまとまりにする。
class CurriculumDiff::TextDiff
  Chunk = Data.define(:heading, :before, :after)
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
      before, after = %w[- +].map { |mark| changed.reject { |line| line[0] == (mark == '-' ? '+' : '-') }.map(&:last).join("\n").strip }
      Chunk.new(heading: heading(lines[0...indexes.first]), before:, after:) if before != after
    end
  end

  private

  # フォームからの保存では改行がCRLFになるため、改行の違いは変更とみなさない。
  def normalize(text)
    lines = text.to_s.gsub(/\r\n?/, "\n").chomp
    lines.empty? ? '' : "#{lines}\n"
  end

  def marked_lines
    Diffy::Diff.new(@before, @after).map { |line| [line[0], line[1..].chomp] }
  end

  # 間に空行しかない変更は、1つのまとまりにする。
  def groups(lines)
    changed = lines.each_index.reject { |i| lines[i][0] == ' ' }
    changed.slice_when { |a, b| lines[(a + 1)...b].any? { |_, text| text.present? } }.map { |indexes| (indexes.first..indexes.last).to_a }
  end

  def heading(previous_lines)
    previous_lines.reverse_each do |_, text|
      match = HEADING.match(text)
      return match[:text] if match
    end
    nil
  end
end

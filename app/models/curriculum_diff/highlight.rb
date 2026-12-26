# frozen_string_literal: true

# 変更後の文章のうち、変わった部分を赤字にできるように分ける。
class CurriculumDiff::Highlight
  Part = Data.define(:text, :changed)
  WORD = /[[:alnum:]_.-]/

  def initialize(before, after)
    @before = before
    @after = after
  end

  def parts
    lines = line_groups.flat_map { |old_lines, new_lines| group_parts(old_lines, new_lines) }
    lines.flat_map.with_index { |line, i| i.zero? ? line : [Part.new(text: "\n", changed: false)] + line }
  end

  private

  # 続けて変わった行ごとに、変更前と変更後の行を組にする。
  def line_groups
    marked = Diffy::Diff.new("#{@before}\n", "#{@after}\n").map { |line| [line[0], line[1..].chomp] }
    return [[[@after], [@after]]] if marked.empty?

    marked.chunk_while { |a, b| (a[0] == ' ') == (b[0] == ' ') }.map do |chunk|
      %w[+ -].map { |other| chunk.reject { |mark, _| mark == other }.map(&:last) }
    end
  end

  def group_parts(old_lines, new_lines)
    return new_lines.map { |line| [Part.new(text: line, changed: true)] } unless old_lines.size == new_lines.size

    old_lines.zip(new_lines).map { |old_line, new_line| line_parts(old_line, new_line) }
  end

  def line_parts(old_line, new_line)
    return [Part.new(text: new_line, changed: false)] if old_line == new_line

    head = common_length(old_line, new_line)
    tail = common_length(old_line[head..].reverse, new_line[head..].reverse)
    head -= 1 while head.positive? && ascii_word?(new_line[head - 1])
    tail -= 1 while tail.positive? && ascii_word?(new_line[-tail])
    last = new_line.size - tail
    [[new_line[0...head], false], [new_line[head...last], true], [new_line[last..], false]]
      .reject { |text, _| text.empty? }.map { |text, changed| Part.new(text:, changed:) }
  end

  def common_length(one, other)
    one.each_char.zip(other.each_char).take_while { |a, b| a == b }.size
  end

  # 「sources.list」の「s」だけのように見落としやすい赤字にならないよう、英単語の途中では切らない。
  def ascii_word?(char)
    char.ascii_only? && char.match?(WORD)
  end
end

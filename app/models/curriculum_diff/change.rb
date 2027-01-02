# frozen_string_literal: true

# 1件分の変更。beforeがなければ追加、afterがなければ削除を表す。
class CurriculumDiff::Change
  Item = Data.define(:kind, :label, :before, :after)
  MARKDOWN_LABELS = %w[本文 終了条件 解答例].freeze

  attr_reader :before, :after

  def initialize(before, after, moved: false)
    @before = before
    @after = after
    @moved = moved
  end

  def id
    current['id']
  end

  def changed?
    items.any?
  end

  # 項目の中で文章が増えただけのときは、項目自体の追加と間違えないよう「変更」とする。
  def kind_label
    return '追加' if before.nil?

    after.nil? ? '削除' : '変更'
  end

  # 新旧対照の1行ずつ。同じ項目でも離れた場所の変更は分ける。
  def items
    @items ||= if before.nil?
                 [Item.new(kind: '追加', label: nil, before: '', after: full_text(after))]
               elsif after.nil?
                 [Item.new(kind: '削除', label: nil, before: full_text(before), after: '')]
               else
                 position_items + content_items
               end
  end

  private

  def current
    after || before
  end

  def position_items
    return [] unless @moved

    [Item.new(kind: '変更', label: '順番', before: position(before), after: position(after))]
  end

  def content_items
    old_values = values(before)
    values(after).flat_map do |label, new_text|
      CurriculumDiff::TextDiff.new(old_values.fetch(label), new_text, markdown: MARKDOWN_LABELS.include?(label)).chunks.map do |chunk|
        Item.new(kind: kind(chunk), label: chunk.heading || label, before: chunk.before, after: chunk.after)
      end
    end
  end

  def plain(markdown)
    CurriculumMarkdown.new(markdown.to_s.lines(chomp: true)).plain_lines.join("\n").gsub(/\A\n+|\n+\z/, '')
  end

  def kind(chunk)
    return '追加' if chunk.before.empty?

    chunk.after.empty? ? '削除' : '変更'
  end
end

# frozen_string_literal: true

# 変更届に付ける「補足資料」。変更した場所を、教材のページと変更前後で並べる。
class CourseFiling::Supplement
  Row = Data.define(:number, :page_before, :page_after, :exercise_before, :exercise_after, :major, :minor, :kind, :label, :before, :after) do
    # 印刷でおよそ何行になるか
    def long?
      [before, after].sum { |text| text.lines(chomp: true).sum { |line| (width(line) / LINE_WIDTH.to_f).ceil.clamp(1..) } } > MAX_KEPT_LINES
    end

    private

    def width(line)
      line.size + line.scan(/[^[:ascii:]]/).size
    end
  end
  # 補足資料の「変更・追加の詳細」の1行に入る半角の文字数。全角は2文字と数える。
  LINE_WIDTH = 76
  # これより長い行だけ、ページの途中で分ける。
  MAX_KEPT_LINES = 10

  def initialize(filing)
    @filing = filing
  end

  def rows
    @rows ||= @filing.diff.changes.flat_map { |change| change_rows(change) }.map.with_index(1) { |row, i| row.with(number: i) }
  end

  def missing_pages?
    (@filing.diff.practices + @filing.diff.pages).any? do |change|
      %w[before after].any? { |side| change.public_send(side) && page(change, side).blank? }
    end
  end

  def missing_exercise_pages?
    @filing.diff.practices.any? do |change|
      %w[before after].any? { |side| change.public_send(side)&.fetch('submission') && exercise_page(change, side).blank? }
    end
  end

  # この届出で手で入れたページ、その届出のページの順に使う。
  def page(change, side)
    return unless change.public_send(side)

    case change
    when CurriculumDiff::PracticeChange then details(change)["page_#{side}"].presence || filing(side).practice_page(change.id)
    when CurriculumDiff::PageChange then filing(side).pages["page-#{change.id}"]
    end
  end

  # 演習の資料のページ
  def exercise_page(change, side)
    filing(side).pages["exercise-#{change.id}"] if change.is_a?(CurriculumDiff::PracticeChange) && change.public_send(side)
  end

  private

  def filing(side)
    side == 'before' ? @filing.previous : @filing
  end

  def details(change)
    @filing.details.fetch(change.id.to_s, {})
  end

  def change_rows(change)
    change.items.map do |item|
      Row.new(number: nil, page_before: page(change, 'before'), page_after: page(change, 'after'),
              exercise_before: exercise_page(change, 'before'), exercise_after: exercise_page(change, 'after'),
              major: change.major, minor: change.minor, kind: kind(change, item),
              label: item.label, before: item.before, after: item.after)
    end
  end

  def kind(change, item)
    return item.kind unless item.kind == '変更' && change.is_a?(CurriculumDiff::PracticeChange)

    details(change)['kind'].presence || item.kind
  end
end

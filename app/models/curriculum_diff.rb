# frozen_string_literal: true

# CurriculumSnapshotのcontentを2つ比べ、変わったものだけを取り出す。
class CurriculumDiff
  attr_reader :before, :after

  delegate :empty?, to: :changes

  def initialize(before, after)
    @before = CurriculumDiff::Side.new(before)
    @after = CurriculumDiff::Side.new(after)
  end

  # 教材に載っている順に並べる。書籍自体の変更は最後に置く。
  def changes
    @changes ||= (categories + practices).sort_by(&:sort_key) + pages + books
  end

  def categories
    @categories ||= build(before.categories, after.categories, moved_category_ids, CurriculumDiff::CategoryChange)
  end

  def practices
    @practices ||= build(before.practices, after.practices, moved_practice_ids, CurriculumDiff::PracticeChange)
  end

  # 書籍の追加・削除・必読の変更はプラクティスの変更になるので、題名と価格の変更だけを扱う。
  def books
    @books ||= build(before.books, after.books, [], CurriculumDiff::BookChange)
  end

  # プラクティスからリンクしているDocs
  def pages
    @pages ||= build(before.pages, after.pages, [], CurriculumDiff::PageChange)
  end

  def curriculum_changed?
    (categories + practices).any?
  end

  def materials_changed?
    pages.any? || must_read_total_changed? || book_list(before) != book_list(after)
  end

  def must_read_total_changed?
    before.must_read_total != after.must_read_total
  end

  # 時間を初めて登録したときは、変更とみなさない。
  def learning_hours_changed?
    before.learning_hours_total.positive? && before.learning_hours_total != after.learning_hours_total
  end

  private

  def build(before_entries, after_entries, moved_ids, change_class)
    (after_entries.keys | before_entries.keys).filter_map do |id|
      change = change_class.new(before_entries[id], after_entries[id], moved: moved_ids.include?(id))
      change if change.changed?
    end
  end

  def book_list(side)
    side.books.transform_values { |book| book.values_at('title', 'must_read', 'price') }
  end

  def moved_category_ids
    CurriculumDiff::Order.moved(before.categories.keys, after.categories.keys)
  end

  def moved_practice_ids
    old_groups = before.practice_ids_by_category
    new_groups = after.practice_ids_by_category
    (old_groups.keys | new_groups.keys).flat_map do |category_id|
      old_ids = old_groups.fetch(category_id, [])
      new_ids = new_groups.fetch(category_id, [])
      changed_category = (old_ids - new_ids) + (new_ids - old_ids)
      CurriculumDiff::Order.moved(old_ids, new_ids) | changed_category
    end.uniq
  end
end

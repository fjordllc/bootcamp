# frozen_string_literal: true

# 比べる片方の内容を、IDで引ける形にする。
class CurriculumDiff::Side
  COURSE_SUFFIX = /[（(]Reスキル[）)]/

  def self.short_name(name)
    name.to_s.sub(COURSE_SUFFIX, '').strip
  end

  def initialize(content)
    @content = content
  end

  def categories
    @categories ||= numbered_categories.to_h do |category, number|
      [category['id'], category.merge('number' => number, 'major' => major(category, number))]
    end
  end

  # 同じプラクティスが複数のカテゴリーにある場合は、1件にまとめて単元を並べる。
  def practices
    @practices ||= numbered_categories.with_object({}) do |(category, number), result|
      category['practices'].each.with_index(1) do |practice, minor|
        entry = result[practice['id']] ||= practice.merge('units' => [])
        entry['units'] << { 'number' => [number, minor], 'major' => major(category, number),
                            'minor' => "#{number}.#{minor} #{self.class.short_name(practice['title'])}" }
      end
    end
  end

  def practice_ids_by_category
    @content['categories'].to_h { |category| [category['id'], category['practices'].pluck('id')] }
  end

  def books
    @books ||= practices.values.flat_map { |practice| practice['books'] }.group_by { |book| book['id'] }.transform_values do |same_books|
      same_books.first.merge('must_read' => same_books.any? { |book| book['must_read'] })
    end
  end

  # プラクティスからリンクしているDocs
  def pages
    @pages ||= @content.fetch('pages', []).index_by { |page| page['id'] }
  end

  # 演習の資料に載せる、提出物のあるプラクティス
  def exercises
    practices.values.select { |practice| practice['submission'] }
  end

  def must_read_books
    books.values.select { |book| book['must_read'] }
  end

  def reference_books
    books.values.reject { |book| book['must_read'] }
  end

  def must_read_total
    must_read_books.sum { |book| book['price'] }
  end

  def reference_total
    reference_books.sum { |book| book['price'] }
  end

  def learning_hours_entered?
    categories.values.any? { |category| category['learning_hours'] }
  end

  def learning_hours_total
    categories.values.sum { |category| category['learning_hours'].to_f }
  end

  private

  def numbered_categories
    @content['categories'].each.with_index(1)
  end

  def major(category, number)
    "#{number} #{self.class.short_name(category['name'])}"
  end
end

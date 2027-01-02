# frozen_string_literal: true

class CurriculumDiff::BookChange < CurriculumDiff::Change
  def major
    '使用書籍'
  end

  def minor
    current['title']
  end

  def name
    "書籍「#{current['title']}」"
  end

  def items
    before && after ? content_items : []
  end

  private

  def values(entry)
    { '題名' => entry['title'], '価格' => "#{entry['price'].to_fs(:delimited)}円" }
  end
end

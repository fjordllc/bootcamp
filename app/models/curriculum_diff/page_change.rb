# frozen_string_literal: true

# プラクティスからリンクしているDocsの変更
class CurriculumDiff::PageChange < CurriculumDiff::Change
  def major
    '付録 リンク先の教材'
  end

  def minor
    current['title']
  end

  def name
    "Docs「#{current['title']}」"
  end

  private

  def values(entry)
    { '題名' => entry['title'], '本文' => entry['body'] }
  end

  def full_text(entry)
    [entry['title'], plain(entry['body'])].join("\n\n")
  end
end

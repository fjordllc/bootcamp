# frozen_string_literal: true

class CurriculumDiff::CategoryChange < CurriculumDiff::Change
  def major
    current['major']
  end

  def minor
    nil
  end

  def name
    "章「#{CurriculumDiff::Side.short_name(current['name'])}」"
  end

  def sort_key
    [current['number'], 0]
  end

  private

  def position(entry)
    entry['major']
  end

  def values(entry)
    { '名前' => entry['name'], '説明' => entry['description'], '講義時間' => learning_hours_text(entry) }
  end

  # 時間を初めて登録しただけのときは、届出の変更として扱わない。空欄に戻したときは削除として扱う。
  def learning_hours_text(entry)
    before['learning_hours'] && entry['learning_hours'] ? "#{entry['learning_hours']}時間" : ''
  end

  def full_text(entry)
    [CurriculumDiff::Side.short_name(entry['name']), entry['description']].compact_blank.join("\n\n")
  end
end

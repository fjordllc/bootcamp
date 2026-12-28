# frozen_string_literal: true

class CurriculumDiff::PracticeChange < CurriculumDiff::Change
  def major
    current['units'].pluck('major').join("\n")
  end

  def minor
    current['units'].pluck('minor').join("\n")
  end

  def name
    CurriculumDiff::Side.short_name(current['title'])
  end

  def sort_key
    current['units'].first['number']
  end

  private

  def position(entry)
    entry['units'].map { |unit| "#{unit['major']} の #{unit['number'].join('.')}" }.join("\n")
  end

  def values(entry)
    {
      '題名' => entry['title'],
      '本文' => entry['description'],
      '終了条件' => entry['goal'],
      '提出物' => entry['submission'] ? 'あり' : 'なし',
      '解答例' => entry['answer'],
      '書籍' => books_text(entry)
    }
  end

  def full_text(entry)
    text = [name, plain(entry['description']), "終了条件\n#{plain(entry['goal'])}"]
    text << "解答例\n#{plain(entry['answer'])}" if entry['answer'].present?
    text << "書籍\n#{books_text(entry)}" if entry['books'].any?
    text.compact_blank.join("\n\n")
  end

  # 書籍の題名が変わっただけでプラクティスの変更にならないよう、両方にある書籍は新しい題名でそろえる。
  def books_text(entry)
    entry['books'].map { |book| "#{book['must_read'] ? '必読' : '参考'}: #{book_titles.fetch(book['id'])}" }.join("\n")
  end

  def book_titles
    @book_titles ||= begin
      titles = [before, after].compact.flat_map { |entry| entry['books'] }.to_h { |book| [book['id'], book['title']] }
      # 同じ題名の別の書籍への差し替えも変更として出るよう、IDで区別する。
      titles.to_h { |id, title| [id, titles.values.count(title) > 1 ? "#{title}（書籍ID: #{id}）" : title] }
    end
  end
end

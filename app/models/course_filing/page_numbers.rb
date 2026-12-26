# frozen_string_literal: true

# PDFから読み取ったページ番号。教材と演習の資料は別のPDFなので、資料ごとに扱う。
class CourseFiling::PageNumbers
  EXERCISE_PREFIX = 'exercise-'

  def initialize(filing, read)
    @filing = filing
    @read = read.slice(*names)
  end

  delegate :any?, :size, to: :@read

  # 読み取った資料の分だけを入れ替えた、届出全体のページ番号
  def merged
    @filing.pages.reject { |name, _| same_document?(name) }.merge(@read)
  end

  # 読み取った資料にあるはずなのに、読み取れなかった項目
  def unread_names
    names.select { |name| same_document?(name) } - @read.keys
  end

  private

  # PDFに残る項目の名前
  def names
    @names ||= begin
      curriculum = @filing.curriculum
      curriculum.practices.keys.map(&:to_s) + curriculum.pages.keys.map { |id| "page-#{id}" } +
        curriculum.exercises.map { |practice| "#{EXERCISE_PREFIX}#{practice['id']}" }
    end
  end

  def same_document?(name)
    @read.keys.any? { |read_name| exercise?(read_name) == exercise?(name) }
  end

  def exercise?(name)
    name.start_with?(EXERCISE_PREFIX)
  end
end

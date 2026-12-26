# frozen_string_literal: true

# コースの内容を、保存と比較と書類の作成に使うハッシュにする。
class CurriculumSnapshot
  def initialize(course)
    @course = course
  end

  def content
    categories = filing_categories.map { |category| category_content(category) }
    { 'categories' => categories, 'pages' => linked_pages(categories) }
  end

  private

  def filing_categories
    @course.filing_categories.includes(practices: [:submission_answer, { practices_books: :book }])
  end

  def category_content(category)
    category.slice('id', 'name', 'description').merge(
      'learning_hours' => category.learning_hours&.to_f,
      'practices' => category.practices.map { |practice| practice_content(practice) }
    )
  end

  def practice_content(practice)
    practice.slice('id', 'title', 'description', 'goal', 'submission').merge(
      'answer' => (practice.submission_answer&.description if practice.submission),
      'books' => practice.practices_books.sort_by(&:book_id).map { |practices_book| book_content(practices_book) }
    )
  end

  # プラクティスから直接リンクしているDocs。Docsからさらにリンクしているものは含めない。
  def linked_pages(categories)
    texts = categories.flat_map { |category| category['practices'] }.flat_map { |practice| practice.values_at('description', 'goal') }
    keys = texts.flat_map { |text| CurriculumLinks.scan(text) }.filter_map(&:page_key).uniq
    slugs, ids = keys.partition { |key| key.match?(/\A[a-z]/) }
    ids = ids.grep(/\A\d+\z/)
    Page.where(slug: slugs).or(Page.where(id: ids)).order(:id).map { |page| page.slice('id', 'title', 'body') }
  end

  def book_content(practices_book)
    practices_book.book.slice('id', 'title', 'price', 'author', 'publisher', 'page_url').merge('must_read' => practices_book.must_read)
  end
end

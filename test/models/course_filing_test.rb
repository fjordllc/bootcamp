# frozen_string_literal: true

require 'test_helper'

class CourseFilingTest < ActiveSupport::TestCase
  setup do
    @category = categories(:category24)
    @practice = practices(:practice64)
    PracticesBook.create!(practice: @practice, book: books(:book1), must_read: true)
    @submitted = create_filing('前回', '2026-04-01', submitted_at: Time.current)
  end

  test 'saves categories, practices and books in order' do
    books(:book1).update!(author: '著者', publisher: '出版社')
    category = create_filing('今回', '2026-10-01').reload.content['categories'].first

    assert_equal @category.name, category['name']
    assert_equal @category.practices.map(&:id), category['practices'].pluck('id')
    practice = category['practices'].find { |item| item['id'] == @practice.id }
    assert_equal @practice.description, practice['description']
    assert_equal ['著者', '出版社', 2592, true], practice['books'].first.values_at('author', 'publisher', 'price', 'must_read')
  end

  test 'saved content does not change when originals change or disappear' do
    saved = @submitted.reload.content
    @practice.update!(description: '新しい本文')
    practices(:practice66).destroy!
    books(:book1).update!(price: 3000)

    assert_equal saved, @submitted.reload.content
    assert_not_empty create_filing('今回', '2026-10-01').diff
  end

  test 'excludes categories left out of the application documents' do
    @category.update!(name: '就職活動（Reスキル）')

    assert_empty current_content['categories']
  end

  test 'compares with the last submitted filing before it' do
    create_filing('下書き', '2026-05-01')
    later = create_filing('今回', '2026-10-01', submitted_at: Time.current)

    assert_equal @submitted, later.previous
    assert_nil @submitted.previous
    assert_nil @submitted.diff
    assert_equal %w[materials exercises curriculum books links], @submitted.documents.map(&:id)
    assert_equal %w[application notice supplement materials exercises curriculum books links], later.documents.map(&:id)
  end

  test 'submitted filing keeps its content but accepts pages' do
    assert_not @submitted.update(content: { 'categories' => [] })
    assert @submitted.reload.update(pages: { @practice.id.to_s => 3 })
    assert_not @submitted.destroy
    assert @submitted.update(submitted_at: nil)
    assert @submitted.destroy
  end

  test 'filing older than a submitted one cannot be submitted later' do
    draft = create_filing('下書き', '2026-07-01')
    last = create_filing('今回', '2026-10-01', submitted_at: Time.current)

    assert_not draft.update(submitted_at: Time.current)
    assert_equal @submitted, CourseFiling.find(last.id).previous

    same_day = create_filing('同じ日', '2026-10-01')
    assert same_day.update(submitted_at: Time.current)
  end

  test 'submit is stopped when the compared filing changed' do
    filing = create_filing('今回', '2026-10-01')
    compared_version = filing.previous.version
    assert @submitted.withdraw

    filing = CourseFiling.find(filing.id)
    assert_raises(ActiveRecord::StaleObjectError) { filing.submit(compared_version) }
    assert_not filing.reload.submitted?
    assert CourseFiling.find(filing.id).submit(nil)
  end

  test 'only the last submitted filing can be withdrawn' do
    last = create_filing('今回', '2026-10-01', submitted_at: Time.current)

    assert_not @submitted.withdraw
    assert last.withdraw
    assert @submitted.withdraw
  end

  test 'saves Docs referred to by wiki links only' do
    page = pages(:page1).dup.tap { |copy| copy.update!(slug: 'wiki-only') }
    @practice.update!(description: '[[wiki-only]]を読む')

    assert_equal [page.id], current_content['pages'].pluck('id')
  end

  test 'filing loaded before submission cannot overwrite or delete the submitted one' do
    filing = create_filing('今回', '2026-10-01')
    old, other = Array.new(2) { CourseFiling.find(filing.id) }
    filing.update!(submitted_at: Time.current)

    assert_raises(ActiveRecord::StaleObjectError) { old.update!(content: { 'categories' => [] }) }
    assert_raises(ActiveRecord::StaleObjectError) { other.destroy }
    assert_equal filing.content, filing.reload.content
  end

  test 'page before the change takes over the page entered by hand last time' do
    id = @practice.id.to_s
    @submitted.update_columns(pages: { id => 42 }, details: { id => { 'page_after' => '43' } }) # rubocop:disable Rails/SkipsModelValidations
    @practice.update!(goal: '新しい終了条件')
    filing = create_filing('今回', '2026-10-01', pages: { id => 50 })
    assert_equal '43', @submitted.practice_page(id)
    assert_equal(['43', 50], filing.supplement.rows.first.then { |row| [row.page_before, row.page_after] })

    filing.update!(details: { id => { 'page_before' => '44' } })
    assert_equal '44', filing.supplement.rows.first.page_before
  end

  test 'suggests changed items and checks items with a reason' do
    @practice.update!(goal: '新しい終了条件')
    filing = create_filing('今回', '2026-10-01')
    assert_equal ['6'], filing.suggested_items
    assert_equal ['6'], filing.missing_reasons

    @practice.practices_books.first.update!(must_read: false)
    filing = create_filing('今回2', '2026-10-01', reasons: { '6' => 'カリキュラム改善のため。', '7' => '' })
    assert_equal %w[6 7 11], filing.suggested_items
    assert_equal %w[7 11], filing.missing_reasons
    assert_equal ['6'], filing.checked_items
  end

  test 'supplement has pages of both filings and values entered by hand' do
    id = @practice.id.to_s
    @submitted.update!(pages: { id => 53 })
    @practice.update!(goal: '新しい終了条件')
    filing = create_filing('今回', '2026-10-01')
    assert_predicate filing.supplement, :missing_pages?

    filing.update!(pages: { id => 42 })
    row = filing.supplement.rows.first
    assert_not filing.supplement.missing_pages?
    assert_equal [1, 53, 42, '変更', '終了条件'], [row.number, row.page_before, row.page_after, row.kind, row.label]

    filing.update!(details: { id => { 'kind' => '修正', 'page_before' => '54', 'page_after' => '' } })
    row = filing.supplement.rows.first
    assert_equal ['54', 42, '修正'], [row.page_before, row.page_after, row.kind]
  end

  test 'saves linked Docs and answers, and finds their changes' do
    page = pages(:page1).dup.tap { |copy| copy.update!(id: 1_060_556_640, slug: nil) }
    @practice.update!(description: "[資料](/pages/#{page.id})を読む", submission: true)
    SubmissionAnswer.create!(practice: @practice, description: '古い解答例')
    before = create_filing('前々回', '2026-05-01', submitted_at: Time.current)
    assert_equal [page.body], before.content['pages'].pluck('body')
    assert_empty before.missing_answers

    page.update!(body: '新しい資料')
    @practice.submission_answer.update!(description: '新しい解答例')
    before.update!(pages: { "page-#{page.id}" => 80, "exercise-#{@practice.id}" => 5 })
    filing = create_filing('今回', '2026-10-01')
    rows = filing.supplement.rows

    assert_equal %w[解答例 本文], rows.map(&:label)
    assert_equal [5, 80], [rows.first.exercise_before, rows.last.page_before]
    assert_includes filing.suggested_items, '7'
    assert_predicate filing.supplement, :missing_exercise_pages?
  end

  private

  def create_filing(title, filed_on, **attributes)
    CourseFiling.create!(title:, filed_on:, content: current_content, **attributes)
  end

  def current_content
    CurriculumSnapshot.new(Course.find(courses(:course5).id)).content
  end
end

# frozen_string_literal: true

require 'test_helper'
require 'supports/material_pdf_helper'

class Admin::CourseFilingsTest < ActionDispatch::IntegrationTest
  include MaterialPdfHelper

  test 'only admins can use course filings' do
    filing = create_filing('届出', '2026-04-01')
    login('mentormentaro')
    [admin_course_filings_path, new_admin_course_filing_path, admin_course_links_path, admin_course_filing_path(filing),
     paper_course_filing_document_path(filing, 'materials')].each do |path|
      get path
      assert_redirected_to root_path
    end
    assert_no_difference 'CourseFiling.count' do
      post admin_course_filings_path, params: { course_filing: { title: '別の届出', filed_on: '2026-10-01' } }
      delete admin_course_filing_path(filing)
    end
    post admin_course_filing_submission_path(filing)
    assert_not filing.reload.submitted?
  end

  test 'makes all documents from the first filing to the next one' do
    login('komagata')
    get admin_course_filings_path
    assert_includes response.body, '変更届はまだありません'

    post admin_course_filings_path, params: { course_filing: { title: '前回', filed_on: '2026-04-01' } }
    first = CourseFiling.last
    post admin_course_filing_submission_path(first)
    follow_redirect!
    assert_includes response.body, '提出済み'

    practices(:practice64).update!(description: '<b>新しい本文</b>')
    post admin_course_filings_path, params: { course_filing: { title: '今回', filed_on: '2026-10-01', representative: '代表取締役 見本' } }
    filing = CourseFiling.last
    follow_redirect!
    assert_includes response.body, '変更は1件です'
    assert_includes response.body, '変更の理由：（6）カリキュラム'

    get edit_admin_course_filing_path(filing)
    assert_response :success
    id = practices(:practice64).id
    patch admin_course_filing_path(filing), params: { course_filing: {
      reasons: { '6' => 'カリキュラム改善のため。' }, details: { id => { kind: '修正', page_before: '53', page_after: '42' } }
    } }
    follow_redirect!
    assert_select 'li', text: 'ありません'

    filing.reload.documents.each do |document|
      get paper_course_filing_document_path(filing, document.id)
      assert_response :success, document.id
    end

    get paper_course_filing_document_path(filing, 'notice')
    assert_select 'td', text: '■', count: 1
    assert_select 'td', text: 'カリキュラム改善のため。'

    get paper_course_filing_document_path(filing, 'supplement')
    assert_select 'td', text: 'P.53'
    assert_select 'td', text: 'P.42'
    assert_select 'td', text: '修正'
    assert_select '.is-changed', text: '<b>新しい本文</b>'
  end

  test 'the tab of course filings is active on the page of external links' do
    login('komagata')
    get admin_course_links_path
    assert_select '.page-tabs__item-link.is-active', text: '変更届', count: 1
  end

  test 'only long rows of the supplement can be split between pages' do
    create_filing('前回', '2026-04-01', submitted_at: Time.current)
    practices(:practice64).update!(goal: '短い終了条件', description: Array.new(20) { |i| "- #{i}行目" }.join("\n"))
    filing = create_filing('今回', '2026-10-01')
    login('komagata')

    get paper_course_filing_document_path(filing, 'supplement')
    assert_select '.filing-document__supplement tbody', count: 2
    assert_select '.filing-document__supplement tbody.is-long', text: /19行目/, count: 1
  end

  test 'materials show the saved content, not the current one' do
    filing = create_filing('届出', '2026-04-01')
    old = practices(:practice64).description
    practices(:practice64).update!(description: '後から直した本文')
    login('komagata')

    get paper_course_filing_document_path(filing, 'materials')
    assert_includes response.body, old
    assert_not_includes response.body, '後から直した本文'
  end

  test 'change documents are not found without a previous filing' do
    filing = create_filing('届出', '2026-04-01')
    login('komagata')
    %w[supplement unknown].each do |id|
      get paper_course_filing_document_path(filing, id)
      assert_response :not_found
    end
  end

  test 'reads page numbers of the saved practices from an uploaded PDF' do
    filing = create_filing('届出', '2026-04-01')
    id = practices(:practice64).id.to_s
    login('komagata')

    post admin_course_filing_material_pages_path(filing), params: { file: upload(material_pdf(pages: 2, destinations: { id => 2, '1' => 1 }).string) }
    assert_equal({ id => 2 }, filing.reload.pages)

    post admin_course_filing_material_pages_path(filing), params: { file: upload('PDFではない') }
    follow_redirect!
    assert_includes response.body, 'ページ番号を読み取れませんでした'
    assert_equal({ id => 2 }, filing.reload.pages)

    practices(:practice64).update!(description: '新しい本文')
    put admin_course_filing_snapshot_path(filing)
    assert_empty filing.reload.pages
    assert_includes filing.content.to_s, '新しい本文'
  end

  test 'tells how many items could not be read from the PDF' do
    practices(:practice64).update!(description: "[資料](/pages/#{pages(:page1).id})")
    filing = create_filing('届出', '2026-04-01')
    login('komagata')

    post admin_course_filing_material_pages_path(filing),
         params: { file: upload(material_pdf(pages: 1, destinations: { practices(:practice64).id => 1 }).string) }
    follow_redirect!
    assert_includes response.body, "この資料のうち#{filing.curriculum.practices.size}件は読み取れず"
  end

  test 'exercise document and appendix have answers and linked Docs' do
    page = pages(:page1)
    practice = practices(:practice64)
    practice.update!(description: "[資料](/pages/#{page.id}) [外部](https://a.test/x)", submission: true)
    filing = create_filing('届出', '2026-04-01')
    login('komagata')

    get paper_course_filing_document_path(filing, 'exercises')
    assert_select "#exercise-#{practice.id}"
    assert_includes response.body, '未登録'
    get paper_course_filing_document_path(filing, 'materials')
    assert_select "#page-#{page.id}", text: "付録 #{page.title}"
    get paper_course_filing_document_path(filing, 'links')
    assert_select 'td', text: 'https://a.test/x', count: 1
    get admin_course_links_path
    assert_includes response.body, 'a.test（1件）'

    { "exercise-#{practice.id}" => 2, practice.id.to_s => 1 }.each do |name, number|
      post admin_course_filing_material_pages_path(filing), params: { file: upload(material_pdf(pages: 2, destinations: { name => number }).string) }
    end
    assert_equal({ "exercise-#{practice.id}" => 2, practice.id.to_s => 1 }, filing.reload.pages)
  end

  test 'only the last submitted filing can be withdrawn' do
    first = create_filing('前回', '2026-04-01', submitted_at: Time.current)
    last = create_filing('今回', '2026-10-01', submitted_at: Time.current)
    login('komagata')

    delete admin_course_filing_submission_path(first)
    assert_predicate first.reload, :submitted?
    delete admin_course_filing_submission_path(last)
    assert_not last.reload.submitted?

    put admin_course_filing_snapshot_path(first)
    follow_redirect!
    assert_includes response.body, '提出済みの届出には取り込めません'
    delete admin_course_filing_path(first)
    assert CourseFiling.exists?(first.id)
    delete admin_course_filing_path(last)
    assert_not CourseFiling.exists?(last.id)
  end

  test 'operations from an outdated screen are stopped' do
    filing = create_filing('届出', '2026-04-01')
    version = filing.lock_version
    login('komagata')
    get edit_admin_course_filing_path(filing)
    assert_select "input[name='course_filing[lock_version]'][value='#{version}']"
    filing.update!(representative: '別の人が変更')

    post admin_course_filing_submission_path(filing), params: { lock_version: version }
    assert_redirected_to admin_course_filing_path(filing)
    follow_redirect!
    assert_includes response.body, 'ほかの操作で変更届が変わっていたため'
    patch admin_course_filing_path(filing), params: { course_filing: { title: '新しい名前', lock_version: version } }
    delete admin_course_filing_path(filing, lock_version: version)
    put admin_course_filing_snapshot_path(filing), params: { lock_version: version }
    assert_equal ['届出', false], [filing.reload.title, filing.submitted?]

    post admin_course_filing_submission_path(filing), params: { lock_version: filing.lock_version, compared_version: '0-0' }
    assert_not filing.reload.submitted?
    post admin_course_filing_submission_path(filing), params: { lock_version: filing.lock_version }
    assert_predicate filing.reload, :submitted?
  end

  test 'submitting a submitted filing again does not look like a success' do
    filing = create_filing('届出', '2026-04-01', submitted_at: Time.current)
    login('komagata')

    post admin_course_filing_submission_path(filing)
    follow_redirect!
    assert_includes response.body, 'すでに提出済みです'
    assert_not_includes response.body, '提出済みにしました'
  end

  test 'older draft cannot be submitted after a newer filing' do
    draft = create_filing('下書き', '2026-04-01')
    create_filing('今回', '2026-10-01', submitted_at: Time.current)
    login('komagata')

    post admin_course_filing_submission_path(draft)
    follow_redirect!
    assert_includes response.body, 'この届出より後の届出が提出済みです'
    assert_not draft.reload.submitted?
    assert_select "a[href='#{edit_admin_course_filing_path(draft)}']"
  end

  test 'taking in the current content again clears pages after the change only' do
    filing = create_filing('届出', '2026-04-01', details: { '1' => { 'kind' => '修正', 'page_before' => '3', 'page_after' => '4' } })
    login('komagata')

    put admin_course_filing_snapshot_path(filing)
    assert_equal({ '1' => { 'kind' => '修正', 'page_before' => '3' } }, filing.reload.details)
  end

  test 'documents run only the scripts of this site' do
    filing = create_filing('届出', '2026-04-01')
    login('komagata')

    get paper_course_filing_document_path(filing, 'materials')
    nonce = response.headers['Content-Security-Policy'][/script-src 'report-sample' 'nonce-([^']+)'/, 1]
    assert_predicate nonce, :present?
    assert_select 'script' do |scripts|
      assert(scripts.all? { |script| script['nonce'] == nonce })
    end
    assert_includes response.headers['Content-Security-Policy'], 'frame-src https://www.youtube.com https://youtube.com '
    assert_match(%r{frame-src[^;]* https://speakerdeck\.com/player/ https://docs\.google\.com/forms/d/e/ https://codepen\.io[ ;]},
                 response.headers['Content-Security-Policy'])
    assert_no_match(/frame-src[^;]*('self'|https:[ ;])/, response.headers['Content-Security-Policy'])
    get paper_course_document_path
    assert_nil response.headers['Content-Security-Policy']
  end

  test 'headings of a practice in two categories have different ids' do
    practice = practices(:practice64)
    other = Category.create!(name: '2つ目の章', slug: 'second-category', practices: [practice])
    CoursesCategory.create!(course: Course.grant_course, category: other)
    filing = create_filing('届出', '2026-04-01')
    login('komagata')

    get paper_course_filing_document_path(filing, 'materials')
    ids = css_select('h3.practice_title').pluck('id')
    assert_equal ids.uniq, ids
    assert_includes ids, practice.id.to_s
    assert_equal(ids, css_select('a').pluck('href').grep(/\A#\d/).map { |href| href.delete_prefix('#') })
  end

  test 'shows errors in Japanese when the title is blank' do
    login('komagata')
    assert_no_difference 'CourseFiling.count' do
      post admin_course_filings_path, params: { course_filing: { title: '', filed_on: '2026-10-01' } }
    end
    assert_response :unprocessable_entity
    assert_includes response.body, '名前を入力してください'
  end

  test 'author, publisher and learning hours can be saved' do
    login('komagata')
    patch book_path(books(:book1)), params: { book: { author: '著者', publisher: '出版社' } }
    assert_equal %w[著者 出版社], books(:book1).reload.values_at(:author, :publisher)

    category = categories(:category24)
    patch mentor_category_path(category), params: { category: { learning_hours: '52.5' } }
    assert_equal 52.5, category.reload.learning_hours
  end

  test 'application documents still show the grant course' do
    login('komagata')
    get paper_course_document_path
    assert_includes response.body, practices(:practice64).description
    get paper_exercise_procedure_document_path
    assert_response :success
  end

  private

  def login(login_name)
    post user_sessions_path, params: { user: { login: login_name, password: 'testtest' } }
  end

  def create_filing(title, filed_on, **attributes)
    CourseFiling.create!(title:, filed_on:, content: CurriculumSnapshot.new(Course.grant_course).content, **attributes)
  end

  def upload(content)
    Rack::Test::UploadedFile.new(StringIO.new(content), 'application/pdf', original_filename: 'materials.pdf')
  end
end

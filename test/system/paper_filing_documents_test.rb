# frozen_string_literal: true

require 'application_system_test_case'

class PaperFilingDocumentsTest < ApplicationSystemTestCase
  test 'renders Markdown while the browser refuses scripts written in the content' do
    practices(:practice64).update!(goal: '**CSP確認** <span class="csp-style" style="color: rgb(255, 0, 0);">赤い文字</span>')
    filing = CourseFiling.create!(title: '届出', filed_on: '2026-04-01', content: CurriculumSnapshot.new(Course.grant_course).content)
    visit_with_auth paper_course_filing_document_path(filing, 'materials'), 'komagata'

    assert_selector '.js-markdown-view strong', text: 'CSP確認'
    assert_equal 'rgb(255, 0, 0)', evaluate_script("getComputedStyle(document.querySelector('.csp-style')).color")

    # サニタイズに漏れがあった場合を再現するため、表示し終わった本文へ直接書き込む。
    execute_script(<<~JS)
      document.addEventListener('securitypolicyviolation', (event) => {
        document.body.dataset.cspViolation = `${event.disposition} ${event.effectiveDirective}`
      })
      document.querySelector('.js-markdown-view').insertAdjacentHTML(
        'beforeend', '<img src="data:," onerror="window.contentScriptRan = true">'
      )
    JS
    assert_selector 'body[data-csp-violation="enforce script-src-attr"]'
    assert_nil evaluate_script('window.contentScriptRan')
  end
end

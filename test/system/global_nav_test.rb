# frozen_string_literal: true

require 'application_system_test_case'

class GlobalNavTest < ApplicationSystemTestCase
  test 'collapse navigation, follow a link, and expand it again' do
    page.current_window.resize_to(1440, 1000)
    visit_with_auth '/questions', 'komagata'
    click_button '左ナビを閉じる'
    assert_selector 'body.is-global-nav-collapsed'
    assert_selector '.global-nav__toggle[aria-expanded="false"]', visible: true
    assert_equal 56, page.evaluate_script("document.querySelector('.global-nav__inner').getBoundingClientRect().width").to_i
    assert_selector '.global-nav-links__link.is-active'

    within('.is-hidden-sm-down > .global-nav') { click_link 'イベント' }
    assert_selector 'body.is-global-nav-collapsed'
    click_button '左ナビを開く'
    assert_no_selector 'body.is-global-nav-collapsed'
    assert_equal 216, page.evaluate_script("document.querySelector('.global-nav__inner').getBoundingClientRect().width").to_i
    click_button '左ナビを閉じる'
    page.current_window.resize_to(390, 844)
    assert_no_button '左ナビを開く'
    click_button 'Menu'
    assert_selector '.header-dropdown .global-nav-links__link-label', text: 'イベント'
  end
end

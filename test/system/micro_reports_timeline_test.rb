# frozen_string_literal: true

require 'application_system_test_case'

class MicroReportsTimelineSystemTest < ApplicationSystemTestCase
  test 'member posts edits and deletes a micro report from the timeline' do
    visit_with_auth micro_reports_path, 'hatsuno'
    page.driver.resize_window_to(page.driver.current_window_handle, 1440, 1000)
    assert_text 'みんなの分報'
    fill_in '今やっていること', with: '今日はRailsの学習を進めています。小さく動かして、分かったことを共有します。'
    click_button '投稿'
    assert_selector '.micro-report__body', text: '今日はRailsの学習を進めています。'
    within first('.micro-report') do
      add_reaction('thumbsup')
      assert_selector '.is-reacted .js-reaction-count', text: '1'
      click_button '内容修正'
      find('textarea').set('')
      click_button '保存する'
      assert_text '分報の内容を入力してください。'
      find('textarea').set('Railsの学習が一区切りつきました。次はテストに取り組みます。')
      page.driver.with_playwright_page do |browser_page|
        api_url = '**/api/micro_reports/*'
        reject_save = ->(route, _request) { route.fulfill(status: 500, body: '') }
        browser_page.route(api_url, reject_save)
        click_button '保存する'
        assert_text '保存できませんでした。'
        assert_field 'micro_report[content]', with: 'Railsの学習が一区切りつきました。次はテストに取り組みます。'
      ensure
        browser_page.unroute(api_url, handler: reject_save)
      end
      click_button '保存する'
      assert_selector '.micro-report-display', text: 'Railsの学習が一区切りつきました。'
    end
    page.driver.resize_window_to(page.driver.current_window_handle, 390, 844)
    assert_link 'みんなの分報'
    within first('.micro-report') do
      accept_confirm { click_link '削除する' }
    end
    assert_no_selector '.micro-report', text: 'Railsの学習が一区切りつきました。'
    assert_no_text 'Railsの学習が一区切りつきました。'
  end
end

# frozen_string_literal: true

require 'test_helper'

class OmarchyCourseTest < ActionDispatch::IntegrationTest
  test 'omarchy course landing page is visible without login' do
    get omarchy_course_path

    assert_response :success
    assert_select 'h1', 'Webエンジニアコース（Omarchy）'
    assert_select 'h3', /先着10名に/
    assert_select 'h3', /貸出PCをそのままプレゼント/
    assert_select "a[href='#{new_user_path(course_id: courses(:course6).id)}']", text: '参加登録', count: 2
  end
end

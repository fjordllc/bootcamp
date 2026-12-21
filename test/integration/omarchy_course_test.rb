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
    assert_select '#entry a[href="#pc-loan"]'
  end

  test 'entry shows the trial period available at registration' do
    campaign = campaigns(:campaign1)
    travel_to campaign.start_at - 1.day do
      get omarchy_course_path
      assert_select '#entry p', /参加登録から3日間/
    end

    travel_to campaign.start_at do
      get omarchy_course_path
      assert_select '#entry p', /参加登録から#{campaign.trial_period}日間/
    end
  end
end

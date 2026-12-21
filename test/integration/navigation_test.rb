# frozen_string_literal: true

require 'test_helper'

class NavigationTest < ActionDispatch::IntegrationTest
  test 'operation entries follow roles and stay outside the personal menu' do
    { 'komagata' => [true, true], 'mentormentaro' => [true, false],
      'advijirou' => [false, false], 'kimura' => [false, false] }.each do |name, (mentor, admin)|
      post user_sessions_path, params: { user: { login: name, password: 'testtest' } }
      get root_path
      assert_response :success
      assert_select '.global-nav', count: 2 do
        assert_select "a[href='#{micro_reports_path}']", text: '分報', count: 2
        assert_select "a[href='#{mentor_root_path}']", count: mentor ? 2 : 0
        assert_select "a[href='#{admin_root_path}']", count: admin ? 2 : 0
        assert_select "a[href='#{page_path('help')}']", count: 2
        assert_select "a[href='#{page_path('help-adviser')}']", count: %w[komagata advijirou].include?(name) ? 2 : 0
      end
      assert_select '.is-account > .header-links__link-label', text: name
      assert_select '.header-current-user + .header-links__link-label + .header-dropdown' do
        assert_select "a[href='#{edit_current_user_path}']"
        assert_select "a[href='#{mentor_root_path}']", false
        assert_select "a[href='#{admin_root_path}']", false
      end
    end
  end
end

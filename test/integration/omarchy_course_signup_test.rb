# frozen_string_literal: true

require 'test_helper'

class OmarchyCourseSignupTest < ActionDispatch::IntegrationTest
  test 'omarchy course can be chosen on choose courses page' do
    get choose_courses_path

    assert_response :success
    assert_select "a[href='#{new_user_path(course_id: courses(:course6).id)}']", text: 'このコースを選択'
  end

  test 'pc loan check box is shown only for omarchy course' do
    get new_user_path(course_id: courses(:course6).id)
    assert_response :success
    assert_select "input[type=checkbox][name='user[pc_loan_requested]']"

    get new_user_path(course_id: courses(:course1).id)
    assert_response :success
    assert_select "input[name='user[pc_loan_requested]']", false
  end

  test 'mentor sees pc loan request on profile of omarchy course user' do
    user = users(:hatsuno)
    user.update!(course: courses(:course6), pc_loan_requested: true)

    post user_sessions_path, params: { user: { login: 'mentormentaro', password: 'testtest' } }
    get user_path(user)

    assert_response :success
    assert_select '.user-metas__item', text: /学習用PC貸し出し\s*希望する/
  end

  test 'pc loan request is not shown for other course users' do
    user = users(:hatsuno)

    post user_sessions_path, params: { user: { login: 'mentormentaro', password: 'testtest' } }
    get user_path(user)

    assert_response :success
    assert_select '.user-metas__item', text: /学習用PC貸し出し/, count: 0
  end

  test 'user can update pc loan request' do
    user = users(:hatsuno)
    user.update!(course: courses(:course6))

    post user_sessions_path, params: { user: { login: 'hatsuno', password: 'testtest' } }
    patch current_user_path, params: { user: { pc_loan_requested: '1' } }

    assert user.reload.pc_loan_requested?
  end

  test 'omarchy course user gets linux omarchy as default os' do
    user = User.new(course: courses(:course6))
    user.apply_course_default_os
    assert user.os_linux_omarchy?

    rails_user = User.new(course: courses(:course1))
    rails_user.apply_course_default_os
    assert_nil rails_user.os

    chosen = User.new(course: courses(:course6), os: :mac_apple)
    chosen.apply_course_default_os
    assert chosen.os_mac_apple?
  end

  test 'profile shows linux omarchy os' do
    user = users(:hatsuno)
    user.update!(os: :linux_omarchy)

    post user_sessions_path, params: { user: { login: 'kimura', password: 'testtest' } }
    get user_path(user)

    assert_response :success
    assert_select '.user-metas__item-value', text: /OS:\s*Linux\(Omarchy\)/
  end

  test 'linux omarchy can be chosen on profile edit form' do
    post user_sessions_path, params: { user: { login: 'hatsuno', password: 'testtest' } }
    get edit_current_user_path

    assert_response :success
    assert_select "input[type=radio][name='user[os]'][value='linux_omarchy']"
  end
end

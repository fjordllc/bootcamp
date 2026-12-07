# frozen_string_literal: true

require 'test_helper'

class Mentor::SubmissionAnswersTest < ActionDispatch::IntegrationTest
  test 'edit page has delete link but new page does not' do
    login(users(:mentormentaro))

    get edit_mentor_practice_submission_answer_path(practices(:practice1))
    assert_response :success
    assert_select 'a[data-method=delete][href=?]', mentor_practice_submission_answer_path(practices(:practice1)), text: '削除'

    get new_mentor_practice_submission_answer_path(practices(:practice2))
    assert_response :success
    assert_select 'a[data-method=delete]', count: 0
  end

  test 'mentor deletes submission answer and practice returns to the state without it' do
    practice = practices(:practice1)
    login(users(:mentormentaro))

    get practice_path(practice)
    assert_select 'a[href=?]', practice_submission_answer_path(practice), text: '模範解答'

    assert_difference -> { SubmissionAnswer.count }, -1 do
      delete mentor_practice_submission_answer_path(practice)
    end

    assert_redirected_to practice_path(practice)
    assert_equal '模範解答を削除しました。', flash[:notice]
    assert_nil practice.reload.submission_answer
    follow_redirect!
    assert_response :success
    assert_select 'a[href=?]', practice_submission_answer_path(practice), count: 0
    assert_select 'a[href=?]', new_mentor_practice_submission_answer_path(practice)

    get practice_submission_answer_path(practice)
    assert_response :not_found
  end

  test 'admin can delete submission answer' do
    practice = practices(:practice1)
    login(users(:komagata))

    assert_difference -> { SubmissionAnswer.count }, -1 do
      delete mentor_practice_submission_answer_path(practice)
    end

    assert_redirected_to practice_path(practice)
  end

  test 'student cannot delete submission answer' do
    practice = practices(:practice1)
    login(users(:kimura))

    assert_no_difference -> { SubmissionAnswer.count } do
      delete mentor_practice_submission_answer_path(practice)
    end

    assert_redirected_to root_path
    assert_equal '管理者・メンターとしてログインしてください', flash[:alert]
  end

  test 'deleting submission answer that does not exist returns not found' do
    login(users(:mentormentaro))

    delete mentor_practice_submission_answer_path(practices(:practice2))

    assert_response :not_found
  end

  private

  def login(user)
    post user_sessions_path, params: {
      user: {
        login: user.login_name,
        password: 'testtest'
      }
    }
  end
end

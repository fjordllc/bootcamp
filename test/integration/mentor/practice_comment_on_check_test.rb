# frozen_string_literal: true

require 'test_helper'

class Mentor::PracticeCommentOnCheckTest < ActionDispatch::IntegrationTest
  test 'mentor saves comment on check for practice' do
    practice = practices(:practice1)
    comment_on_check = 'このコメントを確認してから次のプラクティスに進んでください。'
    sign_in(:mentormentaro)

    patch mentor_practice_path(practice), params: { practice: { comment_on_check: } }

    assert_redirected_to practice_path(practice)
    assert_equal comment_on_check, practice.reload.comment_on_check
  end
end

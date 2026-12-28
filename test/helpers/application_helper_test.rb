# frozen_string_literal: true

require 'test_helper'

class ApplicationHelperTest < ActionView::TestCase
  test 'pjord_ai_badge returns AI badge for Pjord' do
    badge = pjord_ai_badge(users(:pjord))

    assert_includes badge, 'AI'
    assert_includes badge, 'AIアシスタント'
    assert_includes badge, 'a-badge'
  end

  test 'pjord_ai_badge returns nil for other users' do
    assert_nil pjord_ai_badge(users(:komagata))
  end

  test 'pjord_comment_opt_out_notice? is true for the report owner on a Pjord comment' do
    comment = Comment.new(user: users(:pjord), commentable: reports(:report1))

    assert pjord_comment_opt_out_notice?(comment, users(:komagata))
  end

  test 'pjord_comment_opt_out_notice? is false for other viewers' do
    comment = Comment.new(user: users(:pjord), commentable: reports(:report1))

    assert_not pjord_comment_opt_out_notice?(comment, users(:machida))
    assert_not pjord_comment_opt_out_notice?(comment, nil)
  end

  test 'pjord_comment_opt_out_notice? is false when the owner already turned it off' do
    owner = users(:komagata)
    owner.pjord_comment = false
    comment = Comment.new(user: users(:pjord), commentable: reports(:report1))

    assert_not pjord_comment_opt_out_notice?(comment, owner)
  end

  test 'pjord_comment_opt_out_notice? is false for comments by others or on non-reports' do
    assert_not pjord_comment_opt_out_notice?(Comment.new(user: users(:machida), commentable: reports(:report1)), users(:komagata))
    assert_not pjord_comment_opt_out_notice?(Comment.new(user: users(:pjord), commentable: products(:product1)), users(:komagata))
  end
end

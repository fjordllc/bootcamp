# frozen_string_literal: true

require 'test_helper'

class ProductCommentOnCheckJobTest < ActiveJob::TestCase
  setup do
    @product = products(:product11)
    @body = 'このコメントを確認してから次のプラクティスに進んでください。'
    @product.practice.update!(comment_on_check: @body)
    @check = Check.create!(user: users(:komagata), checkable: @product)
  end

  test 'creates a comment by pjord only once even when performed twice' do
    2.times { ProductCommentOnCheckJob.perform_now(@check.id) }

    comment = @product.comments.where(user: users(:pjord)).sole
    assert_equal "@hatsuno\n\n#{@body}", comment.description
    assert_predicate @product.reload, :comment_on_check_posted_at?
  end

  test 'does nothing when comment on check is blank' do
    @product.practice.update!(comment_on_check: '')

    assert_no_difference -> { @product.comments.count } do
      ProductCommentOnCheckJob.perform_now(@check.id)
    end
  end

  test 'raises without marking as posted when pjord user is not found' do
    Pjord.stub(:user, nil) do
      assert_raises(RuntimeError) { ProductCommentOnCheckJob.perform_now(@check.id) }
    end

    assert_nil @product.reload.comment_on_check_posted_at
    assert_difference -> { @product.comments.count }, 1 do
      ProductCommentOnCheckJob.perform_now(@check.id)
    end
  end
end

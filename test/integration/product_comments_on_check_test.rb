# frozen_string_literal: true

require 'test_helper'

class ProductCommentsOnCheckTest < ActionDispatch::IntegrationTest
  setup do
    sign_in(:komagata)
    @product = products(:product11)
    @practice = @product.practice
    @body = 'このコメントを確認してから次のプラクティスに進んでください。'
    @practice.update!(comment_on_check: @body)
  end

  test 'checked product gets comment on check only once even when checked again' do
    assert_enqueued_jobs 1, only: ProductCommentOnCheckJob do
      check_product
    end
    perform_enqueued_jobs(only: ProductCommentOnCheckJob)
    assert_equal "@hatsuno\n\n#{@body}", pjord_comment.description

    cancel_check
    assert_no_enqueued_jobs(only: ProductCommentOnCheckJob) { check_product }
  end

  test 'check canceled before posting is not commented but the next check is' do
    check_product
    cancel_check
    perform_enqueued_jobs(only: ProductCommentOnCheckJob)
    assert_not @product.comments.exists?(user: users(:pjord))

    check_product
    perform_enqueued_jobs(only: ProductCommentOnCheckJob)
    assert_equal "@hatsuno\n\n#{@body}", pjord_comment.description
  end

  test 'blank comment on check is not posted' do
    @practice.update!(comment_on_check: '  ')
    assert_no_enqueued_jobs(only: ProductCommentOnCheckJob) { check_product }
  end

  test 'practice without submission does not post comment on check' do
    @practice.update!(submission: false)
    assert_no_enqueued_jobs(only: ProductCommentOnCheckJob) { check_product }
  end

  test 'submitter is notified of the mention and other watchers are notified of the comment' do
    previous_mode = AbstractNotifier.delivery_mode
    AbstractNotifier.delivery_mode = :normal
    submitter = @product.user
    other_watcher = users(:mentormentaro)
    [submitter, other_watcher].each { |user| Watch.find_or_create_by!(user:, watchable: @product) }

    perform_enqueued_jobs { check_product }

    comment = pjord_comment
    notices = Notification.where(sender: users(:pjord), link: [comment.path, @product.path])
    assert_equal [['mentioned', comment.path]], notices.where(user: submitter).pluck(:kind, :link)
    assert_equal [['watching', @product.path]], notices.where(user: other_watcher).pluck(:kind, :link)
  ensure
    AbstractNotifier.delivery_mode = previous_mode
  end

  test 'check still succeeds and is reported if enqueue fails' do
    rollbar_check_ids = []
    rollbar_error = ->(_error, check_id:) { rollbar_check_ids << check_id }
    failed_job = ProductCommentOnCheckJob.new
    queue_error = -> { raise SolidQueue::Job::EnqueueError, 'ジョブの登録に失敗しました' }

    Rollbar.stub(:error, rollbar_error) do
      failed_job.stub(:enqueue, queue_error) do
        ProductCommentOnCheckJob.stub(:new, failed_job) { check_product }
      end
    end

    assert_equal [@product.checks.sole.id], rollbar_check_ids
  end

  private

  def check_product
    post api_product_check_path(@product, format: :json)
    assert_response :created
  end

  def cancel_check
    delete api_product_check_path(@product, format: :json)
    assert_response :ok
  end

  def pjord_comment
    @product.comments.where(user: users(:pjord)).sole
  end
end

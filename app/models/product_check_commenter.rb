# frozen_string_literal: true

class ProductCheckCommenter
  def call(_name, _started, _finished, _unique_id, payload)
    check = payload[:check]
    return if check.checkable_type != 'Product'

    product = check.checkable
    practice = product.practice
    return if product.comment_on_check_posted_at? || !practice.submission? || practice.comment_on_check.blank?

    ActiveRecord.after_all_transactions_commit { enqueue(check.id) }
  end

  private

  def enqueue(check_id)
    job = ProductCommentOnCheckJob.new(check_id)
    job.enqueue || Rollbar.error(job.enqueue_error || 'ジョブの登録に失敗しました', check_id:)
  rescue SolidQueue::Job::EnqueueError => e
    Rollbar.error(e, check_id:)
  end
end

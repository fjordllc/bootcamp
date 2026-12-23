# frozen_string_literal: true

class ProductCommentOnCheckJob < ApplicationJob
  queue_as :default

  after_discard do |job, error|
    Rollbar.error(error, job_id: job.job_id, check_id: job.arguments.first)
  end

  def perform(check_id)
    Check.transaction do
      check = Check.lock.find_by(id: check_id, checkable_type: 'Product')
      next if !check

      product = check.checkable
      body = product.practice.comment_on_check
      next if product.comment_on_check_posted_at? || body.blank?

      post_comment(product, body)
    end
  end

  private

  def post_comment(product, body)
    pjord = Pjord.user || raise('ピヨルドが見つかりません')
    product.comments.create!(user: pjord, description: "@#{product.user.login_name}\n\n#{body}")
    product.update_column(:comment_on_check_posted_at, Time.current) # rubocop:disable Rails/SkipsModelValidations
  end
end

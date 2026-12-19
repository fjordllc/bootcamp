# frozen_string_literal: true

class Cache
  CACHE_KEYS = {
    unchecked_report_count: 'unchecked_report_count',
    unchecked_product_count: 'unchecked_product_count',
    unassigned_product_count: 'unassigned_product_count',
    not_solved_question_count: 'not_solved_question_count',
    not_solved_pair_work_count: 'not_solved_pair_work_count'
  }.freeze

  class << self
    def unchecked_report_count
      Rails.cache.fetch(build_cache_key(CACHE_KEYS[:unchecked_report_count])) do
        Report.unchecked.not_wip.count
      end
    end

    def delete_unchecked_report_count
      Rails.cache.delete(build_cache_key(CACHE_KEYS[:unchecked_report_count]))
    end

    def user_unchecked_report_count(user)
      Rails.cache.fetch(user_unchecked_report_count_key(user.id)) do
        Report.unchecked.not_wip.user(user).count
      end
    end

    def delete_user_unchecked_report_count(user_id)
      Rails.cache.delete(user_unchecked_report_count_key(user_id))
    end

    def unchecked_product_count
      Rails.cache.fetch(build_cache_key(CACHE_KEYS[:unchecked_product_count])) do
        Product.unhibernated_user_products.unchecked.not_wip.count
      end
    end

    def delete_unchecked_product_count
      Rails.cache.delete(build_cache_key(CACHE_KEYS[:unchecked_product_count]))
    end

    def unassigned_product_count
      Rails.cache.fetch(build_cache_key(CACHE_KEYS[:unassigned_product_count])) do
        Product.unassigned.unchecked.not_wip.count
      end
    end

    def delete_unassigned_product_count
      Rails.cache.delete(build_cache_key(CACHE_KEYS[:unassigned_product_count]))
    end

    def self_assigned_no_replied_product_count(user_id)
      Rails.cache.fetch(self_assigned_no_replied_product_count_key(user_id)) do
        Product.unhibernated_user_products.self_assigned_no_replied_products(user_id).unchecked.count
      end
    end

    def delete_self_assigned_no_replied_product_count(user_id)
      Rails.cache.delete(self_assigned_no_replied_product_count_key(user_id))
    end

    def not_solved_question_count
      Rails.cache.fetch(build_cache_key(CACHE_KEYS[:not_solved_question_count])) do
        Rails.logger.info '[CACHE MISS] Executing DB query for not_solved_question_count'
        Question.not_solved.not_wip.count
      end
    end

    def delete_not_solved_question_count
      Rails.cache.delete(build_cache_key(CACHE_KEYS[:not_solved_question_count]))
    end

    def not_solved_pair_work_count
      Rails.cache.fetch(build_cache_key(CACHE_KEYS[:not_solved_pair_work_count])) do
        Rails.logger.info '[CACHE MISS] Executing DB query for not_solved_pair_work_count'
        PairWork.not_solved.not_wip.count
      end
    end

    def delete_not_solved_pair_work_count
      Rails.cache.delete(build_cache_key(CACHE_KEYS[:not_solved_pair_work_count]))
    end

    def mentioned_notification_count(user)
      Rails.cache.fetch(mentioned_notification_count_key(user.id)) do
        user.notifications.by_target(:mention).latest_of_each_link.size
      end
    end

    def delete_mentioned_notification_count(user_id)
      Rails.cache.delete(mentioned_notification_count_key(user_id))
    end

    def mentioned_and_unread_notification_count(user)
      Rails.cache.fetch(mentioned_and_unread_notification_count_key(user.id)) do
        user.notifications.by_target(:mention).unreads.latest_of_each_link.size
      end
    end

    def delete_mentioned_and_unread_notification_count(user_id)
      Rails.cache.delete(mentioned_and_unread_notification_count_key(user_id))
    end

    private

    def build_cache_key(name, user_id = nil)
      return name if user_id.nil?

      "#{user_id}-#{name}"
    end

    def user_unchecked_report_count_key(user_id)
      "#{user_id}-user_unchecked_report_count"
    end

    def self_assigned_no_replied_product_count_key(user_id)
      "#{user_id}-self_assigned_no_replied_product_count"
    end

    def mentioned_notification_count_key(user_id)
      "#{user_id}-mentioned_notification_count"
    end

    def mentioned_and_unread_notification_count_key(user_id)
      "#{user_id}-mentioned_and_unread_notification_count"
    end
  end
end

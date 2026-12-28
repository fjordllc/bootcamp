# frozen_string_literal: true

class LearningTime < ApplicationRecord
  belongs_to :user
  belongs_to :report, optional: true
  before_validation :assign_user_from_report
  validates :started_at, presence: true
  validates :finished_at, presence: true
  validate :learning_times_finished_at_be_greater_than_started_at

  def diff
    finished_at - started_at
  end

  def learning_times_finished_at_be_greater_than_started_at
    return if report&.wip?
    return if started_at.blank? || finished_at.blank?
    return if diff.positive?

    errors.add(:finished_at, ': 終了時間は開始時間より後にしてください。')
  end

  private

  def assign_user_from_report
    self.user = report.user if report
  end
end

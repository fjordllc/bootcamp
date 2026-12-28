# frozen_string_literal: true

require 'test_helper'

class LearningTimeTest < ActiveSupport::TestCase
  test 'can be created without report' do
    learning_time = LearningTime.new(
      user: users(:hatsuno),
      started_at: Time.zone.local(2026, 12, 1, 10),
      finished_at: Time.zone.local(2026, 12, 1, 12)
    )

    assert learning_time.save
    assert_nil learning_time.report
  end

  test 'requires user when created without report' do
    learning_time = LearningTime.new(
      started_at: Time.zone.local(2026, 12, 1, 10),
      finished_at: Time.zone.local(2026, 12, 1, 12)
    )

    assert_not learning_time.valid?
    assert learning_time.errors.of_kind?(:user, :blank)
  end

  test 'assigns user from report' do
    report = reports(:report1)
    learning_time = report.learning_times.build(
      started_at: Time.zone.local(2026, 12, 1, 10),
      finished_at: Time.zone.local(2026, 12, 1, 12)
    )

    assert learning_time.valid?
    assert_equal report.user, learning_time.user
  end

  test 'follows report user' do
    learning_time = LearningTime.new(
      report: reports(:report1),
      user: users(:hatsuno),
      started_at: Time.zone.local(2026, 12, 1, 10),
      finished_at: Time.zone.local(2026, 12, 1, 12)
    )

    assert learning_time.valid?
    assert_equal reports(:report1).user, learning_time.user
  end

  test 'rejects finished_at before started_at without report' do
    learning_time = LearningTime.new(
      user: users(:hatsuno),
      started_at: Time.zone.local(2026, 12, 1, 12),
      finished_at: Time.zone.local(2026, 12, 1, 10)
    )

    assert_not learning_time.valid?
    assert_includes learning_time.errors, :finished_at
  end
end

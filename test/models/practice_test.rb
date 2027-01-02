# frozen_string_literal: true

require 'test_helper'

class PracticeTest < ActiveSupport::TestCase
  fixtures :learnings, :practices, :users

  test '#started_or_submitted_learnings' do
    started_or_submitted_learnings = practices(:practice3).started_or_submitted_learnings

    started_or_submitted_learnings.each do |learning|
      assert_includes %w[started submitted], learning.status
    end
  end

  test '#status(user)' do
    assert_equal \
      practices(:practice1).status(users(:komagata)),
      'started'

    assert_equal \
      practices(:practice1).status(users(:machida)),
      'unstarted'
  end

  test '#status_by_learnings(learnings)' do
    learnings = users(:komagata).learnings

    assert_equal practices(:practice1).status_by_learnings(learnings), 'started'
    assert_equal practices(:practice2).status_by_learnings(learnings), 'complete'
    assert_equal practices(:practice3).status_by_learnings(learnings), 'unstarted'
    assert_equal practices(:practice4).status_by_learnings(learnings), 'submitted'
    assert_equal practices(:practice5).status_by_learnings(learnings), 'unstarted'
  end

  test '#exists_learning?(user)' do
    assert practices(:practice1).exists_learning?(users(:komagata))
    assert_not practices(:practice1).exists_learning?(users(:machida))
  end

  test '.save_learning_minute_statistics' do
    LearningMinuteStatistic.delete_all
    assert LearningMinuteStatistic.count.zero?

    Practice.save_learning_minute_statistics

    practice_ids = Practice.joins(:reports).merge(Report.not_wip).distinct.pluck(:id)
    assert_equal practice_ids.size, LearningMinuteStatistic.count
  end

  test '.save_learning_minute_statistics saves average and median of learning minutes per user' do
    practice = practices(:practice3)
    shared_practice = practices(:practice4)
    create_learning_minute_reports(practice, shared_practice)

    Practice.save_learning_minute_statistics

    assert_equal [60, 30], practice.reload.learning_minute_statistic.values_at(:average, :median)
    assert_equal [60, 60], shared_practice.reload.learning_minute_statistic.values_at(:average, :median)
  end

  test '.save_learning_minute_statistics does not save a statistic for a practice without learning time' do
    practice = practices(:practice3)
    create_learning_minute_report(users(:komagata), Date.new(2014, 1, 1), [practice], [])

    Practice.save_learning_minute_statistics

    assert_nil practice.reload.learning_minute_statistic
  end

  test '#learning_minute_per_user sums minutes per user and splits them across the practices of a report' do
    practice = practices(:practice3)
    create_learning_minute_reports(practice, practices(:practice4))

    assert_equal [0.0, 30.0, 150.0], practice.learning_minute_per_user
  end

  test '#learning_minute_per_user does not issue queries per report' do
    practice = practices(:practice3)
    create_learning_minute_reports(practice, practices(:practice4))

    assert_queries_count(1) do
      practice.learning_minute_per_user
    end
  end

  test '#category' do
    practice = practices(:practice1)
    course = courses(:course1)
    category = categories(:category2)

    assert_equal category, practice.category(course)
  end

  test 'source_id_cannot_be_self validation prevents self-reference' do
    practice = practices(:practice1)
    practice.source_id = practice.id

    assert_not practice.valid?
    assert_includes practice.errors[:source_id], 'cannot reference itself'
  end

  test 'source_id_cannot_be_self validation allows nil source_id' do
    practice = practices(:practice1)
    practice.source_id = nil

    assert practice.valid?
  end

  test 'source_id_cannot_be_self validation allows different practice reference' do
    practice1 = practices(:practice1)
    practice2 = practices(:practice2)
    practice1.source_id = practice2.id

    assert practice1.valid?
  end

  test 'foreign key constraint prevents invalid source_id references' do
    practice = practices(:practice1)

    # Try to set a non-existent practice ID
    assert_raises(ActiveRecord::InvalidForeignKey) do
      practice.update!(source_id: 99_999)
    end
  end

  test '#grant_course? returns true when practice has source' do
    assert Practice.new(source_id: 1).grant_course?
    assert_not Practice.new(source_id: nil).grant_course?
  end

  test '#reports_count sums reports of self and source when include_source is true' do
    source_practice = practices(:practice67)
    practice = practices(:practice68)
    initial_count = practice.reports_count(include_source: true)

    Report.create!(
      user: users(:komagata),
      title: '日報が存在しないRailsコースのコピー元プラクティスの日報',
      description: '日報が存在しないRailsコースのコピー元プラクティスの日報です。',
      practices: [source_practice],
      reported_on: Time.zone.today
    )
    Report.create!(
      user: users(:komagata),
      title: '日報が存在しない給付金コースのプラクティスの日報',
      description: '日報が存在しない給付金コースのプラクティスの日報です。',
      practices: [practice],
      reported_on: Time.zone.today - 1
    )

    assert_equal initial_count + 2, practice.reports_count(include_source: true)
  end

  test '#reports_count counts only self reports when include_source is false' do
    practice = practices(:practice67)
    initial_count = practice.reports_count(include_source: false)

    Report.create!(
      user: users(:komagata),
      title: '日報が存在しないRailsコースのコピー元プラクティスの日報',
      description: '日報が存在しないRailsコースのコピー元プラクティスの日報です。',
      practices: [practice],
      reported_on: Time.zone.today
    )

    assert_equal initial_count + 1, practice.reports_count(include_source: false)
  end

  test '#reports_count does not double count reports when associated with both source and practice' do
    source_practice = practices(:practice67)
    practice = practices(:practice68)
    initial_count = practice.reports_count(include_source: false)
    initial_count_including_source = practice.reports_count(include_source: true)

    Report.create!(
      user: users(:komagata),
      title: '日報が存在しないRailsコースのコピー元プラクティス、日報が存在しない給付金コースのプラクティスの両方に関連する日報',
      description: '日報が存在しないRailsコースのプラクティス、日報が存在しない給付金コースのプラクティスの両方に関連する日報です。',
      practices: [source_practice, practice],
      reported_on: Time.zone.today
    )

    assert_equal initial_count + 1, practice.reports_count(include_source: false)
    assert_equal initial_count_including_source + 1, practice.reports_count(include_source: true)
  end

  test '#pages_count sums pages of self and source when include_source is true' do
    normal_practice = Practice.create!(
      title: 'テスト用プラクティス 通常コース',
      description: 'テスト用',
      categories: [categories(:category1)],
      goal: 'goal...'
    )
    grant_practice = Practice.create!(
      title: 'テスト用プラクティス 給付金コース',
      description: 'テスト用',
      categories: [categories(:category1)],
      goal: 'goal...',
      source_practice: normal_practice
    )

    Page.create!(title: '通常のプラクティスDoc', body: '本文', user: users(:kimura), practice: normal_practice)
    Page.create!(title: '給付金のプラクティスDoc', body: '本文', user: users(:kimura), practice: grant_practice)

    assert_equal 2, grant_practice.pages_count(include_source: true)
  end

  test '#pages_count counts only self pages when include_source is false' do
    normal_practice = Practice.create!(
      title: 'テスト用プラクティス 通常コース',
      description: 'テスト用',
      categories: [categories(:category1)],
      goal: 'goal...'
    )
    grant_practice = Practice.create!(
      title: 'テスト用プラクティス 給付金コース',
      description: 'テスト用',
      categories: [categories(:category1)],
      goal: 'goal...',
      source_practice: normal_practice
    )

    Page.create!(title: '通常のプラクティスDoc', body: '本文', user: users(:kimura), practice: normal_practice)
    Page.create!(title: '給付金のプラクティスDoc', body: '本文', user: users(:kimura), practice: grant_practice)

    assert_equal 1, grant_practice.pages_count(include_source: false)
  end

  test 'deletes submission template when description is blank' do
    practice = practices(:practice1)

    assert_difference 'Template.count', -1 do
      practice.update!(
        template_attributes: {
          description: ''
        }
      )
    end

    assert_nil practice.reload.template
  end

  test 'deletes submission template when submission is false' do
    practice = practices(:practice1)

    assert_difference 'Template.count', -1 do
      practice.update!(submission: false)
    end

    assert_nil practice.reload.template
  end

  private

  def create_learning_minute_reports(practice, shared_practice)
    create_learning_minute_report(users(:hajime), Date.new(2014, 1, 1), [practice], [['09:00', '10:00'], ['13:00', '13:30']])
    create_learning_minute_report(users(:hajime), Date.new(2014, 1, 2), [practice, shared_practice], [['09:00', '11:00']])
    create_learning_minute_report(users(:kimura), Date.new(2014, 1, 1), [practice], [['09:00', '09:30']])
    create_learning_minute_report(users(:kimura), Date.new(2014, 1, 2), [practice], [['09:00', '19:00']], wip: true)
    create_learning_minute_report(users(:komagata), Date.new(2014, 1, 1), [practice], [])
  end

  def create_learning_minute_report(user, reported_on, practices, time_ranges, wip: false)
    learning_times = time_ranges.map do |started_at, finished_at|
      LearningTime.new(
        started_at: Time.zone.parse("#{reported_on} #{started_at}"),
        finished_at: Time.zone.parse("#{reported_on} #{finished_at}")
      )
    end

    Report.create!(
      user:,
      title: "学習時間の統計 #{reported_on}",
      description: '学習時間の統計を確かめる日報です。',
      reported_on:,
      practices:,
      learning_times:,
      wip:
    )
  end
end

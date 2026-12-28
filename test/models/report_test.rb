# frozen_string_literal: true

require 'test_helper'

class ReportTest < ActiveSupport::TestCase
  test '#previous' do
    assert_equal reports(:report1), reports(:report2).previous
    assert_equal reports(:report22), reports(:report26).previous
    assert_equal reports(:report27), reports(:report22).previous
  end

  test '#next' do
    assert_equal reports(:report2), reports(:report1).next
  end

  test '#anchor' do
    report = reports(:report1)
    assert_equal "report_#{report.id}", report.anchor
  end

  test '#path' do
    report = reports(:report1)
    assert_equal "/reports/#{report.id}", report.path
  end

  test '#serial_number' do
    report1 = reports(:report1)
    report2 = reports(:report2)
    assert_equal report1.serial_number, 1
    assert_equal report2.serial_number, 2
  end

  test '#total_learning_time' do
    assert_equal 420, reports(:report1).total_learning_time
    assert_equal 0, reports(:report3).total_learning_time
  end

  test '#latest_of_user?' do
    assert_not reports(:report31).latest_of_user?
    assert reports(:report32).latest_of_user?
  end

  test '#interval' do
    assert_equal 10, reports(:report32).interval
  end

  test 'save_uniquely does not save duplicate report and adds validation errors' do
    Report.create!(
      user: users(:komagata),
      reported_on: Time.zone.today,
      title: 'report1',
      description: 'report1本文'
    )

    duplicate_report = Report.new(
      user: users(:komagata),
      reported_on: Time.zone.today,
      title: 'report2',
      description: 'report2本文'
    )
    assert_not duplicate_report.save_uniquely
    assert_includes duplicate_report.errors.full_messages, '学習日はすでに存在します'
  end

  test 'removes null bytes from title and description and saves' do
    report = Report.new(
      user: users(:komagata),
      reported_on: Time.zone.today,
      title: "NULL\u0000バイトを含む\u0000タイトル",
      description: "NULL\u0000バイトを含む\u0000本文"
    )

    assert report.save_uniquely
    report.reload
    assert_equal 'NULLバイトを含むタイトル', report.title
    assert_equal 'NULLバイトを含む本文', report.description
  end

  test 'removes null bytes from title and description on update' do
    report = Report.create!(
      user: users(:komagata),
      reported_on: Time.zone.today,
      title: '更新前のタイトル',
      description: '更新前の本文'
    )

    assert report.update(title: "更新した\u0000タイトル", description: "更新した\u0000本文")
    report.reload
    assert_equal '更新したタイトル', report.title
    assert_equal '更新した本文', report.description
  end

  test 'title consisting only of null bytes is treated as blank' do
    report = Report.new(
      user: users(:komagata),
      reported_on: Time.zone.today,
      title: "\u0000",
      description: 'report本文'
    )

    assert_not report.save_uniquely
    assert report.errors.of_kind?(:title, :blank)
  end

  test 'unchecked scope returns reports without checks' do
    unchecked_report = Report.create!(
      user: users(:kimura),
      reported_on: Time.zone.today,
      title: 'テスト未チェックレポート',
      description: '本文'
    )

    assert_empty unchecked_report.checks
    assert_includes Report.unchecked, unchecked_report
  end

  test '.for_practice_including_source returns practice and source reports' do
    practice = practices(:practice66)
    practice_report = reports(:report77)
    source_report = reports(:report76)
    practice_and_source_report = reports(:report78)
    other_report = reports(:report79)
    unrelated_report = reports(:report80)
    result = Report.for_practice_including_source(practice)

    assert_includes result, practice_report
    assert_includes result, source_report
    assert_includes result, practice_and_source_report
    assert_not_includes result, other_report
    assert_not_includes result, unrelated_report
  end

  test 'learning times follow report user when report user changes' do
    report = reports(:report1)
    new_user = users(:hatsuno)

    report.update!(user: new_user)

    assert(report.learning_times.reload.all? { |learning_time| learning_time.user == new_user })
  end
end

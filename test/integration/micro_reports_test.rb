# frozen_string_literal: true

require 'test_helper'

class MicroReportsTimelineTest < ActionDispatch::IntegrationTest
  test 'anonymous users cannot read or post to the timeline' do
    get micro_reports_path
    assert_redirected_to root_path
    assert_no_difference 'MicroReport.count' do
      post micro_reports_path, params: { micro_report: { content: '公開されない投稿' } }
    end
    assert_redirected_to root_path
  end

  test 'members see posts from multiple users newest first with links and recipient context' do
    reply = users(:hajime).micro_reports.create!(comment_user: users(:kimura), content: '応援しています！')
    sign_in :hatsuno
    get micro_reports_path
    assert_response :success
    assert_select '.micro-report', count: 4
    assert_select '.micro-report-timeline__items > .micro-report:first-child', id: "micro_report_#{reply.id}"
    assert_select 'a', text: 'hajimeさんの分報へ'
    assert_select "a[href='#{reply.path}']"
    assert_select 'a', text: '削除する', count: 0
  end

  test 'posting uses the logged in user and returns to the timeline' do
    sign_in :hatsuno
    assert_difference 'MicroReport.count', 1 do
      post micro_reports_path, params: { micro_report: { content: '学習を始めます', user_id: users(:kimura).id, comment_user_id: users(:kimura).id } }
    end
    report = MicroReport.order(:id).last
    assert_equal users(:hatsuno), report.user
    assert_equal users(:hatsuno), report.comment_user
    assert_redirected_to micro_reports_path
  end

  test 'invalid post renders errors and preserves input' do
    sign_in :hatsuno
    assert_no_difference 'MicroReport.count' do
      post micro_reports_path, params: { micro_report: { content: '   ' } }
    end
    assert_response :unprocessable_entity
    assert_select 'textarea[name="micro_report[content]"]', text: '   '
    assert_select '.micro-report', count: 3
  end

  test 'timeline paginates and resolves identical timestamps by id' do
    sign_in :hatsuno
    time = Time.current
    reports = Array.new(26) { |i| users(:hatsuno).micro_reports.create!(content: "投稿#{i}", created_at: time) }
    get micro_reports_path
    assert_select '.micro-report', count: 25
    assert_select '.micro-report-timeline__items > .micro-report:first-child', id: "micro_report_#{reports.last.id}"
    get micro_reports_path(page: 2)
    assert_select "#micro_report_#{reports.first.id}"
  end

  test 'only author or administrator can delete a post' do
    report = micro_reports(:hajime_first_micro_report)
    sign_in :hatsuno
    assert_no_difference 'MicroReport.count' do
      delete micro_report_path(report)
    end
    assert_response :not_found

    sign_in :hajime
    assert_difference 'MicroReport.count', -1 do
      delete micro_report_path(report)
    end
    assert_redirected_to micro_reports_path

    sign_in :komagata
    assert_difference 'MicroReport.count', -1 do
      delete micro_report_path(micro_reports(:hajime_second_micro_report))
    end
    assert_redirected_to micro_reports_path
  end

  test 'inactive users cannot read the timeline' do
    sign_in :hatsuno
    users(:hatsuno).update!(hibernated_at: Time.current)
    get micro_reports_path
    assert_redirected_to root_path
  end
end

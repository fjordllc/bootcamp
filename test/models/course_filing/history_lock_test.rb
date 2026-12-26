# frozen_string_literal: true

require 'test_helper'

# 別の接続から同時に操作するため、トランザクションで囲まずに実行する。
class CourseFiling::HistoryLockTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @first, @last, @draft = [%w[4月 2026-04-01], %w[7月 2026-07-01], %w[10月 2026-10-01]].map do |title, filed_on|
      CourseFiling.create!(title:, filed_on:, content: { 'categories' => [] })
    end
    [@first, @last].each { |filing| filing.update!(submitted_at: Time.current) }
  end

  teardown { CourseFiling.delete_all }

  test 'withdrawal waits for a submission and is refused after it' do
    withdrawn = run_after_lock(-> { CourseFiling.find(@last.id).withdraw }) { assert @draft.submit(@last.version) }

    assert_not withdrawn
    assert_equal @last, CourseFiling.find(@draft.id).previous
  end

  test 'submission of an older draft waits for a newer one and is refused after it' do
    older = CourseFiling.create!(title: '8月', filed_on: '2026-08-01', content: { 'categories' => [] })
    submitted = run_after_lock(-> { CourseFiling.find(older.id).submit(@last.version) }) { assert @draft.submit(@last.version) }

    assert_not submitted
    assert_equal @last, CourseFiling.find(@draft.id).previous
  end

  private

  # 先の操作がロックを持っている間に別の操作を始め、待たせてから先の操作を終える。
  def run_after_lock(operation)
    thread = nil
    CourseFiling.with_history_lock do
      thread = Thread.new { CourseFiling.connection_pool.with_connection { operation.call } }
      wait_until_blocked
      yield
    end
    thread.value
  end

  def wait_until_blocked
    Timeout.timeout(10) do
      sleep 0.01 until CourseFiling.uncached { CourseFiling.connection.select_value(<<~SQL.squish) }.positive?
        SELECT COUNT(*) FROM pg_locks WHERE NOT granted AND pg_backend_pid() = ANY(pg_blocking_pids(pid))
      SQL
    end
  end
end

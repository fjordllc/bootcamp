# frozen_string_literal: true

class AddUserIdToLearningTimes < ActiveRecord::Migration[8.1]
  def up
    add_reference :learning_times, :user, foreign_key: true

    execute <<~SQL
      UPDATE learning_times
      SET user_id = reports.user_id
      FROM reports
      WHERE learning_times.report_id = reports.id
    SQL

    # 日報に紐づかない学習時間はどの集計にも使われておらず、持ち主も特定できない
    execute 'DELETE FROM learning_times WHERE user_id IS NULL'

    change_column_null :learning_times, :user_id, false
  end

  def down
    execute 'DELETE FROM learning_times WHERE report_id IS NULL'
    remove_reference :learning_times, :user, foreign_key: true
  end
end

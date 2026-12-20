# frozen_string_literal: true

# 学習時間の持ち主(user_id)を、紐づく日報の作成者で埋める。
# 日報に紐づかない学習時間は持ち主が分からず、どの集計にも使われていないため削除する。
class BackfillUserIdOfLearningTimes < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      UPDATE learning_times
      SET user_id = reports.user_id
      FROM reports
      WHERE learning_times.report_id = reports.id
        AND learning_times.user_id IS NULL
    SQL

    execute 'DELETE FROM learning_times WHERE user_id IS NULL'
  end

  def down
    # user_id は列ごと schema migration の down で外れる。削除した学習時間は戻せない。
  end
end

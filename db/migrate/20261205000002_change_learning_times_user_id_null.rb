# frozen_string_literal: true

# user_id は db/data/20261205000001_backfill_user_id_of_learning_times.rb で埋めてから NOT NULL にする。
class ChangeLearningTimesUserIdNull < ActiveRecord::Migration[8.1]
  def change
    change_column_null :learning_times, :user_id, false
  end
end

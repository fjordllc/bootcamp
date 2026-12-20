# frozen_string_literal: true

class AddUserIdToLearningTimes < ActiveRecord::Migration[8.1]
  def change
    add_reference :learning_times, :user, foreign_key: true
  end
end

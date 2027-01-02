# frozen_string_literal: true

class AddLockVersionToCourseFilings < ActiveRecord::Migration[8.1]
  def change
    add_column :course_filings, :lock_version, :integer, default: 0, null: false
  end
end

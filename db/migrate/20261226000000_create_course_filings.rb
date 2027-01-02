# frozen_string_literal: true

class CreateCourseFilings < ActiveRecord::Migration[8.1]
  def change
    create_table :course_filings do |t|
      t.string :title, null: false
      t.date :filed_on, null: false
      t.datetime :submitted_at
      t.string :certification_number
      t.string :representative
      t.jsonb :content, null: false
      t.jsonb :reasons, null: false, default: {}
      t.jsonb :pages, null: false, default: {}
      t.jsonb :details, null: false, default: {}

      t.timestamps
    end
    add_index :course_filings, :title, unique: true
  end
end

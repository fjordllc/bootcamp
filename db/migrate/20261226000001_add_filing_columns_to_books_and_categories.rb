# frozen_string_literal: true

class AddFilingColumnsToBooksAndCategories < ActiveRecord::Migration[8.1]
  def change
    change_table :books, bulk: true do |t|
      t.string :author
      t.string :publisher
    end
    add_column :categories, :learning_hours, :decimal, precision: 6, scale: 1
  end
end

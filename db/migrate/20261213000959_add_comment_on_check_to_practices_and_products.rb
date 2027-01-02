# frozen_string_literal: true

class AddCommentOnCheckToPracticesAndProducts < ActiveRecord::Migration[8.1]
  def change
    add_column :practices, :comment_on_check, :text
    add_column :products, :comment_on_check_posted_at, :datetime
  end
end

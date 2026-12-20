# frozen_string_literal: true

class AddPcLoanRequestedToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :pc_loan_requested, :boolean, default: false, null: false
  end
end

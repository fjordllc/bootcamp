# frozen_string_literal: true

class CreateWebauthnChallenges < ActiveRecord::Migration[8.1]
  def change
    create_table :webauthn_challenges do |t|
      t.string :challenge, null: false
      t.string :purpose, null: false
      t.references :user, foreign_key: { on_delete: :cascade }
      t.datetime :created_at, null: false
    end
    add_index :webauthn_challenges, :challenge, unique: true
    add_index :webauthn_challenges, :created_at
  end
end

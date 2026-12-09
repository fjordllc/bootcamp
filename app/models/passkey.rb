# frozen_string_literal: true

class Passkey < ApplicationRecord
  NAME_MAX_LENGTH = 50

  belongs_to :user

  validates :external_id, presence: true, uniqueness: true
  validates :public_key, presence: true
  validates :name, presence: true, length: { maximum: NAME_MAX_LENGTH }

  def record_use!(sign_count)
    update!(sign_count:, last_used_at: Time.current)
  end
end

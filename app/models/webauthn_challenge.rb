# frozen_string_literal: true

# パスキーの登録・ログインで発行したチャレンジ。
# セッションはCookieに保存されるため、古いCookieを再送されても同じチャレンジを使えないよう、
# 発行したチャレンジをサーバー側に記録し、検証時に1回だけ消費する。
class WebauthnChallenge < ApplicationRecord
  TTL = 5.minutes
  PURPOSES = %w[registration authentication].freeze

  belongs_to :user, optional: true

  validates :challenge, presence: true
  validates :purpose, inclusion: { in: PURPOSES }

  class << self
    def issue!(challenge, purpose:, user: nil)
      expired.delete_all
      create!(challenge:, purpose:, user:)
    end

    # 有効期限内の未使用のチャレンジを削除できた場合だけtrueを返す。
    def consume(challenge, purpose:, user: nil)
      return false if challenge.blank?

      where(challenge:, purpose:, user:, created_at: TTL.ago..).delete_all == 1
    end

    private

    def expired
      where(created_at: ...TTL.ago)
    end
  end
end

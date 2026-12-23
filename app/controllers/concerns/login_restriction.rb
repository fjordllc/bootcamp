# frozen_string_literal: true

module LoginRestriction
  extend ActiveSupport::Concern

  private

  # ログインさせない状態のユーザーなら、その理由を返す。
  def login_restriction_message(user)
    if user.retired_on?
      '退会したユーザーです。'
    elsif user.training_completed?
      '研修終了したユーザーです。'
    elsif user.hibernated?
      link = view_context.link_to '休会復帰ページ', new_comeback_path, target: '_blank', rel: 'noopener'
      "休会中です。#{link}から手続きをお願いします。"
    end
  end
end

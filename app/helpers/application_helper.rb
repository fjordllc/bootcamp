# frozen_string_literal: true

module ApplicationHelper
  def movie_available?
    Rails.env.local? || current_user&.admin? || Switchlet.enabled?(:movie)
  end

  def pair_work_available?
    Rails.env.local? || Switchlet.enabled?(:pair_work)
  end

  def pjord_ai_badge(user)
    return unless user.login_name == Pjord::LOGIN_NAME

    tag.span 'AI', class: 'a-badge is-xs is-info', title: 'AIアシスタント'
  end

  # 日報の持ち主だけが設定でオフにできるので、持ち主にだけ案内する
  def pjord_comment_opt_out_notice?(comment, user)
    return false if user.nil? || !user.pjord_comment?
    return false unless comment.user.login_name == Pjord::LOGIN_NAME
    return false unless comment.commentable_type == 'Report'

    comment.commentable.user_id == user.id
  end
end

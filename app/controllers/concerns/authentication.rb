# frozen_string_literal: true

module Authentication
  extend ActiveSupport::Concern

  include Authentication::LoginHelpers
  include Authentication::AccessRequirements

  protected

  def register_last_activity_time_to_db
    super
  rescue ActiveRecord::ConnectionFailed => e
    Rails.logger.warn({ event: 'last_activity_time_not_registered', error_class: e.class.name, request_id: request.request_id }.to_json)
  end

  def not_authenticated
    redirect_to root_path, alert: 'ログインしてください'
  end

  def deny_inactive_user_login
    if hibernated_login?
      logout
      redirect_to root_path, alert: hibernation_login_alert
    elsif training_completed_login?
      logout
      redirect_to root_path, alert: '研修終了したユーザーです。'
    elsif retired_login?
      logout
      redirect_to root_path, alert: '退会したユーザーです。'
    end
  end

  def hibernation_login_alert
    link = view_context.link_to '休会復帰ページ', new_comeback_path, target: '_blank', rel: 'noopener'
    "休会中です。#{link}から手続きをお願いします。"
  end

  def require_login_for_api
    login_from_jwt unless logged_in?
    head :unauthorized unless logged_in?
  end

  def require_admin_login_for_api
    login_from_jwt unless logged_in?
    head :unauthorized unless admin_login?
  end

  def require_mentor_login_for_api
    login_from_jwt unless logged_in?
    head :unauthorized unless mentor_login?
  end

  def require_staff_login_for_api
    login_from_jwt unless logged_in?
    head :unauthorized unless staff_login?
  end

  def require_admin_or_mentor_login_for_api
    return if current_user.admin_or_mentor?

    render json: { error: '権限がありません' }, status: :forbidden
  end
end

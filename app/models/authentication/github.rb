# frozen_string_literal: true

class Authentication::Github
  include Rails.application.routes.url_helpers

  def initialize(user, auth)
    @user = user
    @auth = auth
  end

  def authenticate
    return sign_in if @user.blank?

    link if @user.github_id.blank?
    { path: root_path, notice: 'GitHubと連携しました。' }
  rescue StandardError => e
    Rails.logger.warn "[GitHub Login] ログインに失敗しました。：#{e.message}"
    { path: root_path, alert: 'GitHubログインに失敗しました。数回試しても続く場合、管理者に連絡してください。' }
  end

  private

  def sign_in
    user = User.find_by(github_id: @auth[:uid])
    if user.blank?
      { path: root_path, alert: 'ログインに失敗しました。先にアカウントを作成後、GitHub連携を行ってください。' }
    elsif user.retired_on?
      { path: retirement_path }
    elsif user.training_completed?
      { path: login_path, alert: '研修終了したユーザーです。' }
    elsif user.hibernated?
      { path: login_path, hibernated: true }
    else
      { path: root_path, notice: 'サインインしました。', user_id: user.id, back: true }
    end
  end

  def link
    @user.github_account = @auth[:info][:nickname]
    @user.github_id = @auth[:uid]
    @user.save!
  end
end

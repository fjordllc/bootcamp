# frozen_string_literal: true

class UserSessionsController < ApplicationController
  include LoginRestriction

  skip_before_action :require_active_user_login, raise: false

  rate_limit to: 100, within: 3.minutes, only: :create, name: 'ip', scope: 'login', with: -> { head :too_many_requests }
  rate_limit to: 10, within: 3.minutes, only: :create, name: 'account', scope: 'login',
             by: :login_rate_limit_identity, with: -> { head :too_many_requests }

  def new
    @user = User.new

    respond_to do |format|
      format.html
      format.any { head :not_acceptable }
    end
  end

  def create
    @user = login(params[:user][:login], params[:user][:password], params[:remember])
    if @user
      message = login_restriction_message(@user)
      if message
        logout_with_alert(message)
      else
        redirect_back_or_to root_url, notice: 'ログインしました。'
      end
    else
      @user = User.new
      logout_with_alert('ユーザー名かパスワードが違います。')
    end
  end

  def destroy
    logout if current_user
    redirect_to root_url, notice: 'ログアウトしました。'
  end

  def callback
    auth = request.env['omniauth.auth']
    authentication =
      case params[:provider]
      when 'discord'
        Authentication::Discord.new(current_user, auth)
      when 'github'
        Authentication::Github.new(current_user, auth)
      end
    result = authentication.authenticate
    assign_flash_and_session(result)

    return redirect_back_or_to result[:path] if result[:back]

    redirect_to result[:path]
  end

  def failure
    redirect_to root_path, alert: 'キャンセルしました'
  end

  private

  def login_rate_limit_identity
    login = params[:user][:login] if params[:user].is_a?(ActionController::Parameters)
    Digest::SHA256.hexdigest(login.is_a?(String) ? login.strip.downcase : '')
  end

  def assign_flash_and_session(result)
    flash[:notice] = result[:notice] if result[:notice]
    flash[:alert] = result[:alert] if result[:alert]
    session[:user_id] = result[:user_id] if result[:user_id]
  end

  def logout_with_alert(message)
    logout
    flash.now[:alert] = message
    render 'new'
  end
end

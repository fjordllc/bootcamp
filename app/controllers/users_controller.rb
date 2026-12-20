# frozen_string_literal: true

class UsersController < ApplicationController # rubocop:todo Metrics/ClassLength
  skip_before_action :require_active_user_login, raise: false, only: %i[new create show created]
  before_action :prepare_registration_invitation, only: %i[new]
  before_action :require_registration_invitation, only: %i[create]
  before_action :set_user, only: %w[show]

  PAGER_NUMBER = 24

  def index
    @target = params[:target]
    @target = 'student_and_trainee' unless target_allowlist.include?(@target)
    @entered_tag = params[:tag]
    @watch = params[:watch]

    target_users = fetch_target_users

    if params[:search_word]
      search_user = SearchUser.new(word: params[:search_word], users: target_users, target: @target)
      @users = search_user.search
                          .page(params[:page]).per(PAGER_NUMBER)
                          .preload(:avatar_attachment, :course, :taggings)
                          .order(updated_at: :desc)
    else
      @users = target_users
               .page(params[:page]).per(PAGER_NUMBER)
               .preload(:avatar_attachment, :course, :taggings)
               .order(updated_at: :desc)
    end

    @random_tags = User.tags.sample(20)
    @top3_tags_counts = User.tags.limit(3).map(&:count).uniq
    @tag = ActsAsTaggableOn::Tag.find_by(name: params[:tag])
  end

  def show
    @completed_learnings = @user
                           .learnings
                           .includes(:practice)
                           .where(status: 3)
                           .order(updated_at: :desc)

    @calendar = NicoNicoCalendar.new(@user, params[:niconico_calendar])

    @target_end_date = GrassDateParameter.new(params[:end_date]).target_end_date
    @times = Grass.times(@user, @target_end_date)

    reports = @user.reports_with_learning_times
    @study_streak = StudyStreak.new(reports, include_wip: false)

    if logged_in?
      render :show
    else
      render :unauthorized_show, layout: 'not_logged_in'
    end
  end

  def new
    @user = User.new(@registration_invitation || params.permit(:course_id, :company_id))
    assign_role(@user)
    @user.apply_course_default_os

    respond_to do |format|
      format.html
      format.any { head :not_acceptable }
    end
  end

  def create
    logger.info "[Signup] 1. start create. #{user_params[:email]}"

    @user = User.new(user_params)
    @user.assign_attributes(@registration_invitation) if @registration_invitation
    assign_role(@user)
    @user.course_id ||= Course.first.id
    @user.apply_course_default_os
    @user.build_discord_profile
    @user.credit_card_payment = params[:credit_card_payment]
    @user.uploaded_avatar = user_params[:avatar]
    @user.unsubscribe_email_token = SecureRandom.urlsafe_base64
    @user.profile_deferred = @user.profile_deferrable_signup?

    if @user.staff? || @user.trainee?
      create_free_user!
    else
      create_user!
    end
  end

  def created
    @role = params[:role] || 'student'
    @email = flash[:signup_email]
  end

  def toggle_show_study_streak
    enabled = params[:toggle].present?
    current_user.update!(show_study_streak: enabled)

    redirect_to url_from(params[:redirect_to]) || root_path
  end

  private

  def fetch_target_users
    if @target == 'followings'
      current_user.followees_list(watch: @watch)
    elsif @entered_tag
      User.active_tagged_with(@entered_tag)
    else
      users = User.users_role(@target, allowed_targets: target_allowlist)
      @target == 'inactive' ? users.order(:last_activity_at) : users
    end
  end

  def target_allowlist
    target_allowlist = %w[student_and_trainee student trainee followings mentor graduate adviser year_end_party]
    target_allowlist.push('job_seeking') if current_user.adviser?
    target_allowlist.concat(%w[job_seeking hibernated retired inactive all]) if current_user.mentor? || current_user.admin?
    target_allowlist
  end

  def create_free_user!
    logger.info "[Signup] 2. start create free user. #{@user.email}"
    if @user.save
      session.delete(:registration_invitation)
      logger.info "[Signup] 3. after save free user. #{@user.email}"
      UserMailer.welcome(@user).deliver_now
      notify_to_mentors(@user)
      notify_to_chat(@user)
      ActiveSupport::Notifications.instrument('student_or_trainee.create', user: @user) if @user.trainee?
      logger.info "[Signup] 4. after create times channel for free user. #{@user.email}"
      flash[:signup_email] = @user.email
      redirect_to created_users_path(role: determine_user_role(@user))
    else
      render 'new', locals: { user: @user }
    end
  end

  # rubocop:disable Metrics/MethodLength, Metrics/BlockLength
  def create_user!
    logger.info "[Signup] 2. start create user. #{@user.email}"
    @user.with_lock do
      unless @user.validate
        render 'new'
        return false
      end

      if Card.new.search(email: @user.email)
        logger.error '[Payment] 同じメールアドレスの顧客が既に登録済みです。'
        @user.errors.add :base, '同じメールアドレスの顧客が既に登録済みです。'
        render 'new'
        return false
      end

      token = params[:idempotency_token]

      logger.info "[Signup] 3. before create subscription. #{@user.email}"
      begin
        customer = Card.new.create(@user, params[:stripeToken], token)
        subscription = Subscription.new.create(customer['id'], "#{token}-subscription")
      rescue Stripe::CardError => e
        logger.error "[Payment] customerの作成時にエラーが発生しました: #{e.message}"
        @user.errors.add :base, I18n.translate("stripe.errors.#{e.code}")
        render 'new'
        return false
      end
      logger.info "[Signup] 4. after create subscription.#{@user.email}"

      @user.customer_id = customer['id']
      @user.subscription_id = subscription['id']

      if @user.save
        logger.info "[Signup] 5. after save user. #{@user.email}"
        UserMailer.welcome(@user).deliver_now
        notify_to_mentors(@user)
        notify_to_chat(@user)
        ActiveSupport::Notifications.instrument('student_or_trainee.create', user: @user) if @user.student?
        send_affiliate_kickback(@user)
        flash[:x_conversion] = 'signup'
        flash[:signup_email] = @user.email
        logger.info "[Signup] 8. after create times channel. #{@user.email}"
        redirect_to created_users_path(role: determine_user_role(@user))
      else
        render 'new'
      end
    end
  end
  # rubocop:enable Metrics/MethodLength, Metrics/BlockLength

  def send_affiliate_kickback(user)
    rd_code = session[:affiliate_rd_code]
    return if rd_code.blank?

    AffiliateKickbackJob.perform_later(user.id, rd_code)
    session.delete(:affiliate_rd_code)
  end

  def notify_to_mentors(user)
    User.mentor.each do |mentor|
      ActivityDelivery.with(sender: user, receiver: mentor, sender_roles: user.roles_to_s).notify(:signed_up)
    end
  end

  def notify_to_chat(user)
    ChatNotifier.message "#{user.login_name}さん#{user.roles_to_s.empty? ? '' : "（#{user.roles_to_s}）"}が新たなメンバーとしてJOINしました🎉\r<#{url_for(user)}>"
  end

  def user_params
    params.require(:user).permit(
      :login_name, :name, :name_kana,
      :email, :course_id, :description,
      :github_account, :twitter_account,
      :facebook_url, :blog_url, :password,
      :password_confirmation, :job, :organization,
      :os, { experiences: [] }, :editor, :other_editor,
      :company_id, :nda, :avatar,
      :job_seeker, :pc_loan_requested,
      :tag_list, :after_graduation_hope, :feed_url,
      :country_code, :subdivision_code, :invoice_payment,
      :credit_card_payment,
      :referral_source, :other_referral_source,
      authored_books_attributes: %i[id cover title url _destroy]
    )
  end

  def set_user
    @user = User.where(id: params[:id]).or(User.where(login_name: params[:id])).first!
  end

  def prepare_registration_invitation
    session.delete(:registration_invitation)
    return unless params.key?(:role) || params.key?(:token)

    @registration_invitation = RegistrationInvitation.verify(params[:token])
    return reject_registration_invitation unless @registration_invitation && matching_invitation_query?

    session[:registration_invitation] = params[:token]
  end

  def matching_invitation_query?
    RegistrationInvitation::CLAIM_KEYS.all? do |key|
      provided = params[key]
      provided = 'trainee_select_a_payment_method' if key == 'role' && provided == 'trainee'
      !params.key?(key) || provided.to_s == @registration_invitation[key].to_s
    end
  end

  def require_registration_invitation
    token = session[:registration_invitation]
    @registration_invitation = RegistrationInvitation.verify(token)
    return reject_registration_invitation if token && !@registration_invitation
    return if !params.key?(:role) && matching_invitation_form?(@registration_invitation || {})

    reject_registration_invitation
  end

  def matching_invitation_form?(invitation)
    attributes = params.require(:user)
    valid_role = params[:invitation_role].to_s == invitation['role'].to_s &&
                 attributes.fetch(:role, invitation['role']).to_s == invitation['role'].to_s
    valid_context = invitation.except('role').all? do |key, value|
      attributes.fetch(key, value).to_s == value.to_s
    end
    valid_role && valid_context
  end

  def reject_registration_invitation
    session.delete(:registration_invitation)
    redirect_to root_path, notice: 'アドバイザー・メンター・研修生登録にはTOKENが必要です。'
  end

  def assign_role(user)
    case user.role
    when 'adviser'
      user.adviser = true
    when 'trainee_invoice_payment', 'trainee_credit_card_payment', 'trainee_select_a_payment_method'
      user.trainee = true
    when 'mentor'
      user.mentor = true
    end
  end

  def determine_user_role(user)
    if user.adviser?
      'adviser'
    elsif user.trainee?
      'trainee'
    elsif user.mentor?
      'mentor'
    else
      'student'
    end
  end
end

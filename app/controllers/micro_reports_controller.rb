# frozen_string_literal: true

class MicroReportsController < ApplicationController
  layout 'application'

  def index
    @micro_report = current_user.micro_reports.build
    load_timeline
  end

  def create
    @micro_report = current_user.micro_reports.build(params.require(:micro_report).permit(:content))
    @micro_report.comment_user = current_user

    if @micro_report.save
      redirect_to micro_reports_path, notice: '分報を投稿しました。'
    else
      load_timeline
      render :index, status: :unprocessable_entity
    end
  end

  def destroy
    reports = current_user.admin? ? MicroReport.all : current_user.authored_micro_reports
    reports.find(params[:id]).destroy!
    redirect_to micro_reports_path, notice: '分報を削除しました。', status: :see_other
  end

  private

  def load_timeline
    @micro_reports = MicroReport.order(created_at: :desc, id: :desc)
                                .includes(:user, { comment_user: { avatar_attachment: :blob } }, reactions: :user)
                                .page(params[:page]).per(25)
  end
end

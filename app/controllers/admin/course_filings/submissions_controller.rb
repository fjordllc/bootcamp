# frozen_string_literal: true

class Admin::CourseFilings::SubmissionsController < AdminController
  before_action :set_course_filing

  def create
    @course_filing.update!(submitted_at: Time.current) unless @course_filing.submitted?
    redirect_to admin_course_filing_path(@course_filing), notice: '提出済みにしました。次の変更届はこの内容と比べます。'
  end

  # 後の届出の比較元が変わらないよう、最後に提出したものだけ取り消せる。
  def destroy
    if @course_filing.latest_submitted?
      @course_filing.update!(submitted_at: nil)
      redirect_to admin_course_filing_path(@course_filing), notice: '提出済みを取り消しました。'
    else
      redirect_to admin_course_filing_path(@course_filing), alert: '最後に提出した変更届だけ取り消せます。'
    end
  end

  private

  def set_course_filing
    @course_filing = CourseFiling.find(params[:course_filing_id])
  end
end

# frozen_string_literal: true

class Admin::CourseFilings::SubmissionsController < AdminController
  include CourseFilingVersioning

  before_action :set_course_filing

  def create
    if @course_filing.submitted?
      redirect_to admin_course_filing_path(@course_filing), alert: 'すでに提出済みです。提出された内容を確かめてください。'
    elsif @course_filing.submit(params[:compared_version].presence)
      redirect_to admin_course_filing_path(@course_filing), notice: '提出済みにしました。次の変更届はこの内容と比べます。'
    else
      redirect_to admin_course_filing_path(@course_filing), alert: @course_filing.errors.full_messages.to_sentence
    end
  end

  def destroy
    if @course_filing.withdraw
      redirect_to admin_course_filing_path(@course_filing), notice: '提出済みを取り消しました。'
    else
      redirect_to admin_course_filing_path(@course_filing), alert: '最後に提出した変更届だけ取り消せます。'
    end
  end

  private

  def set_course_filing
    @course_filing = find_course_filing(params[:course_filing_id])
  end
end

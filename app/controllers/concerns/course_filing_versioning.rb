# frozen_string_literal: true

# 画面で見た版の変更届だけを変えられるようにする。版が進んでいたら、何も変えずに最新の画面へ戻す。
module CourseFilingVersioning
  extend ActiveSupport::Concern

  included do
    rescue_from ActiveRecord::StaleObjectError, with: :redirect_to_latest_version
  end

  private

  def find_course_filing(id)
    CourseFiling.find(id).tap do |course_filing|
      course_filing.lock_version = params[:lock_version] if params[:lock_version].present?
    end
  end

  def redirect_to_latest_version(error)
    redirect_to admin_course_filing_path(error.record), alert: 'ほかの操作で変更届が変わっていたため、中止しました。今の内容を確かめてから、やり直してください。'
  end
end

# frozen_string_literal: true

# 下書きの変更届に、給付金コースの現在の内容を取り込み直す。
class Admin::CourseFilings::SnapshotsController < AdminController
  def update
    course_filing = CourseFiling.find(params[:course_filing_id])
    if course_filing.submitted?
      redirect_to admin_course_filing_path(course_filing), alert: '提出済みの届出には取り込めません。'
    else
      # 教材の中身が変わるとページもずれるので、読み取ったページは消す。
      course_filing.update!(content: CurriculumSnapshot.new(Course.grant_course).content, pages: {})
      redirect_to admin_course_filing_path(course_filing), notice: '現在の内容を取り込みました。教材のPDFは作り直してください。'
    end
  end
end

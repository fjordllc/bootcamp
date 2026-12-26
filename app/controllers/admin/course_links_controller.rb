# frozen_string_literal: true

# 給付金コースの教材にある、中身を管理できない外部リンクの一覧
class Admin::CourseLinksController < AdminController
  def index
    @links = CurriculumLinks.new(CurriculumSnapshot.new(Course.grant_course).content)
  end
end

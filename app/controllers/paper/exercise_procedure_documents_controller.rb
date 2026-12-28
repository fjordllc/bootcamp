# frozen_string_literal: true

class Paper::ExerciseProcedureDocumentsController < PaperController
  def show
    @categories = Course.grant_course.filing_categories
  end
end

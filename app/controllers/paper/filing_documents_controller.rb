# frozen_string_literal: true

# 変更届1回分の書類。印刷画面からPDFにする。
class Paper::FilingDocumentsController < PaperController
  def show
    @course_filing = CourseFiling.find(params[:course_filing_id])
    document = @course_filing.documents.find { |item| item.id == params[:id] }
    raise ActiveRecord::RecordNotFound unless document

    render document.id
  end
end

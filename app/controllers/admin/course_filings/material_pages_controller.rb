# frozen_string_literal: true

# 印刷した教材のPDFからページ番号だけを読み取る。PDFは保存しない。
class Admin::CourseFilings::MaterialPagesController < AdminController
  include CourseFilingVersioning

  def create
    course_filing = find_course_filing(params[:course_filing_id])
    pages = read_pages(course_filing)
    if pages.any?
      course_filing.update!(pages: course_filing.replaced_pages(pages))
      redirect_to admin_course_filing_path(course_filing), notice: "#{pages.size}件のページ番号を読み取りました。"
    else
      redirect_to admin_course_filing_path(course_filing), alert: 'ページ番号を読み取れませんでした。この変更届の教材か演習の資料をChromeでPDFに保存したファイルを選んでください。'
    end
  end

  private

  def read_pages(course_filing)
    file = params[:file]
    return {} unless file.respond_to?(:tempfile)

    CourseFiling::MaterialPdf.new(file.tempfile).pages.slice(*course_filing.page_names)
  rescue CourseFiling::MaterialPdf::UnreadableError
    {}
  end
end

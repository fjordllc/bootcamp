# frozen_string_literal: true

# 印刷した教材のPDFからページ番号だけを読み取る。PDFは保存しない。
class Admin::CourseFilings::MaterialPagesController < AdminController
  include CourseFilingVersioning

  def create
    course_filing = find_course_filing(params[:course_filing_id])
    pages = CourseFiling::PageNumbers.new(course_filing, read_file)
    if pages.any?
      course_filing.update!(pages: pages.merged)
      redirect_to admin_course_filing_path(course_filing), notice: read_message(pages)
    else
      redirect_to admin_course_filing_path(course_filing), alert: 'ページ番号を読み取れませんでした。この変更届の教材か演習の資料をChromeでPDFに保存したファイルを選んでください。'
    end
  end

  private

  def read_message(pages)
    unread = pages.unread_names.size
    message = "#{pages.size}件のページ番号を読み取りました。"
    unread.zero? ? message : "#{message}この資料のうち#{unread}件は読み取れず、ページ番号がありません。"
  end

  def read_file
    file = params[:file]
    return {} unless file.respond_to?(:tempfile)

    CourseFiling::MaterialPdf.new(file.tempfile).pages
  rescue CourseFiling::MaterialPdf::UnreadableError
    {}
  end
end

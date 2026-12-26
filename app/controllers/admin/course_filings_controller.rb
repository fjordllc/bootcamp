# frozen_string_literal: true

class Admin::CourseFilingsController < AdminController
  include CourseFilingVersioning

  before_action :set_course_filing, only: %i[show edit update destroy]

  def index
    @course_filings = CourseFiling.latest_first
  end

  def show; end

  def new
    latest = CourseFiling.latest_first.first
    @course_filing = CourseFiling.new(filed_on: Date.current, certification_number: latest&.certification_number, representative: latest&.representative)
  end

  def edit; end

  def create
    @course_filing = CourseFiling.new(course_filing_params.merge(content: CurriculumSnapshot.new(Course.grant_course).content))
    if @course_filing.save
      redirect_to admin_course_filing_path(@course_filing), notice: '現在の内容で変更届を作りました。'
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @course_filing.update(course_filing_params)
      redirect_to admin_course_filing_path(@course_filing), notice: '変更届を更新しました。'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @course_filing.destroy
      redirect_to admin_course_filings_path, notice: '変更届を削除しました。'
    else
      redirect_to admin_course_filing_path(@course_filing), alert: @course_filing.errors.full_messages.to_sentence
    end
  end

  private

  def set_course_filing
    @course_filing = find_course_filing(params[:id])
  end

  def course_filing_params
    params.require(:course_filing).permit(:title, :filed_on, :certification_number, :representative, :lock_version,
                                          reasons: CourseFiling::ITEMS.keys, details: {})
  end
end

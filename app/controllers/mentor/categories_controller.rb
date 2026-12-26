# frozen_string_literal: true

class Mentor::CategoriesController < MentorController
  before_action :set_category, only: %i[show edit update destroy]

  def index
    @categories = Category.includes(:practices).order(:created_at)
  end

  def show; end

  def new
    @category = Category.new
  end

  def edit; end

  def create
    @category = Category.new(category_params)

    if @category.save
      redirect_to mentor_categories_url, notice: 'カテゴリーを作成しました。'
    else
      render action: 'new'
    end
  end

  def update
    if @category.update(category_params)
      redirect_to return_to, notice: 'カテゴリーを更新しました。'
    else
      render action: 'edit'
    end
  end

  def destroy
    @category.destroy
    redirect_to mentor_categories_url, notice: 'カテゴリーを削除しました。'
  end

  private

  def set_category
    @category = Category.find(params[:id])
  end

  def category_params
    params.require(:category).permit(
      :name,
      :slug,
      :description,
      :learning_hours
    )
  end

  def return_to
    course_id = params[:category][:course_id]
    course_id.present? ? course_practices_url(course_id) : mentor_categories_url
  end
end

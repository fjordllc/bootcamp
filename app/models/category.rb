# frozen_string_literal: true

class Category < ApplicationRecord
  # 列のdecimal(6, 1)に入る最大の値
  MAX_LEARNING_HOURS = 99_999.9

  has_many :courses_categories, dependent: :destroy
  has_many :courses, through: :courses_categories
  has_many :categories_practices, dependent: :destroy
  has_many :practices, through: :categories_practices
  validates :name, presence: true
  validates :slug, presence: true
  validates :learning_hours, numericality: { in: 0..MAX_LEARNING_HOURS }, allow_nil: true

  def self.category(practice:, course:)
    categories = practice.categories
    my_categories = categories.where(id: course.category_ids)

    if my_categories.size.positive?
      my_categories.first
    else
      categories.first
    end
  end
end

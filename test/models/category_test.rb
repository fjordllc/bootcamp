# frozen_string_literal: true

require 'test_helper'

class CategoryTest < ActiveSupport::TestCase
  test '.category' do
    practice = practices(:practice1)
    course = courses(:course1)
    category = categories(:category2)

    assert_equal category, Category.category(practice:, course:)
  end

  test 'learning hours accept blank and values that fit the column' do
    category = categories(:category2)

    assert category.update(learning_hours: nil)
    assert category.update(learning_hours: Category::MAX_LEARNING_HOURS)
    assert_not category.update(learning_hours: 100_000)
    assert_not category.update(learning_hours: -1)
  end
end

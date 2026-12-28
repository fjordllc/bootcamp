# frozen_string_literal: true

require 'test_helper'

class CourseTest < ActiveSupport::TestCase
  test '.grant_course' do
    assert_equal courses(:course5), Course.grant_course
  end

  test '#filing_categories' do
    course = Course.grant_course
    assert_includes course.filing_categories, categories(:category24)

    categories(:category24).update!(name: '就職活動（Reスキル）')
    assert_not_includes course.filing_categories, categories(:category24)
  end
end

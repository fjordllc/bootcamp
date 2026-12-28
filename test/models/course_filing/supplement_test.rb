# frozen_string_literal: true

require 'test_helper'

class CourseFiling::SupplementTest < ActiveSupport::TestCase
  test 'long? is true for more than 10 lines' do
    assert_not row(lines(5), lines(5)).long?
    assert_predicate row(lines(5), lines(6)), :long?
    assert_not row('', lines(10)).long?
    assert_predicate row('', lines(11)), :long?
  end

  test 'long? counts blank lines and wrapped lines' do
    assert_predicate row('', "a#{"\n" * 10}b"), :long?
    assert_not row('', lines(10, 'a' * 50)).long?
    assert_predicate row('', lines(6, 'a' * 51)), :long?
  end

  private

  def row(before, after)
    attributes = CourseFiling::Supplement::Row.members.index_with(nil)
    CourseFiling::Supplement::Row.new(**attributes, before:, after:)
  end

  def lines(count, text = 'a')
    Array.new(count, text).join("\n")
  end
end

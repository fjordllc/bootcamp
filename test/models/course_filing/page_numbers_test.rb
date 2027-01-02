# frozen_string_literal: true

require 'test_helper'

class CourseFiling::PageNumbersTest < ActiveSupport::TestCase
  setup do
    practices = [1, 2].map { |id| { 'id' => id, 'title' => "P#{id}", 'submission' => true, 'books' => [] } }
    content = { 'categories' => [{ 'id' => 1, 'name' => 'C', 'practices' => practices }], 'pages' => [{ 'id' => 3, 'title' => 'D' }] }
    @filing = CourseFiling.new(content:, pages: { '1' => 1, 'page-3' => 2, 'exercise-1' => 3 })
  end

  test '#merged replaces only the pages of the same document' do
    assert_equal({ '1' => 5, 'exercise-1' => 3 }, page_numbers({ '1' => 5 }).merged)
    assert_equal({ '1' => 1, 'page-3' => 2, 'exercise-2' => 6 }, page_numbers({ 'exercise-2' => 6 }).merged)
  end

  test '#unread_names covers only the document that was read' do
    assert_equal %w[2 page-3], page_numbers({ '1' => 5 }).unread_names
    assert_equal ['exercise-2'], page_numbers({ 'exercise-1' => 5 }).unread_names
    assert_empty page_numbers({}).unread_names
  end

  test 'ignores names not in the filing' do
    assert_not page_numbers({ '99' => 1 }).any?
    assert_equal 1, page_numbers({ '99' => 1, '2' => 1 }).size
  end

  private

  def page_numbers(read)
    CourseFiling::PageNumbers.new(@filing, read)
  end
end

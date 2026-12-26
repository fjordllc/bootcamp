# frozen_string_literal: true

require 'test_helper'

class CourseFilingsHelperTest < ActionView::TestCase
  test 'changed_text' do
    assert_equal '<span class="is-changed">&lt;b&gt;</span>', changed_text('', '<b>')
    assert_equal '同じ', changed_text('同じ', '同じ')
  end

  test 'practice_anchor' do
    practice = { 'id' => 7, 'title' => 'P' }
    categories = [1, 2].map { |id| { 'id' => id, 'name' => "C#{id}", 'practices' => [practice] } }
    curriculum = CurriculumDiff::Side.new({ 'categories' => categories })

    assert_equal '7', practice_anchor(curriculum, 7, [1, 1])
    assert_equal '7-2-1', practice_anchor(curriculum, 7, [2, 1])
    assert_no_match CourseFiling::MaterialPdf::NAME, '7-2-1'
  end

  test 'curriculum_row' do
    category = { 'number' => 1, 'name' => '準備（Reスキル）', 'description' => '説明', 'practices' => [{ 'title' => 'P1', 'submission' => true }] }

    assert_equal ['1', '準備', '説明', '未入力', '有', '1-1「P1」'], curriculum_row(category)
    assert_equal '10.5時間', curriculum_row(category.merge('learning_hours' => 10.5))[3]
  end

  test 'notice_items' do
    assert_equal ('1'..'11').to_a, notice_items.keys
  end

  test 'filing_date' do
    assert_equal '2026年4月1日', filing_date(Date.new(2026, 4, 1))
  end

  test 'filing_page' do
    assert_equal '－', filing_page(nil)
    assert_equal 'P.42', filing_page(42)
    assert_equal 'P.42', filing_page('P.42')
  end

  test 'filing_pages' do
    assert_equal 'P.42', filing_pages(42, nil)
    assert_equal "P.42\n演習 P.5", filing_pages(42, 5)
  end

  test 'filing_yen' do
    assert_equal '28,532円', filing_yen(28_532)
  end
end

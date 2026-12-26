# frozen_string_literal: true

require 'test_helper'

class CurriculumDiff::HighlightTest < ActiveSupport::TestCase
  test 'marks only the changed part of a line' do
    assert_equal [['教科書の', false], ['8', true], ['章', false]], parts('教科書の7章', '教科書の8章')
  end

  test 'does not split an English word' do
    assert_equal [['cat ', false], ['source.list', true]], parts('cat sources.list', 'cat source.list')
  end

  test 'marks only added lines when the number of lines differs' do
    assert_equal [['a', false], ["\n", false], ['b', true]], parts('a', "a\nb")
  end

  test 'returns the whole text unmarked when nothing changed' do
    assert_equal [["a\nb", false]], parts("a\nb", "a\nb")
  end

  private

  def parts(before, after)
    CurriculumDiff::Highlight.new(before, after).parts.map { |part| [part.text, part.changed] }
  end
end

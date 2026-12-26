# frozen_string_literal: true

require 'test_helper'

class CurriculumMarkdownTest < ActiveSupport::TestCase
  test 'removes fenced code' do
    assert_equal %w[a b], lines_of("a\n````\n```\nx\n````\nb")
    assert_equal %w[a b], lines_of("a\n~~~ sh\nx\n~~~\nb")
    assert_equal ['a'], lines_of("a\n```\nx")
  end

  test 'removes indented code only outside lists' do
    assert_equal ['a', '', '', 'b'], lines_of("a\n\n    x\n\n    y\nb")
    assert_equal ['a', '    b'], lines_of("a\n    b")
    assert_equal ['1. a', '', '    b'], lines_of("1. a\n\n    b")
    assert_equal ['- a', '', 'b', ''], lines_of("- a\n\nb\n\n    x")
  end

  private

  def lines_of(text)
    CurriculumMarkdown.new(text.lines(chomp: true)).lines_without_code
  end
end

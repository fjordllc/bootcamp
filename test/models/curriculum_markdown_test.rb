# frozen_string_literal: true

require 'test_helper'

class CurriculumMarkdownTest < ActiveSupport::TestCase
  test 'removes fenced code' do
    assert_equal %w[a b], lines_of("a\n````\n```\nx\n````\nb")
    assert_equal %w[a b], lines_of("a\n~~~ sh\nx\n~~~\nb")
    assert_equal ['a'], lines_of("a\n```\nx")
  end

  test 'fence marks in indented code do not start a fence' do
    assert_equal ['', '[Docs](/pages/slug)'], lines_of("    ```\n\n[Docs](/pages/slug)")
    assert_equal ['a', '    ```', 'b'], lines_of("a\n    ```\nb")
  end

  test 'removes fences in lists' do
    assert_equal ['', 'b'], lines_of("- ```ruby\n  x\n  ```\n\nb")
    assert_equal ['1. a', '', '   b'], lines_of("1. a\n\n    ```\n    x\n    ```\n   b")
    assert_equal ['b'], lines_of("- ```\n  x\n\nb")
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

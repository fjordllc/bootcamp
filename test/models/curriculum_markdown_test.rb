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

  test 'plain_lines removes marks outside code' do
    assert_equal ['■ 課題', '', '# x [a](b)', '', '- 手順'], plain_lines_of("## 課題\n```sh\n# x [a](b)\n```\n- **手順**")
  end

  test 'plain_inline removes marks and keeps URLs' do
    { '[**資料**](/pages/1)を読む' => '資料（/pages/1）を読む', '[言語](https://a.test/Ruby_(言語) "題名")' => '言語（https://a.test/Ruby_(言語)）',
      '[https://a.test](https://a.test)' => 'https://a.test', '![図](/a.png)と![](/b.png)' => '画像「図」（/a.png）と画像（/b.png）',
      '[![図](/a.png)](/b)' => '画像「図」（/a.png）（/b）', '`[a](b)`と`**`' => '[a](b)と**' }.each do |markdown, plain|
      assert_equal plain, CurriculumMarkdown.plain_inline(markdown)
    end
  end

  test 'plain_inline keeps marks in URLs, code and HTML tags' do
    { '**[x](https://a.test/**old**)**' => 'x（https://a.test/**old**）', '``a`b`` use' => 'a`b use', '`` `a` ``' => '`a`',
      '<code title="**old**">**x**</code>' => '<code title="**old**">x</code>', '**`a**b`**' => 'a**b' }.each do |markdown, plain|
      assert_equal plain, CurriculumMarkdown.plain_inline(markdown)
    end
  end

  test 'plain_inline counts backslashes before marks' do
    { '\\\\`**x**` y' => '\\\\**x** y', '\\`**x**\\`' => '\\`x\\`', '\\\\**x**' => '\\\\x', '\\\\[a](/b)' => '\\\\a（/b）',
      '\\\\\\[a](/b)' => '\\\\\\[a](/b)' }.each do |markdown, plain|
      assert_equal plain, CurriculumMarkdown.plain_inline(markdown)
    end
  end

  test 'plain_inline keeps text that is not a mark' do
    ['2 ** 3 ** 4', '配列[0](1つ目 の値)', '\\[a](b)', 'snake_case * 2', '- [ ] 項目'].each do |text|
      assert_equal text, CurriculumMarkdown.plain_inline(text)
    end
  end

  private

  def plain_lines_of(text)
    CurriculumMarkdown.new(text.lines(chomp: true)).plain_lines
  end

  def lines_of(text)
    CurriculumMarkdown.new(text.lines(chomp: true)).lines_without_code
  end
end

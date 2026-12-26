# frozen_string_literal: true

require 'test_helper'

class CurriculumLinksTest < ActiveSupport::TestCase
  test 'finds markdown links and bare URLs' do
    links = CurriculumLinks.scan("[MDN](https://developer.mozilla.org/ja/ \"題\")と https://example.org/a。\n<https://example.net/b>")

    assert_equal %w[https://developer.mozilla.org/ja/ https://example.org/a https://example.net/b], links.map(&:url)
    assert_equal 'MDN', links.first.text
  end

  test 'keeps paired parentheses in URLs' do
    links = CurriculumLinks.scan('[Guide](https://example.org/a_(b)/c) （https://example.org/Ruby_(x)） (https://example.org/d) [E](<https://example.org/e_(f)>)')

    assert_equal %w[https://example.org/a_(b)/c https://example.org/Ruby_(x) https://example.org/d https://example.org/e_(f)], links.map(&:url)
  end

  test 'ignores code and local addresses' do
    assert_empty CurriculumLinks.scan("`https://a.test`\n```\nhttps://b.test\n```\nhttp://localhost:3000 を開く")
  end

  test 'ignores indented code but not list items' do
    text = "説明\n\n    curl https://a.test\n\n- 項目\n\n    https://b.test\n    - https://c.test\n\n  ```\n  https://d.test\n  ```\n\nhttps://e.test"

    assert_equal %w[https://b.test https://c.test https://e.test], CurriculumLinks.scan(text).map(&:url)
  end

  test 'counts prose after code in a list' do
    text = "- ```ruby\n  https://a.test\n  ```\n\nhttps://b.test"

    assert_equal %w[https://b.test], CurriculumLinks.scan(text).map(&:url)
  end

  test 'finds wiki links' do
    links = CurriculumLinks.scan('[[info]] [[日本語]] [[a]](/pages/b) \\[[c]] `[[d]]` [[ ]]')

    assert_equal ['info', '%E6%97%A5%E6%9C%AC%E8%AA%9E', 'b'], links.map(&:page_key)
    assert_equal 'info', links.first.text
  end

  test 'tells Docs from external sites' do
    links = CurriculumLinks.scan('[a](/pages/info) [b](https://bootcamp.fjord.jp/pages/1060556640#x) [c](https://bootcamp.fjord.jp/practices/1) [d](https://example.org/pages/3)')

    assert_equal ['info', '1060556640', nil, nil], links.map(&:page_key)
    assert_equal [false, false, false, true], links.map(&:external?)
  end

  test 'reference definitions take precedence over wiki links' do
    links = CurriculumLinks.scan("[[Wiki  Only]] [[info]]\n\n[wiki only]: /pages/target")

    assert_equal %w[info target], links.map(&:page_key)
  end

  test 'counts external links of practices and linked Docs once per place' do
    practice = { 'id' => 1, 'title' => 'P', 'description' => 'https://a.test/ https://a.test/', 'goal' => 'https://b.test/', 'books' => [] }
    content = { 'categories' => [{ 'id' => 1, 'name' => 'C', 'practices' => [practice] }], 'pages' => [{ 'id' => 1, 'title' => 'D', 'body' => 'https://a.test/' }] }
    links = CurriculumLinks.new(content)

    assert_equal ['1.1 P', '1.1 P', 'Docs「D」'], links.external.map(&:place)
    assert_equal([['a.test', 2], ['b.test', 1]], links.external_by_host.map { |host, items| [host, items.size] })
  end
end

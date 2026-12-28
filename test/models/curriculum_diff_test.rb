# frozen_string_literal: true

require 'test_helper'

class CurriculumDiffTest < ActiveSupport::TestCase
  test 'no changes when only newline codes differ' do
    diff = diff_of([category(1, [practice(1, 'description' => "a\r\nb")])], [category(1, [practice(1, 'description' => "a\nb\n")])])

    assert_empty diff
    assert_empty diff.practices
  end

  test 'practices only renumbered by an addition are not changes' do
    diff = diff_of([category(1, [practice(1), practice(2)])], [category(1, [practice(3), practice(1), practice(2)])])

    assert_equal [%w[P3 追加]], summary(diff.practices)
  end

  test 'practices only renumbered by a removal are not changes' do
    diff = diff_of([category(1, [practice(1)]), category(2, [practice(2)])], [category(2, [practice(2)])])

    assert_equal [%w[章「C1」 削除]], summary(diff.categories)
    assert_equal [%w[P1 削除]], summary(diff.practices)
  end

  test 'detects the reordered practice only' do
    diff = diff_of([category(1, [practice(1), practice(2), practice(3)])], [category(1, [practice(3), practice(1), practice(2)])])

    assert_equal [%w[P3 変更]], summary(diff.practices)
    assert_equal ['1 C1 の 1.3', '1 C1 の 1.1'], positions(diff.practices.first)
  end

  test 'detects a practice moved to another category' do
    diff = diff_of([category(1, [practice(1), practice(2)]), category(2, [])], [category(1, [practice(1)]), category(2, [practice(2)])])

    assert_equal [%w[P2 変更]], summary(diff.practices)
    assert_equal ['1 C1 の 1.2', '2 C2 の 2.1'], positions(diff.practices.first)
  end

  test 'detects reordered and changed categories' do
    diff = diff_of([category(1, []), category(2, []), category(3, [])],
                   [category(3, []), category(1, []), category(2, []).merge('description' => '新しい説明')])

    assert_equal [%w[章「C3」 変更], %w[章「C2」 変更]], summary(diff.categories)
  end

  test 'separates distant changes and names them by the nearest heading' do
    diff = diff_of([category(1, [practice(1, 'description' => "# 準備\n\n古い\n\n同じ\n\n## 参考リンク\n\nA")])],
                   [category(1, [practice(1, 'description' => "# 準備\n\n新しい\n\n同じ\n\n## 参考リンク\n\nA\nB")])])

    assert_equal([['変更', '準備', '古い', '新しい'], ['追加', '参考リンク', '', 'B']],
                 diff.practices.first.items.map { |item| [item.kind, item.label, item.before, item.after] })
  end

  test 'comments in code are not headings' do
    text = "# 準備\n\n```sh\n# 設定ファイルを表示\ncat %s.conf\n```"
    diff = diff_of([category(1, [practice(1, 'description' => format(text, 'old'))])], [category(1, [practice(1, 'description' => format(text, 'new'))])])

    assert_equal ['準備'], diff.practices.first.items.map(&:label)
  end

  test 'keeps markdown lines that look like diff headers' do
    diff = diff_of([category(1, [practice(1, 'description' => "a\n---\n+++ b\n@@ c")])], [category(1, [practice(1, 'description' => 'a')])])

    assert_equal([['削除', "---\n+++ b\n@@ c", '']], diff.practices.first.items.map { |item| [item.kind, item.before, item.after] })
  end

  test 'text added to a practice is a change of the practice' do
    diff = diff_of([category(1, [practice(1, 'description' => 'a')])], [category(1, [practice(1, 'description' => "a\nb")])])

    assert_equal ['追加'], diff.practices.first.items.map(&:kind)
    assert_equal [%w[P1 変更]], summary(diff.practices)
  end

  test 'shows changes without markdown marks' do
    diff = diff_of([category(1, [practice(1, 'description' => "## [準備](/a)\n\n古い[資料](/pages/1)")])],
                   [category(1, [practice(1, 'description' => "## [準備](/a)\n\n新しい[資料](/pages/2)\n\n### 課題\n\n```sh\n# 表示\n```")])])

    assert_equal([['準備（/a）', '古い資料（/pages/1）', "新しい資料（/pages/2）\n\n■ 課題\n\n\n# 表示"]],
                 diff.practices.first.items.map { |item| [item.label, item.before, item.after] })
  end

  test 'shows markdown marks when only they are changed' do
    [['準備', '**準備**'], ['# 準備', '## 準備'], ['', '```']].each do |before, after|
      diff = diff_of([category(1, [practice(1, 'description' => before)])], [category(1, [practice(1, 'description' => after)])])

      assert_equal([[before, after]], diff.practices.first.items.map { |item| [item.before, item.after] })
    end
  end

  test 'finds a change after more than 10,000 lines' do
    same = Array.new(10_001) { |i| "line#{i}" }.join("\n")
    diff = diff_of([category(1, [practice(1, 'description' => "#{same}\nold")])], [category(1, [practice(1, 'description' => "#{same}\nnew\nadded")])])

    assert_equal([%W[old new\nadded]], diff.practices.first.items.map { |item| [item.before, item.after] })
  end

  test 'titles are not markdown' do
    diff = diff_of([category(1, [practice(1, 'title' => '**kwargs')])], [category(1, [practice(1, 'title' => '**args** 入門')])])

    assert_equal '**args** 入門', diff.practices.first.items.first.after
  end

  test 'detects changes of indentation and blank lines' do
    diff = diff_of([category(1, [practice(1, 'description' => 'text', 'goal' => "a\nb")])],
                   [category(1, [practice(1, 'description' => '    text', 'goal' => "a\n\nb")])])

    assert_equal([['変更', 'text', '    text'], ['追加', '', '（空行）']],
                 diff.practices.first.items.map { |item| [item.kind, item.before, item.after] })
  end

  test 'shows whole text of an added practice' do
    diff = diff_of([category(1, [])], [category(1, [practice(1, 'description' => "a\nb")])])

    assert_equal([['追加', '', "P1\n\na\nb\n\n終了条件\n終了条件"]], diff.practices.first.items.map { |item| [item.kind, item.before, item.after] })
  end

  test 'shows whole text of an added page and practice without markdown marks' do
    added = practice(1, 'description' => "## 課題\n\n**写真**を並べる", 'answer' => '`grid`を使う')
    page = { 'id' => 1, 'title' => 'Docs', 'body' => "# 手順\n\n[例](https://a.test/)" }
    diff = CurriculumDiff.new({ 'categories' => [category(1, [])] }, { 'categories' => [category(1, [added])], 'pages' => [page] })

    assert_equal "P1\n\n■ 課題\n\n写真を並べる\n\n終了条件\n終了条件\n\n解答例\ngridを使う", diff.practices.first.items.first.after
    assert_equal "Docs\n\n■ 手順\n\n例（https://a.test/）", diff.pages.first.items.first.after
  end

  test 'detects submission changes' do
    diff = diff_of([category(1, [practice(1)])], [category(1, [practice(1, 'submission' => true)])])

    assert_equal ['提出物'], diff.practices.first.items.map(&:label)
  end

  test 'lists changes in the order of the material' do
    diff = diff_of([category(1, [practice(1)]), category(2, [practice(2)])],
                   [category(1, [practice(1, 'goal' => '新')]), category(2, [practice(3), practice(2, 'goal' => '新')]).merge('description' => '新')])

    assert_equal %w[P1 章「C2」 P3 P2], diff.changes.map(&:name)
  end

  test 'learning hours entered for the first time are not a change' do
    before = category(1, [])
    assert_empty diff_of([before], [before.merge('learning_hours' => 10.0)])

    diff = diff_of([before.merge('learning_hours' => 10.0)], [before.merge('learning_hours' => 12.0)])
    assert_equal ['講義時間'], diff.categories.first.items.map(&:label)
    assert_predicate diff, :learning_hours_changed?
  end

  test 'a change from zero learning hours is a change of the total' do
    zero = category(1, []).merge('learning_hours' => 0.0)

    assert_predicate diff_of([zero], [zero.merge('learning_hours' => 5.0)]), :learning_hours_changed?
    assert_not diff_of([category(1, [])], [zero.merge('learning_hours' => 5.0)]).learning_hours_changed?
  end

  test 'learning hours made blank are a removal' do
    before = category(1, []).merge('learning_hours' => 10.0)
    items = diff_of([before], [before.merge('learning_hours' => nil)]).categories.first.items

    assert_equal([['削除', '10.0時間', '']], items.map { |item| [item.kind, item.before, item.after] })
  end

  test 'detects replacement with another book of the same title' do
    old_book = book(1, must_read: true)
    diff = diff_of([category(1, [practice(1, 'books' => [old_book])])], [category(1, [practice(1, 'books' => [old_book.merge('id' => 2)])])])

    assert_equal([['必読: B1（書籍ID: 1）', '必読: B1（書籍ID: 2）']], diff.practices.first.items.map { |item| [item.before, item.after] })
  end

  test 'a must read book change is a practice change' do
    diff = diff_of([category(1, [practice(1, 'books' => [book(1, must_read: true), book(2, must_read: true)])])],
                   [category(1, [practice(1, 'books' => [book(1, must_read: false), book(2, must_read: true)])])])

    assert_equal ['書籍'], diff.practices.first.items.map(&:label)
    assert_empty diff.books
    assert_predicate diff, :must_read_total_changed?
    assert_equal [2000, 1000], [diff.before.must_read_total, diff.after.must_read_total]
    assert_equal 1000, diff.after.reference_total
  end

  test 'counts a price change once and not as practice changes' do
    old_book = book(1, must_read: true)
    new_book = old_book.merge('price' => 1500, 'title' => 'B1 改訂版')
    diff = diff_of([category(1, [practice(1, 'books' => [old_book]), practice(2, 'books' => [old_book])])],
                   [category(1, [practice(1, 'books' => [new_book]), practice(2, 'books' => [new_book])])])

    assert_empty diff.practices
    assert_equal 1, diff.changes.size
    assert_equal ['B1 改訂版', '1,500円'], diff.books.first.items.map(&:after)
  end

  test 'author and publisher entered later are not a change' do
    old_book = book(1, must_read: true)
    diff = diff_of([category(1, [practice(1, 'books' => [old_book])])],
                   [category(1, [practice(1, 'books' => [old_book.merge('author' => '著者', 'publisher' => '出版社')])])])

    assert_empty diff
    assert_not diff.materials_changed?
  end

  private

  def diff_of(before, after)
    CurriculumDiff.new({ 'categories' => before }, { 'categories' => after })
  end

  def category(id, practices)
    { 'id' => id, 'name' => "C#{id}", 'description' => '説明', 'practices' => practices }
  end

  def practice(id, attributes = {})
    { 'id' => id, 'title' => "P#{id}", 'description' => '本文', 'goal' => '終了条件', 'submission' => false, 'books' => [] }.merge(attributes)
  end

  def book(id, must_read:)
    { 'id' => id, 'title' => "B#{id}", 'price' => 1000, 'must_read' => must_read }
  end

  def summary(changes)
    changes.map { |change| [change.name, change.kind_label] }
  end

  def positions(change)
    change.items.first.then { |item| [item.before, item.after] }
  end
end

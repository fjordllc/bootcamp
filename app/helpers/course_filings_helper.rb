# frozen_string_literal: true

module CourseFilingsHelper
  # 変更前と違う部分を赤字にする。変更前がなければ全体を赤字にする。
  def changed_text(before, after)
    parts = CurriculumDiff::Highlight.new(before.to_s, after.to_s).parts
    safe_join(parts.map { |part| part.changed ? tag.span(part.text, class: 'is-changed') : part.text })
  end

  # 教材の見出しのid。PDFからページを読み取る名前になるので、最初に出てくる見出しだけプラクティスのIDにする。
  def practice_anchor(curriculum, practice_id, number)
    first = curriculum.practices.fetch(practice_id)['units'].first['number']
    first == number ? practice_id.to_s : [practice_id, *number].join('-')
  end

  # 様式第4号の1行（番号、単元、内容、時間、演習、単元の一覧）
  def curriculum_row(category)
    practices = category['practices']
    units = practices.map.with_index(1) { |practice, i| "#{category['number']}-#{i}「#{CurriculumDiff::Side.short_name(practice['title'])}」" }
    [
      category['number'].to_s, CurriculumDiff::Side.short_name(category['name']), category['description'].to_s,
      category['learning_hours'] ? "#{category['learning_hours']}時間" : '未入力',
      practices.any? { |practice| practice['submission'] } ? '有' : '無', units.join("\n")
    ]
  end

  # 様式第8号の変更項目。番号は様式のとおり。
  def notice_items
    {
      '1' => '申請者（法人）', '2' => '教育訓練実施者', '3' => '教育訓練施設（本校）', '4' => '教育訓練施設（本校以外）',
      '5' => '各教育訓練施設で実施する既指定講座', '6' => "カリキュラム\n※訓練期間、総訓練時間、目標に影響するものを除く",
      '7' => "教材\n※訓練期間、総訓練時間、目標に影響するものを除く", '8' => '主担当講師', '9' => '講師',
      '10' => '実施責任者・事務担当者・問合せ受付者・苦情受付者', '11' => 'その他'
    }
  end

  def filing_date(date)
    "#{date.year}年#{date.month}月#{date.day}日"
  end

  def filing_page(page)
    page.present? ? "P.#{page.to_s.sub(/\AP\.?/i, '')}" : '－'
  end

  def filing_pages(page, exercise_page)
    [filing_page(page), ("演習 #{filing_page(exercise_page)}" if exercise_page)].compact.join("\n")
  end

  def filing_yen(price)
    "#{number_with_delimiter(price)}円"
  end
end

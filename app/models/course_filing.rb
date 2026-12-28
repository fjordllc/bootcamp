# frozen_string_literal: true

# 給付金コースの変更届。作った時点の内容を保存し、1つ前に提出した届出と比べて書類を作る。
class CourseFiling < ApplicationRecord
  ATTRIBUTE_NAMES = {
    'title' => '名前', 'filed_on' => '届出日', 'certification_number' => '認定講座番号', 'representative' => '代表者役職・氏名'
  }.freeze
  # 様式第8号の番号
  ITEMS = { '6' => 'カリキュラム', '7' => '教材', '11' => 'その他' }.freeze
  KINDS = %w[変更 修正].freeze
  Document = Data.define(:id, :title, :note)
  CHANGE_DOCUMENTS = [
    Document.new(id: 'application', title: '変更申請書', note: '経済産業大臣あての表紙'),
    Document.new(id: 'notice', title: '様式第8号 変更届', note: '変更した項目と理由'),
    Document.new(id: 'supplement', title: '補足資料', note: '変更した場所のページと変更前後。A4横')
  ].freeze
  CONTENT_DOCUMENTS = [
    Document.new(id: 'materials', title: '申請講座で使用する教材', note: '変更後の全文。リンク先のDocsの本文も付録に載せる'),
    Document.new(id: 'exercises', title: '演習の具体的な実施手順等を示す資料', note: '提出物の課題と解答例'),
    Document.new(id: 'curriculum', title: '様式第4号に写す表', note: '章ごとの内容と講義時間'),
    Document.new(id: 'books', title: '使用書籍一覧と教材費', note: '様式第5号の教材費に写す金額'),
    Document.new(id: 'links', title: '外部のリンク先一覧', note: '本文を載せられない外部サイト')
  ].freeze
  # 提出した後でも変えてよいもの。pagesは次の届出で「変更前のページ」になる。
  EDITABLE_AFTER_SUBMISSION = %w[submitted_at pages updated_at lock_version].freeze

  validates :title, presence: true, uniqueness: true
  validates :filed_on, presence: true
  validates :content, presence: true
  validate :submitted_filing_is_not_changed, on: :update
  validate :submitted_in_order, if: -> { submitted_at_was.nil? && submitted? && filed_on }

  before_destroy :keep_submitted_filing

  scope :latest_first, -> { order(filed_on: :desc, id: :desc) }
  scope :submitted, -> { where.not(submitted_at: nil) }

  def self.human_attribute_name(attribute, options = {})
    ATTRIBUTE_NAMES.fetch(attribute.to_s) { super }
  end

  # 提出と取り消しは後の届出の比較元を左右するため、全件をロックして1つずつ行う。
  def self.with_history_lock
    # 待っている間に変わった内容を見るため、ロックの前に取った検索結果は使わない。
    uncached do
      transaction do
        lock.order(:id).pluck(:id)
        yield
      end
    end
  end

  # 画面で比べていた届出が変わっていたら、提出しない。
  def submit(compared_version)
    self.class.with_history_lock do
      raise ActiveRecord::StaleObjectError.new(self, 'submit') if compared_version != previous&.version

      update(submitted_at: Time.current)
    end
  end

  # 後の届出の比較元が変わらないよう、最後に提出したものだけ取り消せる。
  def withdraw
    self.class.with_history_lock { latest_submitted? && update(submitted_at: nil) }
  end

  def version
    "#{id}-#{lock_version}"
  end

  def submitted?
    submitted_at.present?
  end

  def previous
    return @previous if defined?(@previous)

    @previous = CourseFiling.submitted.where(filed_on: ...filed_on)
                            .or(CourseFiling.submitted.where(filed_on:, id: ...id)).latest_first.first
  end

  def diff
    @diff ||= CurriculumDiff.new(previous.content, content) if previous
  end

  def curriculum
    @curriculum ||= CurriculumDiff::Side.new(content)
  end

  def links
    @links ||= CurriculumLinks.new(content)
  end

  # プラクティスが載っている教材のページ。手で入れたページを優先する。
  def practice_page(practice_id)
    details.dig(practice_id.to_s, 'page_after').presence || pages[practice_id.to_s]
  end

  def missing_answers
    curriculum.exercises.select { |practice| practice['answer'].blank? }
  end

  # 内容から見て、様式第8号でチェックが必要になりそうな項目。最後は人が決める。
  def suggested_items
    return [] unless diff

    { '6' => diff.curriculum_changed?, '7' => diff.materials_changed?, '11' => diff.must_read_total_changed? }.select { |_, changed| changed }.keys
  end

  def missing_reasons
    suggested_items.select { |item| reasons[item].blank? }
  end

  # 変更理由を書いた項目を、様式第8号でチェックする。
  def checked_items
    ITEMS.keys.select { |item| reasons[item].present? }
  end

  def latest_submitted?
    submitted? && CourseFiling.submitted.latest_first.first == self
  end

  # 比べる届出がない最初の1件では、変更点の書類は作れない。
  def documents
    (diff ? CHANGE_DOCUMENTS : []) + CONTENT_DOCUMENTS
  end

  def supplement
    CourseFiling::Supplement.new(self)
  end

  private

  def submitted_filing_is_not_changed
    return if submitted_at_was.nil? || (changed - EDITABLE_AFTER_SUBMISSION).empty?

    errors.add(:base, '提出済みの届出は変えられません。先に提出済みを取り消してください')
  end

  # 後の届出の比較元が変わらないよう、提出済みの届出より前のものは後から提出できない。
  def submitted_in_order
    later = CourseFiling.submitted.where(filed_on: (filed_on + 1)..)
    later = later.or(CourseFiling.submitted.where(filed_on:, id: (id + 1)..)) if persisted?
    return unless later.exists?

    errors.add(:base, 'この届出より後の届出が提出済みです。後の届出の比較元が変わるため、提出済みにできません')
  end

  def keep_submitted_filing
    return unless submitted?

    errors.add(:base, '提出済みの届出は削除できません')
    throw :abort
  end
end

# frozen_string_literal: true

class Report < ApplicationRecord
  include Commentable
  include Checkable
  include Footprintable
  include Searchable
  include Reactionable
  include Watchable
  include WithAvatar
  include Mentioner
  include Bookmarkable
  include Taskable

  enum :emotion, {
    negative: 1,
    neutral: 0,
    positive: 2
  }

  attribute :no_learn, :boolean

  has_many :learning_times, -> { order(:started_at) }, dependent: :destroy, inverse_of: :report
  validates_associated :learning_times
  accepts_nested_attributes_for :learning_times, reject_if: :all_blank, allow_destroy: true
  has_and_belongs_to_many :practices # rubocop:disable Rails/HasAndBelongsToMany
  belongs_to :user, touch: true
  alias sender user

  # PostgreSQLの文字列型はNULLバイトを保存できないため、取り除いてから保存する
  normalizes :title, :description, with: ->(value) { value.delete("\u0000") }

  validates :title, presence: true, uniqueness: { scope: :user_id }, length: { maximum: 255 }
  validates :description, presence: true
  validates :user, presence: true
  validates :reported_on, presence: true, uniqueness: { scope: :user }
  validates :emotion, presence: true
  validate :limited_date_within_range

  after_create ReportCallbacks.new
  # 日報の作成者を変えたら、紐づく学習時間の持ち主も合わせる
  after_update -> { learning_times.update_all(user_id:) }, if: :saved_change_to_user_id? # rubocop:disable Rails/SkipsModelValidations
  after_destroy ReportCallbacks.new
  after_initialize :set_default_emotion, if: :new_record?

  columns_for_keyword_search :title, :description

  mentionable_as :description

  scope :default_order, -> { order(reported_on: :desc, created_at: :desc) }

  scope :unchecked, lambda {
    includes(:checks).where(checks: { id: nil })
  }

  scope :wip, -> { where(wip: true) }

  scope :not_wip, -> { where(wip: false) }

  scope :list, lambda {
    with_avatar
      .preload(comments: { user: { avatar_attachment: :blob } }, checks: { user: { avatar_attachment: :blob } })
      .default_order
  }

  scope :user, ->(user) { where(user_id: user.id) }

  scope :for_practice_including_source, lambda { |practice|
    ids = [practice.id, practice.source_id].compact
    joins(:practices).where(practices: { id: ids }).distinct
  }

  def self.ransackable_attributes(_auth_object = nil)
    %w[title description reported_on emotion wip created_at updated_at user_id]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[user practices comments checks reactions bookmarks]
  end

  class << self
    def faces
      @faces ||= emotions.keys
                         .zip(%w[emotion/negative.svg emotion/neutral.svg emotion/positive.svg])
                         .to_h
                         .with_indifferent_access
    end

    def save_as_markdown!(reports, folder_path)
      reports.each do |report|
        File.open("#{folder_path}/#{report.reported_on}.md", 'w') do |file|
          file.puts("# #{report.title}")
          file.puts
          file.puts(report.description)
        end
      end
    end
  end

  def previous
    Report.where(user:)
          .where('reported_on < ?', reported_on)
          .order(reported_on: :desc)
          .first
  end

  def next
    Report.where(user:)
          .where('reported_on > ?', reported_on)
          .order(:reported_on)
          .first
  end

  def first?
    serial_number == 1
  end

  def serial_number
    Report.select(:id)
          .where(user:)
          .order(:created_at)
          .index(self) + 1
  end

  def first_public?
    !wip && published_at.nil?
  end

  def set_default_emotion
    self.emotion ||= 0
  end

  def total_learning_time
    (learning_times.sum(&:diff) / 60).to_i
  end

  def latest_of_user?
    self == Report.not_wip
                  .where(user:, wip: false)
                  .order(reported_on: :desc)
                  .first
  end

  def interval
    (reported_on - not_wip_previous_of_user.reported_on).to_i
  end

  def not_wip_previous_of_user
    Report.where(user:, wip: false)
          .order(reported_on: :desc)
          .second
  end

  def save_uniquely
    transaction { save }
  rescue ActiveRecord::RecordNotUnique
    errors.add(:base, '学習日はすでに存在します')
    false
  end

  private

  def limited_date_within_range
    min_date = Date.new(2013, 1, 1)
    return if min_date <= reported_on && reported_on <= Date.current

    errors.add(:reported_on, "は#{I18n.l min_date}から今日以前の間の日付にしてください")
  end
end

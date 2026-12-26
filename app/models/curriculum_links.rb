# frozen_string_literal: true

# CurriculumSnapshotのcontentにあるリンクを、本文まで届出に載せられるDocsと、それ以外に分ける。
class CurriculumLinks
  Link = Data.define(:url, :text, :place) do
    def host
      url[%r{\Ahttps?://([^/:?#]+)}, 1]&.downcase || SITE_HOST
    end

    def page_key
      url[%r{\A(?:https?://#{Regexp.escape(SITE_HOST)})?/pages/([^/?#]+)}, 1]
    end

    def external?
      host != SITE_HOST
    end
  end

  SITE_HOST = 'bootcamp.fjord.jp'
  LOCAL_HOSTS = %w[localhost 127.0.0.1 0.0.0.0 example.com].freeze
  CODE = /^(```|~~~).*?^\1|`[^`\n]+`/m
  # 「/wiki/Ruby_(言語)」のような、対になった丸括弧はURLに含める。
  URL = %r{(?:https?://|/pages/)(?:[^\s<>"'`）」、。()]|\([^\s<>"'`）」、。()]*\))+}
  PATTERN = /\[(?<text>[^\]\n]*)\]\(\s*<?(?<linked>#{URL.source}?)>?(?:\s+["'][^\n]*?["'])?\s*\)|(?<bare>#{URL.source})/

  def self.scan(text, place: nil)
    text.to_s.gsub(CODE, '').to_enum(:scan, PATTERN).filter_map do
      match = Regexp.last_match
      url = match[:linked] || match[:bare].sub(/[\].,]+\z/, '')
      link = Link.new(url:, text: match[:text].presence || url, place:)
      link unless LOCAL_HOSTS.include?(link.host)
    end
  end

  def initialize(content)
    @side = CurriculumDiff::Side.new(content)
  end

  # 同じ場所の同じURLは1件に数える。
  def external
    @external ||= all.select(&:external?).uniq { |link| [link.place, link.url] }
  end

  # 件数の多いサイトから並べる。
  def external_by_host
    external.group_by(&:host).sort_by { |host, links| [-links.size, host] }
  end

  private

  def all
    practices = @side.practices.values.flat_map do |practice|
      place = practice['units'].first['minor']
      [practice['description'], practice['goal']].flat_map { |text| self.class.scan(text, place:) }
    end
    practices + @side.pages.values.flat_map { |page| self.class.scan(page['body'], place: "Docs「#{page['title']}」") }
  end
end

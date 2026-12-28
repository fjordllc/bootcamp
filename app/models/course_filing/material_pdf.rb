# frozen_string_literal: true

require 'pdf/reader'

# 「申請講座で使用する教材」と「演習の具体的な実施手順等を示す資料」を印刷したPDFから、項目ごとのページ番号を読み取る。
# ChromeはPDFを作るとき、目次のリンク先（プラクティスのIDなど）をページの場所と一緒に残す。
class CourseFiling::MaterialPdf
  # プラクティスは「1」、リンク先のDocsは「page-1」、演習の資料は「exercise-1」
  NAME = /\A(?:page-|exercise-)?\d+\z/

  class UnreadableError < StandardError; end

  def initialize(io)
    @io = io
  end

  # 項目の名前をページ番号に対応させたハッシュ
  def pages
    reader = PDF::Reader.new(@io)
    objects = reader.objects
    raise UnreadableError, 'PDFを読み取れませんでした' unless objects.deref_hash(objects.trailer[:Root])

    numbers = objects.page_references.each.with_index(1).to_h
    destinations(objects).each_with_object({}) do |(name, target), result|
      number = numbers[objects.deref_array(target)&.first]
      result[name.to_s] = number if number && name.to_s.match?(NAME)
    end
  rescue PDF::Reader::MalformedPDFError, PDF::Reader::UnsupportedFeatureError
    raise UnreadableError, 'PDFを読み取れませんでした'
  end

  private

  def destinations(objects)
    root = objects.deref_hash(objects.trailer[:Root])
    objects.deref_hash(root[:Dests]) || {}
  end
end

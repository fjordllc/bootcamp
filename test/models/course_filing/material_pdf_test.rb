# frozen_string_literal: true

require 'test_helper'
require 'supports/material_pdf_helper'

class CourseFiling::MaterialPdfTest < ActiveSupport::TestCase
  include MaterialPdfHelper

  test 'reads the page of each practice from link destinations' do
    io = material_pdf(pages: 3, destinations: { '101' => 1, 'page-102' => 3, 'exercise-101' => 2, 'heading' => 2 })

    assert_equal({ '101' => 1, 'page-102' => 3, 'exercise-101' => 2 }, CourseFiling::MaterialPdf.new(io).pages)
  end

  test 'returns nothing for a PDF without link destinations' do
    assert_empty CourseFiling::MaterialPdf.new(material_pdf(pages: 1, destinations: {})).pages
  end

  test 'raises an error for a PDF without a catalog' do
    broken = StringIO.new(material_pdf(pages: 1, destinations: {}).string.sub('/Root 1 0 R', '/Root 9 0 R'))

    assert_raises(CourseFiling::MaterialPdf::UnreadableError) { CourseFiling::MaterialPdf.new(broken).pages }
  end

  test 'raises an error for a file that is not a PDF' do
    assert_raises(CourseFiling::MaterialPdf::UnreadableError) { CourseFiling::MaterialPdf.new(StringIO.new('text')).pages }
    assert_raises(CourseFiling::MaterialPdf::UnreadableError) { CourseFiling::MaterialPdf.new(StringIO.new('')).pages }
  end
end

# frozen_string_literal: true

require 'test_helper'

class UsersHelperTest < ActionView::TestCase
  test 'all_countries_with_subdivisions' do
    countries = JSON.parse(all_countries_with_subdivisions)
    assert_includes countries['JP'], %w[北海道 01]
    assert_includes countries['US'], %w[アラスカ州 AK]
  end

  test '#desc_paragraphs' do
    assert_equal [{ id: 0, text: 'こんにちは' }, { id: 1, text: 'よろしく' }], desc_paragraphs(User.new(description: "こんにちは\nよろしく"))
    assert_equal [{ id: 0, text: "#{'あ' * 200}..." }], desc_paragraphs(User.new(description: 'あ' * 201))
  end

  test '#desc_paragraphs returns no paragraphs when the description is not entered' do
    assert_empty desc_paragraphs(User.new(description: nil))
  end

  test '#roles_for_select' do
    user_roles = [
      %w[全員 all],
      %w[現役生 student_and_trainee],
      %w[非アクティブ inactive],
      %w[休会 hibernated],
      %w[退会 retired],
      %w[卒業 graduate],
      %w[アドバイザー adviser],
      %w[メンター mentor],
      %w[研修生 trainee],
      %w[忘年会 year_end_party],
      %w[お試し延長 campaign]
    ]
    assert roles_for_select, user_roles
  end

  test '#jobs_for_select' do
    user_jobs = [
      %w[全員 all],
      %w[学生 student],
      %w[会社員 office_worker],
      %w[フリーター part_time_worker],
      %w[休職中 vacation],
      %w[働いていない unemployed]
    ]
    assert jobs_for_select, user_jobs
  end
end

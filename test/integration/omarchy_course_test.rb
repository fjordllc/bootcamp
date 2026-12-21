# frozen_string_literal: true

require 'test_helper'

class OmarchyCourseTest < ActionDispatch::IntegrationTest
  test 'omarchy course landing page is visible without login' do
    get omarchy_course_path

    assert_response :success
    assert_select 'h1', 'Webエンジニアコース（Omarchy）'
    assert_select 'h3', /先着10名に/
    assert_select 'h3', /貸出PCをそのままプレゼント/
    assert_select "a[href='#{new_user_path(course_id: courses(:course6).id)}']", text: '参加登録', count: 2
  end

  test 'home page links to the Omarchy loan details from the PC requirements' do
    get root_path

    assert_response :success
    assert_select "a[href='#{omarchy_course_path(anchor: 'pc-loan')}']", text: '貸し出しの条件を確認する', count: 1
  end

  test 'home page recommends the used Lets note with Omarchy in the PC requirements' do
    get root_path

    assert_response :success
    assert_select 'section.lp-top-image-section', /学習用のパソコンを/ do
      assert_select 'p', /中古.*CF-SV9.*16GB.*Omarchy/
      assert_select "a[href='https://bootcamp.fjord.jp/articles/214']", count: 1
    end
  end

  test 'Omarchy learning PC section recommends the used Lets note' do
    get omarchy_course_path

    assert_response :success
    assert_select '#learning-pc' do
      assert_select 'p', /中古.*CF-SV9.*16GB.*Omarchy/
      assert_select "a[href='https://bootcamp.fjord.jp/articles/214']", count: 1
    end
  end

  test 'curriculum links to loan details and signup only for the Omarchy course' do
    get practices_path

    assert_response :success
    assert_select '#omarchy-course + .l-inner-container', count: 1 do
      assert_select "a[href='#{omarchy_course_path(anchor: 'pc-loan')}']", count: 1
      assert_select "a[href='#{new_user_path(course_id: courses(:course6).id)}']", text: 'Omarchyコースに参加登録', count: 1
    end
    assert_select '.lp-course-practices__items' do
      assert_select "a[href='#{omarchy_course_path(anchor: 'pc-loan')}']", count: 1
      assert_select "a[href='#{new_user_path(course_id: courses(:course6).id)}']", count: 1
    end
  end

  test 'curriculum hides the Omarchy signup action when logged in' do
    post user_sessions_path, params: { user: { login: 'komagata', password: 'testtest' } }

    get practices_path

    assert_response :success
    assert_select '#omarchy-course + .l-inner-container' do
      assert_select "a[href='#{omarchy_course_path(anchor: 'pc-loan')}']", count: 1
      assert_select "a[href='#{new_user_path(course_id: courses(:course6).id)}']", count: 0
    end
  end

  test 'course selection links to loan details only for the Omarchy course' do
    get choose_courses_path

    assert_response :success
    assert_select '#omarchy-course + article', count: 1 do
      assert_select "a[href='#{omarchy_course_path(anchor: 'pc-loan')}']", count: 1
    end
    assert_select '.lp-course-selection__items' do
      assert_select "a[href='#{omarchy_course_path(anchor: 'pc-loan')}']", count: 1
    end
  end

  test 'Omarchy landing page explains pricing and loan delivery' do
    get omarchy_course_path

    assert_response :success
    assert_select '.lp-hero-info__description' do
      assert_select 'p', /月額32,780円（税込）/
      assert_select 'p', /入会金はありません/
      assert_select 'p', /クレジットカードの登録が必要/
      assert_select 'p', /通常3日間（72時間）/
      assert_select 'p', /期間終了前に退会すれば利用料はかかりません/
    end
    assert_select '#pc-loan' do
      assert_select 'p', /学習用PC貸し出しを希望する/
      assert_select 'p', /お試し期間終了後、本登録を確認してから郵送/
    end
    assert_select '#entry p', /期間終了後は自動で課金/
  end
end

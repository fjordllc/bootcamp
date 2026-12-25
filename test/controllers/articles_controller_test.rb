# frozen_string_literal: true

require 'test_helper'

class ArticlesControllerTest < ActionDispatch::IntegrationTest
  test 'anonymous users can view the article list' do
    get articles_path

    assert_article_list
  end

  test 'anonymous users can read the Atom feed' do
    get articles_path(format: :atom)

    assert_response :success
    assert_equal 'application/atom+xml', response.media_type
    assert_includes response.body, articles(:article1).title
  end

  test 'JSON requests by Accept header are not acceptable' do
    get articles_path, headers: { 'Accept' => 'application/json' }

    assert_not_acceptable_without_exception
  end

  test 'JSON requests by path extension are not acceptable' do
    get articles_path(format: :json)

    assert_not_acceptable_without_exception
  end

  test 'unregistered format requests are not acceptable' do
    get articles_path(format: :unregistered)

    assert_not_acceptable_without_exception
  end

  test 'authenticated JSON requests are not acceptable' do
    sign_in users(:komagata)

    get articles_path, headers: { 'Accept' => 'application/json' }

    assert_not_acceptable_without_exception
  end

  test 'JSON requests to the tag route are not acceptable' do
    get tag_path('注目の記事'), headers: { 'Accept' => 'application/json' }

    assert_not_acceptable_without_exception
  end

  test 'requests accepting HTML after another format view the article list' do
    get articles_path, headers: { 'Accept' => 'application/json, text/html' }

    assert_article_list
  end

  test 'requests accepting any format view the article list' do
    get articles_path, headers: { 'Accept' => '*/*' }

    assert_article_list
  end

  private

  def assert_article_list
    assert_response :success
    assert_equal 'text/html', response.media_type
    assert_select '.articles__items'
  end

  def assert_not_acceptable_without_exception
    assert_response :not_acceptable
    assert_empty response.body
  end
end

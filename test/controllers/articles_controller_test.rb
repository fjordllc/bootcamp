# frozen_string_literal: true

require 'test_helper'

class ArticlesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @article = articles(:article1)
  end

  test 'GET show shows a published article for HTML requests' do
    get article_path(@article)

    assert_article_page
  end

  test 'GET show shows the article when HTML is accepted after another format' do
    get article_path(@article), headers: { 'Accept' => 'text/markdown, text/html' }

    assert_article_page
  end

  test 'GET show shows the article when any format is accepted' do
    get article_path(@article), headers: { 'Accept' => '*/*' }

    assert_article_page
  end

  test 'GET show is not acceptable for a Markdown format path' do
    get article_path(@article, format: :md)

    assert_not_acceptable_without_exception
  end

  test 'GET show is not acceptable for Markdown requests by Accept header' do
    get article_path(@article), headers: { 'Accept' => 'text/markdown' }

    assert_not_acceptable_without_exception
  end

  test 'GET show is not acceptable for an unregistered format path' do
    get article_path(@article, format: :unregistered)

    assert_not_acceptable_without_exception
  end

  test 'GET show is not acceptable for a Markdown format path of a WIP article' do
    get article_path(articles(:article3), format: :md)

    assert_not_acceptable_without_exception
  end

  private

  def assert_article_page
    assert_response :success
    assert_equal 'text/html', response.media_type
    assert_select 'h1.article__title', text: @article.title
  end

  def assert_not_acceptable_without_exception
    assert_response :not_acceptable
    assert_empty response.body
  end
end

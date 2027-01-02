# frozen_string_literal: true

require 'test_helper'

class RollbarPartialTest < ActionView::TestCase
  test 'does not report Chrome extension errors' do
    assert blocked?('chrome-extension://ddobgcfepfdpccmgnpfgjcomccpkcdjj/content.js')
  end

  test 'does not report errors raised inside the Hatena Bookmark button script' do
    assert blocked?('https://b.st-hatena.com/js/bookmark_button.js')
  end

  test 'reports errors raised in scripts of this application' do
    assert_not blocked?('https://bootcamp.fjord.jp/packs/js/application.js')
  end

  test 'reports errors raised on hosts that only resemble the Hatena Bookmark script host' do
    assert_not blocked?('https://bxst-hatena.com/js/bookmark_button.js')
    assert_not blocked?('https://b.st-hatena.com.example.com/js/bookmark_button.js')
    assert_not blocked?('https://example.com/?from=https://b.st-hatena.com/js/bookmark_button.js')
  end

  test 'does not report the missing __gCrWeb error raised by the script Chrome for iOS injects into pages' do
    assert ignored_message?("Can't find variable: __gCrWeb")
    assert ignored_message?("ReferenceError: Can't find variable: __gCrWeb")
  end

  test 'reports missing variable errors of this application' do
    assert_not ignored_message?("Can't find variable: Rails")
    assert_not ignored_message?("Can't find variable: __gCrWebExtra")
    assert_not ignored_message?('__gCrWeb is not a function')
  end

  test 'does not report the unresolved application module error raised by browsers without import maps support' do
    message = unresolved_module_specifier_message('application', 'https://bootcamp.fjord.jp/')

    assert ignored_message?(message)
    assert ignored_message?("TypeError: #{message}")
  end

  test 'does not report the unresolved application module error raised by Firefox without import maps support' do
    message = firefox_unresolved_module_specifier_message('application')

    assert ignored_message?(message)
    assert ignored_message?("TypeError: #{message}")
  end

  test 'reports module specifiers of this application that no browser can resolve' do
    page = 'https://bootcamp.fjord.jp/'

    assert_not ignored_message?(unresolved_module_specifier_message('missing', "#{page}assets/application.js"))
    assert_not ignored_message?(unresolved_module_specifier_message('application/missing', page))
    assert_not ignored_message?(firefox_unresolved_module_specifier_message('missing'))
    assert_not ignored_message?(firefox_unresolved_module_specifier_message('application/missing'))
    assert_not ignored_message?('Importing a module script failed.')
  end

  private

  def firefox_unresolved_module_specifier_message(specifier)
    "Error resolving module specifier “#{specifier}”. Relative module specifiers must start with “./”, “../” or “/”."
  end

  def unresolved_module_specifier_message(specifier, referrer)
    %(Module specifier, '#{specifier}' does not start with "/", "./", or "../". Referenced from #{referrer})
  end

  # Rollbar.js drops an item when a stack frame's filename matches any hostBlockList entry as a regular expression.
  def blocked?(filename)
    host_block_list.any? { |pattern| Regexp.new(pattern).match?(filename) }
  end

  def ignored_message?(message)
    ignored_messages.any? { |pattern| Regexp.new(pattern, Regexp::IGNORECASE).match?(message) }
  end

  def host_block_list
    @host_block_list ||= rollbar_config_list('hostBlockList')
  end

  def ignored_messages
    @ignored_messages ||= rollbar_config_list('ignoredMessages')
  end

  def rollbar_config_list(name)
    render partial: 'application/rollbar' if rendered.blank?
    JSON.parse(rendered[/#{name}: (\[.*\]),$/, 1])
  end
end

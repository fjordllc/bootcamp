# frozen_string_literal: true

require 'test_helper'
require 'open3'
require 'rbconfig'

class RollbarInvalidParameterEncodingTest < ActiveSupport::TestCase
  REQUEST_SCRIPT = <<~'RUBY'
    require 'rails'
    require 'action_controller'
    require 'action_dispatch'
    require 'rollbar'
    require 'rollbar/middleware/rails/rollbar'
    require 'rollbar/middleware/rails/show_exceptions'
    require 'json'
    require 'logger'
    require 'stringio'

    Encoding.default_external = Encoding::UTF_8
    load File.expand_path('config/initializers/rollbar.rb')
    reports = []
    Rollbar.configure do |config|
      config.access_token = 'test-token'
      config.logger = Logger.new(File::NULL)
      config.use_async = true
      config.async_handler = ->(payload) { reports << payload }
    end

    class RollbarParameterEncodingTestController < ActionController::Base
      def show
        render plain: params[:filename]
      end

      def create
        render plain: params[:name]
      end

      def unsupported
        raise ActionController::BadRequest, 'unsupported request'
      end

      def unexpected
        raise 'unexpected failure'
      end
    end

    routes = ActionDispatch::Routing::RouteSet.new
    routes.draw do
      get '/files/*filename', to: 'rollbar_parameter_encoding_test#show'
      post '/files', to: 'rollbar_parameter_encoding_test#create'
      get '/unsupported', to: 'rollbar_parameter_encoding_test#unsupported'
      get '/unexpected', to: 'rollbar_parameter_encoding_test#unexpected'
    end

    ActionDispatch::DebugExceptions.include(Rollbar::Middleware::Rails::ShowExceptions)
    app = ActionDispatch::ShowExceptions.new(
      ActionDispatch::DebugExceptions.new(
        Rollbar::Middleware::Rails::RollbarMiddleware.new(routes)
      ),
      ActionDispatch::PublicExceptions.new(File.expand_path('public'))
    )
    log = StringIO.new
    request_options = {}
    if ARGV[1]
      request_options = { method: 'POST', input: ARGV[1], 'CONTENT_TYPE' => 'application/x-www-form-urlencoded' }
    end
    env = Rack::MockRequest.env_for(
      ARGV.fetch(0),
      **request_options,
      'HTTP_ACCEPT' => 'text/html',
      'action_dispatch.logger' => ActiveSupport::Logger.new(log),
      'action_dispatch.log_rescued_responses' => true,
      'action_dispatch.show_exceptions' => :all,
      'action_dispatch.show_detailed_exceptions' => false
    )
    status, _headers, body = app.call(env)
    puts JSON.generate(
      {
        status: status,
        body: body.each.to_a.join,
        exception: env['action_dispatch.exception']&.class&.name,
        message: env['action_dispatch.exception']&.message,
        enabled: Rollbar.configuration.enabled,
        log: log.string,
        reports: reports
      },
      ascii_only: true
    )
  RUBY

  test 'request with an invalidly encoded path parameter is rejected and logged without a Rollbar report' do
    result = request('/files/%E3%82%B3%E3%83%9E%E3%83%21%B3%E3%83%89.png')

    assert_rejected_without_report result
    assert_match(/\AInvalid path parameters: Invalid encoding for parameter/, result.fetch('message'))
  end

  test 'request with a validly encoded path parameter is processed normally' do
    result = request('/files/%E3%82%B3%E3%83%9E%E3%83%B3%E3%83%89.png')

    assert_equal 200, result.fetch('status')
    assert_equal 'コマンド', result.fetch('body')
    assert_nil result.fetch('exception')
    assert_empty result.fetch('reports')
  end

  test 'request with an invalidly encoded query parameter is still reported' do
    result = request('/files/command.png?name=%E3%83')

    assert_equal 400, result.fetch('status')
    assert_reported result, 'ActionController::BadRequest'
    assert_match(/\AInvalid query parameters: /, result.fetch('message'))
  end

  test 'request with an invalidly encoded request body is still reported' do
    result = request('/files', body: 'name=%')

    assert_equal 400, result.fetch('status')
    assert_reported result, 'ActionController::BadRequest'
    assert_match(/\AInvalid request parameters: /, result.fetch('message'))
  end

  test 'bad requests raised for other reasons are still reported' do
    result = request('/unsupported')

    assert_equal 400, result.fetch('status')
    assert_reported result, 'ActionController::BadRequest'
    assert_not_includes result.fetch('body'), 'unsupported request'
  end

  test 'unexpected errors are still reported' do
    result = request('/unexpected')

    assert_equal 500, result.fetch('status')
    assert_reported result, 'RuntimeError'
    assert_not_includes result.fetch('body'), 'unexpected failure'
  end

  private

  def assert_rejected_without_report(result)
    assert_equal 400, result.fetch('status')
    assert_equal 'ActionController::BadRequest', result.fetch('exception')
    assert_empty result.fetch('reports')
    assert_includes result.fetch('log'), result.fetch('exception')
    assert_not_includes result.fetch('body'), result.fetch('exception')
    assert_not_includes result.fetch('body'), 'Invalid encoding'
  end

  def assert_reported(result, exception)
    assert_equal exception, result.fetch('exception')
    assert_includes result.fetch('log'), exception
    reports = result.fetch('reports')

    assert_equal 1, reports.size
    report = reports.first.fetch('data').fetch('body')
    trace = report['trace'] || report.fetch('trace_chain').first

    assert_equal exception, trace.fetch('exception').fetch('class')
  end

  def request(path, body: nil)
    stdout, stderr, status = Open3.capture3(
      { 'RAILS_ENV' => 'production', 'ROLLBAR_ACCESS_TOKEN' => nil },
      RbConfig.ruby, '-e', REQUEST_SCRIPT, *[path, body].compact,
      chdir: Rails.root.to_s
    )

    assert_predicate status, :success?, stderr
    result = JSON.parse(stdout)

    assert result.fetch('enabled'), 'Rollbar must be enabled to test exception reporting'
    result
  end
end

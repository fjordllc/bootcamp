# frozen_string_literal: true

require 'test_helper'

class DatabaseConnectionRetryTest < ActiveSupport::TestCase
  CONNECTION_REFUSED = %(connection to server on socket "/cloudsql/example/.s.PGSQL.5432" failed: Connection refused\n)
  CONNECTION_TIMED_OUT = %(connection to server on socket "/cloudsql/example/.s.PGSQL.5432" failed: timeout expired\n)
  RETRY_TIME_LIMIT = 5

  setup do
    @adapter = ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.new(test_database_config.merge(production_retry_settings))
    @attempts = 0
    @elapsed = 0.0
  end

  teardown do
    @adapter.disconnect!
  end

  test 'production retry settings keep a query working when the database comes back after refusing connections' do
    refused_attempts = 3

    result = with_database_refusing_first(refused_attempts) { @adapter.select_value('SELECT 1') }

    assert_equal 1, result
    assert_equal refused_attempts + 1, @attempts
  end

  test 'production retry settings raise the connection error within the time limit when the database stays down' do
    with_database_refusing_first(Float::INFINITY) do
      assert_raises(ActiveRecord::ConnectionNotEstablished) { @adapter.select_value('SELECT 1') }
    end

    assert_equal production_retry_settings.fetch(:connection_retries) + 1, @attempts
    assert_operator @elapsed, :<=, RETRY_TIME_LIMIT
  end

  test 'production retry settings raise the connection error within the time limit when every connection attempt hangs' do
    with_database_hanging do
      assert_raises(ActiveRecord::ConnectionNotEstablished) { @adapter.select_value('SELECT 1') }
    end

    assert_operator @attempts, :>, 1
    assert_operator @elapsed, :<=, RETRY_TIME_LIMIT
  end

  private

  def test_database_config
    ActiveRecord::Base.connection_db_config.configuration_hash
  end

  def production_retry_settings
    production_config = Rails.application.config.database_configuration.deep_symbolize_keys.fetch(:production)
    production_config.slice(:connection_retries, :retry_deadline, :connect_timeout)
  end

  def with_database_refusing_first(refused_attempts, &)
    connect = PG.method(:connect)
    flaky_connect = lambda do |*args, **options|
      raise PG::ConnectionBad, CONNECTION_REFUSED if @attempts <= refused_attempts

      connect.call(*args, **options)
    end

    with_connection_attempts(flaky_connect, &)
  end

  def with_database_hanging(&)
    hanging_connect = lambda do |*, **options|
      connect_timeout = options[:connect_timeout]
      flunk 'A hanging connection attempt never ends without connect_timeout' unless connect_timeout

      @elapsed += connect_timeout
      raise PG::ConnectionBad, CONNECTION_TIMED_OUT
    end

    with_connection_attempts(hanging_connect, &)
  end

  def with_connection_attempts(connect, &)
    counting_connect = lambda do |*args, **options|
      @attempts += 1
      connect.call(*args, **options)
    end

    @adapter.stub(:sleep, ->(seconds) { @elapsed += seconds }) do
      with_simulated_clock { PG.stub(:connect, counting_connect, &) }
    end
  end

  def with_simulated_clock(&)
    clock = Process.method(:clock_gettime)
    started_at = clock.call(Process::CLOCK_MONOTONIC)
    simulated_clock = ->(*args) { args == [Process::CLOCK_MONOTONIC] ? started_at + @elapsed : clock.call(*args) }

    Process.stub(:clock_gettime, simulated_clock, &)
  end
end

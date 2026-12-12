# frozen_string_literal: true

require 'test_helper'

class DatabaseConnectionRetryTest < ActiveSupport::TestCase
  CONNECTION_REFUSED = %(connection to server on socket "/cloudsql/example/.s.PGSQL.5432" failed: Connection refused\n)

  setup do
    @adapter = ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.new(test_database_config.merge(production_retry_settings))
    @attempts = 0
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

  test 'production retry settings raise the connection error when the database stays down' do
    with_database_refusing_first(Float::INFINITY) do
      assert_raises(ActiveRecord::ConnectionNotEstablished) { @adapter.select_value('SELECT 1') }
    end

    assert_equal production_retry_settings.fetch(:connection_retries) + 1, @attempts
  end

  private

  def test_database_config
    ActiveRecord::Base.connection_db_config.configuration_hash
  end

  def production_retry_settings
    Rails.application.config.database_configuration.deep_symbolize_keys.fetch(:production).slice(:connection_retries, :retry_deadline)
  end

  def with_database_refusing_first(refused_attempts, &)
    connect = PG.method(:connect)
    flaky_connect = lambda do |*args, **options|
      @attempts += 1
      raise PG::ConnectionBad, CONNECTION_REFUSED if @attempts <= refused_attempts

      connect.call(*args, **options)
    end

    @adapter.stub(:sleep, nil) do
      PG.stub(:connect, flaky_connect, &)
    end
  end
end

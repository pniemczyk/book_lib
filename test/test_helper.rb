# frozen_string_literal: true

require 'simplecov'
SimpleCov.start 'rails' do
  minimum_coverage 90
end

ENV['RAILS_ENV'] ||= 'test'
require_relative '../config/environment'
require 'rails/test_help'

module ActionDispatch
  class IntegrationTest
    def post_json(path, body = nil)
      post path, params: body&.to_json, headers: { 'Content-Type' => 'application/json' }
    end

    # Asserts the docs/04 envelope: exactly code, message and details.
    def assert_error_envelope(code, details: {})
      error = response.parsed_body.fetch('error')

      assert_equal %w[code details message], error.keys.sort
      assert_equal code, error['code']
      assert_kind_of String, error['message']
      assert_equal details.deep_stringify_keys, error['details']
    end
  end
end

module ActiveSupport
  class TestCase
    # ponytail: not parallelized; the suite is small and SimpleCov totals stay exact in one process.
    # Parallel workers would need per-worker SimpleCov command names and a merge step.

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Runs a write that bypasses validations inside a savepoint and asserts the database rejects it.
    # The savepoint keeps the test transaction usable after the error.
    def assert_db_rejects(error_class, &)
      assert_raises(error_class) { ActiveRecord::Base.transaction(requires_new: true, &) }
    end

    # Counts SQL statements issued by the block, query-cache hits included (schema and transaction
    # statements excluded), so an N+1 shows up even when repeated requests are served from the cache.
    def count_queries(&)
      count = 0
      counter = ->(*, payload) { count += 1 unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }
      ActiveSupport::Notifications.subscribed(counter, 'sql.active_record', &)
      count
    end

    # Minitest 6 ships without mocks. Replaces an inherited singleton method for the duration of the block.
    def with_singleton_stub(object, method_name, implementation)
      object.define_singleton_method(method_name, &implementation)
      yield
    ensure
      object.singleton_class.remove_method(method_name)
    end

    # Returns the lines Rails.logger wrote during the block.
    def capture_log(&)
      output = StringIO.new
      logger = ActiveSupport::Logger.new(output)
      Rails.logger.broadcast_to(logger)
      yield
      output.string.lines(chomp: true)
    ensure
      Rails.logger.stop_broadcasting_to(logger)
    end

    def with_library_time_zone(zone)
      original = Rails.configuration.x.library_time_zone
      Rails.configuration.x.library_time_zone = zone
      yield
    ensure
      Rails.configuration.x.library_time_zone = original
    end
  end
end

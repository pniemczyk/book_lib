# frozen_string_literal: true

require 'test_helper'

class ErrorsTest < ActionDispatch::IntegrationTest
  class ProbeController < ApiController
    def boom = raise('secret internal detail')
    def echo = render(json: { name: params[:name] })
  end

  def test_unknown_path_returns_not_found_envelope
    get '/nope'

    assert_response :not_found
    assert_error_envelope('not_found')
  end

  def test_unknown_path_with_other_verb_returns_not_found
    delete '/nope/deeper'

    assert_response :not_found
    assert_error_envelope('not_found')
  end

  def test_invalid_json_body_returns_bad_request
    with_probe_routes do
      post '/probe/echo', params: '{"name":', headers: { 'Content-Type' => 'application/json' }

      assert_response :bad_request
      assert_error_envelope('bad_request')
    end
  end

  def test_valid_json_body_is_read_flat
    with_probe_routes do
      post '/probe/echo', params: '{"name":"Anna"}', headers: { 'Content-Type' => 'application/json' }

      assert_response :ok
      assert_equal({ 'name' => 'Anna' }, response.parsed_body)
    end
  end

  def test_unexpected_error_returns_internal_error_without_detail
    with_probe_routes do
      post '/probe/boom'

      assert_response :internal_server_error
      assert_error_envelope('internal_error')
      assert_no_match(/secret|RuntimeError|\.rb:\d+/, response.body)
    end
  end

  private

  # with_routing resets the session afterwards, so callers assert inside the block.
  def with_probe_routes(&)
    with_routing do |set|
      set.draw do
        post 'probe/boom' => 'errors_test/probe#boom'
        post 'probe/echo' => 'errors_test/probe#echo'
      end
      yield
    end
  end
end

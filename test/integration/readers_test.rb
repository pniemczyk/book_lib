# frozen_string_literal: true

require 'test_helper'

class ReadersTest < ActionDispatch::IntegrationTest
  def test_index_lists_readers_by_card_number
    get '/readers'

    assert_response :ok
    assert_equal %w[100001 100002], response.parsed_body['readers'].pluck('card_number')
    assert_equal %w[card_number email name], response.parsed_body['readers'].first.keys.sort
  end

  def test_create_returns_reader_with_lowercased_email
    post_json '/readers', card_number: '100009', name: 'Jan Nowak', email: ' Jan.Nowak@Example.COM '

    assert_response :created
    assert_equal({ 'card_number' => '100009', 'name' => 'Jan Nowak', 'email' => 'jan.nowak@example.com' },
                 response.parsed_body)
  end

  def test_create_with_missing_fields_returns_unprocessable
    post_json '/readers', card_number: '1'

    assert_response :unprocessable_content
    assert_error_envelope('validation_failed', details: { card_number: ['must be exactly 6 digits'],
                                                          name: ["can't be blank"], email: ["can't be blank"] })
  end

  def test_create_with_taken_card_and_email_returns_unprocessable
    post_json '/readers', card_number: '100001', name: 'Anna', email: 'ANNA@example.com'

    assert_response :unprocessable_content
    assert_error_envelope('validation_failed', details: { card_number: ['has already been taken'],
                                                          email: ['has already been taken'] })
  end

  def test_create_with_malformed_email_returns_unprocessable
    post_json '/readers', card_number: '100009', name: 'Jan', email: 'jan-at-example'

    assert_response :unprocessable_content
    assert_error_envelope('validation_failed', details: { email: ['is invalid'] })
  end
end

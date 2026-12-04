# frozen_string_literal: true

require 'test_helper'

class BooksCreateTest < ActionDispatch::IntegrationTest
  BOOK_KEYS = %w[author available catalog_id current_borrowing serial_number title].freeze
  SOLARIS_ID = '7831c745-3302-4430-af2b-6e32accb1ad2'

  def test_create_new_title_returns_created_copy
    post_json '/books', serial_number: '000300', title: 'Lalka', author: 'Bolesław Prus'

    assert_response :created
    body = response.parsed_body

    assert_equal BOOK_KEYS, body.keys.sort
    assert_equal ['000300', 'Lalka', 'Bolesław Prus', true, nil],
                 body.values_at('serial_number', 'title', 'author', 'available', 'current_borrowing')
  end

  def test_create_copy_of_existing_entry
    post_json '/books', serial_number: '000125', catalog_id: SOLARIS_ID

    assert_response :created
    assert_equal [SOLARIS_ID, 'Solaris'], response.parsed_body.values_at('catalog_id', 'title')
  end

  def test_create_keeps_leading_zeros
    post_json '/books', serial_number: '000042', title: 'Lalka', author: 'Bolesław Prus'

    assert_equal '000042', response.parsed_body['serial_number']
  end

  def test_create_with_unknown_catalog_id_returns_not_found
    post_json '/books', serial_number: '000125', catalog_id: '00000000-0000-4000-8000-000000000000'

    assert_response :not_found
    assert_error_envelope('catalog_entry_not_found')
  end

  def test_create_with_invalid_fields_returns_unprocessable
    post_json '/books', serial_number: '12345', title: 'Lalka'

    assert_response :unprocessable_content
    assert_error_envelope('validation_failed',
                          details: { author: ["can't be blank"], serial_number: ['must be exactly 6 digits'] })
  end

  def test_create_with_taken_serial_returns_unprocessable
    post_json '/books', serial_number: '000200', catalog_id: SOLARIS_ID

    assert_response :unprocessable_content
    assert_error_envelope('validation_failed', details: { serial_number: ['has already been taken'] })
  end

  def test_create_with_mixed_input_returns_unprocessable
    post_json '/books', serial_number: '000125', catalog_id: SOLARIS_ID, author: 'Lem'

    assert_response :unprocessable_content
    assert_error_envelope('validation_failed', details: { catalog_id: ['cannot be combined with title or author'] })
  end

  def test_create_with_malformed_catalog_id_returns_unprocessable
    post_json '/books', serial_number: '000125', catalog_id: 'nope'

    assert_response :unprocessable_content
    assert_error_envelope('validation_failed', details: { catalog_id: ['is not a valid catalog ID'] })
  end

  def test_create_with_quantity_returns_unprocessable
    post_json '/books', serial_number: '000125', catalog_id: SOLARIS_ID, quantity: 3

    assert_response :unprocessable_content
    assert_error_envelope('validation_failed', details: { quantity: ['must not be supplied'] })
  end
end

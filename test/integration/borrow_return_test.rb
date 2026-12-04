# frozen_string_literal: true

require 'test_helper'

class BorrowReturnTest < ActionDispatch::IntegrationTest
  def test_borrow_returns_created_borrowing
    freeze_time do
      post_json '/books/000124/borrow', card_number: '100002'

      assert_response :created
      body = response.parsed_body

      assert_equal %w[borrowed_at due_at reader returned_at], body.keys.sort
      assert_equal [Time.current.utc.iso8601, 30.days.from_now.utc.iso8601, nil],
                   body.values_at('borrowed_at', 'due_at', 'returned_at')
      assert_equal '100002', body['reader']['card_number']
    end
  end

  def test_borrow_without_card_number_returns_unprocessable
    post_json '/books/000124/borrow', {}

    assert_response :unprocessable_content
    assert_error_envelope('validation_failed', details: { card_number: ["can't be blank"] })
  end

  def test_borrow_with_array_card_number_is_rejected
    post_json '/books/000124/borrow', card_number: %w[100001 100002]

    assert_response :unprocessable_content
  end

  def test_borrow_errors
    { ['/books/999999/borrow', '100001'] => [:not_found, 'book_not_found'],
      ['/books/000200/borrow', '100001'] => [:not_found, 'book_not_found'],
      ['/books/000124/borrow', '100009'] => [:not_found, 'reader_not_found'],
      ['/books/000123/borrow', '100002'] => [:conflict, 'book_already_borrowed'],
      ['/books/000123/borrow', '100001'] => [:conflict, 'book_already_borrowed'],
      ['/books/000124/borrow',
       '100001'] => [:conflict, 'title_already_borrowed'] }.each do |(path, card), (status, code)|
      post_json path, card_number: card

      assert_response status
      assert_error_envelope(code)
    end
  end

  def test_return_returns_closed_borrowing
    post '/books/000123/return'

    assert_response :ok
    assert_not_nil response.parsed_body['returned_at']
    assert_equal '100001', response.parsed_body['reader']['card_number']
  end

  def test_return_errors
    { '/books/999999/return' => [:not_found, 'book_not_found'],
      '/books/000124/return' => [:conflict, 'book_not_borrowed'] }.each do |path, (status, code)|
      post path

      assert_response status
      assert_error_envelope(code)
    end
  end
end

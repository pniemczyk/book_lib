# frozen_string_literal: true

require 'test_helper'

class BooksShowTest < ActionDispatch::IntegrationTest
  def test_show_returns_copy_with_history_newest_first
    Borrowing.create!(book: books(:solaris_second), reader: readers(:anna), borrowed_at: 5.days.ago,
                      due_at: 25.days.from_now, returned_at: 1.day.ago)

    get '/books/000124'

    assert_response :ok
    body = response.parsed_body

    assert_equal %w[author available borrowings catalog_id current_borrowing serial_number title], body.keys.sort
    assert_equal(%w[100001 100002], body['borrowings'].map { it['reader']['card_number'] })
    assert(body['borrowings'].all? { it['returned_at'] })
  end

  def test_show_includes_open_loan_in_history
    get '/books/000123'

    body = response.parsed_body

    assert_equal 1, body['borrowings'].size
    assert_nil body['borrowings'].first['returned_at']
    assert_equal body['current_borrowing'], body['borrowings'].first
  end

  def test_show_unknown_serial_returns_not_found
    get '/books/999999'

    assert_response :not_found
    assert_error_envelope('book_not_found')
  end

  def test_show_withdrawn_copy_returns_not_found
    get '/books/000200'

    assert_response :not_found
    assert_error_envelope('book_not_found')
  end
end

# frozen_string_literal: true

require 'test_helper'

class BooksDeleteTest < ActionDispatch::IntegrationTest
  SOLARIS_ID = '7831c745-3302-4430-af2b-6e32accb1ad2'

  def test_delete_returns_no_content_and_hides_copy
    delete '/books/000124'

    assert_response :no_content
    assert_empty response.body

    get '/books'

    assert_equal %w[000123], response.parsed_body['books'].pluck('serial_number')
  end

  def test_deleted_copy_is_not_found_everywhere
    delete '/books/000124'

    get '/books/000124'

    assert_error_envelope('book_not_found')
    post_json '/books/000124/borrow', card_number: '100001'

    assert_error_envelope('book_not_found')
    post '/books/000124/return'

    assert_error_envelope('book_not_found')
    delete '/books/000124'

    assert_response :not_found
    assert_error_envelope('book_not_found')
  end

  def test_deleted_serial_cannot_be_reused
    delete '/books/000124'
    post_json '/books', serial_number: '000124', catalog_id: SOLARIS_ID

    assert_response :unprocessable_content
    assert_error_envelope('validation_failed', details: { serial_number: ['has already been taken'] })
    assert_equal 1, Borrowing.where(book: books(:solaris_second)).count
  end

  def test_delete_on_loan_returns_conflict_and_changes_nothing
    delete '/books/000123'

    assert_response :conflict
    assert_error_envelope('book_on_loan')
    assert_nil books(:solaris_first).reload.deleted_at
  end

  def test_withdrawing_last_copy_keeps_entry_and_allows_restock
    entry = catalog_entries(:solaris)
    post '/books/000123/return'
    delete '/books/000123'
    delete '/books/000124'

    get "/catalog_entries/#{SOLARIS_ID}"

    assert_equal [0, 0, []], response.parsed_body.values_at('quantity', 'available_quantity', 'copies')
    assert_equal 2, Borrowing.joins(:book).where(books: { catalog_entry: entry }).count

    post_json '/books', serial_number: '000125', catalog_id: SOLARIS_ID

    assert_response :created
  end
end

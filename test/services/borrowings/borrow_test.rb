# frozen_string_literal: true

require 'test_helper'

module Borrowings
  class BorrowTest < ActiveSupport::TestCase
    include ActiveJob::TestHelper

    def test_call_creates_loan_due_after_loan_term
      freeze_time do
        borrowing = Borrow.call(serial_number: '000124', card_number: '100002')

        assert_equal [books(:solaris_second), readers(:jan)], [borrowing.book, borrowing.reader]
        assert_equal catalog_entries(:solaris), borrowing.catalog_entry
        assert_equal Time.current, borrowing.borrowed_at
        assert_equal borrowing.borrowed_at + 30.days, borrowing.due_at
        assert_nil borrowing.returned_at
      end
    end

    def test_call_does_not_enqueue_jobs
      assert_no_enqueued_jobs { Borrow.call(serial_number: '000124', card_number: '100002') }
    end

    def test_call_requires_card_number
      error = assert_raises(LibraryError::ValidationFailed) { Borrow.call(serial_number: '000124', card_number: ' ') }

      assert_equal({ card_number: ["can't be blank"] }, error.details)
    end

    def test_call_with_unknown_book
      assert_raises(LibraryError::BookNotFound) { Borrow.call(serial_number: '999999', card_number: '100001') }
    end

    def test_call_with_withdrawn_book
      assert_raises(LibraryError::BookNotFound) { Borrow.call(serial_number: '000200', card_number: '100001') }
    end

    def test_call_with_unknown_reader
      assert_raises(LibraryError::ReaderNotFound) { Borrow.call(serial_number: '000124', card_number: '100009') }
    end

    def test_call_with_book_on_loan
      assert_no_difference -> { Borrowing.count } do
        assert_raises(LibraryError::BookAlreadyBorrowed) { Borrow.call(serial_number: '000123', card_number: '100002') }
      end
    end

    def test_call_after_return_starts_new_loan
      Return.call(serial_number: '000123')

      assert_equal readers(:jan), Borrow.call(serial_number: '000123', card_number: '100002').reader
      assert_equal 2, books(:solaris_first).borrowings.count
    end

    def test_call_with_second_copy_of_title_reader_holds
      assert_no_difference -> { Borrowing.count } do
        assert_raises(LibraryError::TitleAlreadyBorrowed) { Borrow.call(serial_number: '000124', card_number: '100001') }
      end
    end

    def test_call_with_second_copy_after_return
      Return.call(serial_number: '000123')

      assert_equal readers(:anna), Borrow.call(serial_number: '000124', card_number: '100001').reader
    end

    def test_call_with_copy_of_another_title
      CatalogEntry.create!(title: 'Solaris', author: 'Stanisław Lem').books.create!(serial_number: '000300')

      assert_equal readers(:anna), Borrow.call(serial_number: '000300', card_number: '100001').reader
    end

    def test_call_translates_reader_and_entry_index_violation
      violation = ActiveRecord::RecordNotUnique.new("violates #{Borrowing::ONE_OPEN_PER_READER_AND_ENTRY}")
      raise_violation = ->(*) { raise violation }

      with_singleton_stub(Book, :transaction, raise_violation) do
        assert_raises(LibraryError::TitleAlreadyBorrowed) { Borrow.call(serial_number: '000124', card_number: '100002') }
      end
    end
  end
end

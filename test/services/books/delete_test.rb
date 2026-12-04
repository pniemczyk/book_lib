# frozen_string_literal: true

require 'test_helper'

module Books
  class DeleteTest < ActiveSupport::TestCase
    def test_call_withdraws_copy_and_keeps_history
      book = Delete.call(serial_number: '000124')

      assert_not_nil book.reload.deleted_at
      assert_equal 1, Borrowing.where(book:).count
      assert_not_includes Book.active, book
    end

    def test_call_refuses_copy_on_loan
      assert_raises(LibraryError::BookOnLoan) { Delete.call(serial_number: '000123') }
      assert_nil books(:solaris_first).reload.deleted_at
    end

    def test_call_with_unknown_or_withdrawn_book
      %w[999999 000200].each do |serial|
        assert_raises(LibraryError::BookNotFound) { Delete.call(serial_number: serial) }
      end
    end
  end
end

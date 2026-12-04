# frozen_string_literal: true

require 'test_helper'

module Borrowings
  class ReturnTest < ActiveSupport::TestCase
    def test_call_closes_open_loan
      freeze_time do
        borrowing = Return.call(serial_number: '000123')

        assert_equal borrowings(:anna_solaris_first), borrowing
        assert_equal Time.current, borrowing.reload.returned_at
        assert_predicate books(:solaris_first), :available?
      end
    end

    def test_call_without_open_loan
      assert_raises(LibraryError::BookNotBorrowed) { Return.call(serial_number: '000124') }
    end

    def test_call_with_card_number_of_the_borrower
      assert_equal borrowings(:anna_solaris_first), Return.call(serial_number: '000123', card_number: '100001')
    end

    def test_call_with_card_number_of_another_reader
      assert_raises(LibraryError::BookNotBorrowed) { Return.call(serial_number: '000123', card_number: '100002') }
      assert_nil borrowings(:anna_solaris_first).reload.returned_at
    end

    def test_call_with_unknown_or_withdrawn_book
      %w[999999 000200].each do |serial|
        assert_raises(LibraryError::BookNotFound) { Return.call(serial_number: serial) }
      end
    end
  end
end

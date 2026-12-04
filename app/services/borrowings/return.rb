# frozen_string_literal: true

module Borrowings
  # Registers that a borrowed copy came back.
  class Return
    # @example
    #   Borrowings::Return.call(serial_number: '000123').returned_at # => now
    #
    # @param serial_number [String] the copy's six-digit serial
    # @param card_number [String, nil] when given, the loan must be this reader's: a stale reader
    #   screen must not return a loan that has since passed to someone else (D-26)
    # @return [Borrowing] the closed loan
    # @raise [LibraryError::BookNotFound]
    # @raise [LibraryError::BookNotBorrowed] the copy has no open loan, or not one of this reader's
    def self.call(serial_number:, card_number: nil)
      Book.transaction do
        book = Book.lock_active!(serial_number)
        borrowing = book.borrowings.open.first || raise(LibraryError::BookNotBorrowed)
        raise LibraryError::BookNotBorrowed if card_number && borrowing.reader.card_number != card_number

        borrowing.update!(returned_at: Time.current)
        borrowing
      end
    end
  end
end

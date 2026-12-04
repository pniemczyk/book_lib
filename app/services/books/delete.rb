# frozen_string_literal: true

module Books
  # Withdraws a copy (soft delete, D-08). Its loans stay in the database and its serial stays taken.
  class Delete
    # @example
    #   Books::Delete.call(serial_number: '000124').deleted_at # => now
    #
    # @param serial_number [String] the copy's six-digit serial
    # @return [Book] the withdrawn copy
    # @raise [LibraryError::BookNotFound]
    # @raise [LibraryError::BookOnLoan] the copy must be returned first
    def self.call(serial_number:)
      Book.transaction do
        book = Book.lock_active!(serial_number)
        raise LibraryError::BookOnLoan if book.borrowings.open.exists?

        book.update!(deleted_at: Time.current)
        book
      end
    end
  end
end

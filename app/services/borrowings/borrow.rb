# frozen_string_literal: true

module Borrowings
  # Registers that a reader borrowed one physical copy. Nothing is scheduled here: the hourly
  # reminder sweep finds the loan by its due date (D-10).
  class Borrow
    # @example
    #   Borrowings::Borrow.call(serial_number: '000124', card_number: '100002') # => #<Borrowing due_at: +30 days>
    #
    # @param serial_number [String] the copy's six-digit serial
    # @param card_number [String, nil] the reader's six-digit card number
    # @return [Borrowing] the new open loan, due LOAN_TERM after now
    # @raise [LibraryError::ValidationFailed] card_number is blank
    # @raise [LibraryError::BookNotFound, LibraryError::ReaderNotFound]
    # @raise [LibraryError::BookAlreadyBorrowed] the copy has an open loan
    # @raise [LibraryError::TitleAlreadyBorrowed] the reader has an open loan on another copy of the same entry
    def self.call(serial_number:, card_number:)
      raise LibraryError::ValidationFailed.new(details: { card_number: ["can't be blank"] }) if card_number.blank?

      Book.transaction { lend(Book.lock_active!(serial_number), card_number) }
    rescue ActiveRecord::RecordNotUnique => e
      # A partial unique index caught a second open loan that bypassed the row locks.
      by_title = e.message.include?(Borrowing::ONE_OPEN_PER_READER_AND_ENTRY)
      raise(by_title ? LibraryError::TitleAlreadyBorrowed : LibraryError::BookAlreadyBorrowed)
    end

    # Runs under the book's row lock. That lock does not serialise one reader's borrows of sibling
    # copies, so the reader row is locked too, always after the book's (D-25).
    def self.lend(book, card_number)
      reader = Reader.lock.find_by(card_number:) || raise(LibraryError::ReaderNotFound)
      refuse_open_loans!(book, reader)

      now = Time.current
      book.borrowings.create!(reader:, borrowed_at: now, due_at: now + Borrowing::LOAN_TERM)
    end

    # The copy's own loan is checked first, so a copy on loan always answers book_already_borrowed.
    def self.refuse_open_loans!(book, reader)
      raise LibraryError::BookAlreadyBorrowed if book.borrowings.open.exists?
      return unless reader.borrowings.open.exists?(catalog_entry_id: book.catalog_entry_id)

      raise LibraryError::TitleAlreadyBorrowed
    end
    private_class_method :lend, :refuse_open_loans!
  end
end

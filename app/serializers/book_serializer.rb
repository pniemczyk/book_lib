# frozen_string_literal: true

class BookSerializer
  # @example
  #   BookSerializer.call(book, history: true) # => { serial_number: '000123', ..., borrowings: [...] }
  #
  # @param book [Book] with catalog_entry and current_borrowing (and its reader) loaded
  # @param history [Boolean] add every loan of the copy, newest first
  # @return [Hash] the docs/04 book shape
  def self.call(book, history: false)
    loan = book.current_borrowing
    data = {
      serial_number: book.serial_number,
      catalog_id: book.catalog_id,
      title: book.title,
      author: book.author,
      available: loan.nil?,
      current_borrowing: loan && BorrowingSerializer.call(loan)
    }
    return data unless history

    data.merge(borrowings: book.borrowings.newest_first.includes(:reader).map { BorrowingSerializer.call(it) })
  end
end

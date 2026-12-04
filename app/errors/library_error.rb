# frozen_string_literal: true

# A rule violation raised by a service. Controllers map it to the error envelope (D-14, D-19).
# Subclasses are nested so this one file satisfies Zeitwerk's one-constant-per-file rule.
class LibraryError < StandardError
  attr_reader :details

  def initialize(message = self.class::MESSAGE, details: {})
    super(message)
    @details = details
  end

  def code = self.class::CODE
  def status = self.class::STATUS

  class BookNotFound < LibraryError
    CODE = 'book_not_found'
    STATUS = :not_found
    MESSAGE = 'Book not found'
  end

  class ReaderNotFound < LibraryError
    CODE = 'reader_not_found'
    STATUS = :not_found
    MESSAGE = 'Reader not found'
  end

  class CatalogEntryNotFound < LibraryError
    CODE = 'catalog_entry_not_found'
    STATUS = :not_found
    MESSAGE = 'Catalog entry not found'
  end

  class BookAlreadyBorrowed < LibraryError
    CODE = 'book_already_borrowed'
    STATUS = :conflict
    MESSAGE = 'Book is already borrowed'
  end

  class TitleAlreadyBorrowed < LibraryError
    CODE = 'title_already_borrowed'
    STATUS = :conflict
    MESSAGE = 'Reader already has a copy of this title on loan'
  end

  class BookNotBorrowed < LibraryError
    CODE = 'book_not_borrowed'
    STATUS = :conflict
    MESSAGE = 'Book is not borrowed'
  end

  class BookOnLoan < LibraryError
    CODE = 'book_on_loan'
    STATUS = :conflict
    MESSAGE = 'Book is on loan and must be returned first'
  end

  class ValidationFailed < LibraryError
    CODE = 'validation_failed'
    STATUS = :unprocessable_content
    MESSAGE = 'Validation failed'

    # Builds the error from an invalid record's messages.
    #
    # @example
    #   LibraryError::ValidationFailed.from(Reader.new).details # => { card_number: ["can't be blank"], ... }
    #
    # @param record [ActiveRecord::Base] a record whose validation failed
    # @return [ValidationFailed] with field => messages details
    def self.from(record)
      new(details: record.errors.to_hash)
    end
  end
end

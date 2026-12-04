# frozen_string_literal: true

module Books
  # Registers one physical copy: either a new title with its first copy, or another copy of an
  # existing catalogue entry chosen explicitly by catalog_id (D-21).
  class Add
    READ_ONLY = %i[quantity available_quantity].freeze

    # @example New title and its first copy
    #   Books::Add.call(serial_number: '000123', title: 'Solaris', author: 'Stanisław Lem')
    # @example Another copy of an existing entry
    #   Books::Add.call(serial_number: '000124', catalog_id: '7831c745-3302-4430-af2b-6e32accb1ad2')
    #
    # @param attributes [Hash, ActionController::Parameters] serial_number, and title + author or catalog_id
    # @return [Book] the new copy
    # @raise [LibraryError::ValidationFailed] invalid or mixed input, or a taken serial number
    # @raise [LibraryError::CatalogEntryNotFound] a well-formed catalog_id that matches no entry
    def self.call(attributes)
      new(attributes.to_h.symbolize_keys).call
    end

    def initialize(attributes)
      @attributes = attributes
    end

    def call
      reject_read_only_and_mixed_input
      book = Book.new(catalog_entry: @attributes.key?(:catalog_id) ? existing_entry : new_entry,
                      serial_number: @attributes[:serial_number])
      ensure_valid(book)
      # Saving the copy saves a new entry first, inside the same transaction.
      Book.transaction { book.save! }
      book
    rescue ActiveRecord::RecordNotUnique
      # A concurrent insert took the serial between validation and insert.
      raise invalid(serial_number: ['has already been taken'])
    end

    private

    def reject_read_only_and_mixed_input
      supplied = READ_ONLY.select { |key| @attributes.key?(key) }
      raise invalid(supplied.index_with { ['must not be supplied'] }) if supplied.any?
      return unless @attributes.key?(:catalog_id) && (@attributes.key?(:title) || @attributes.key?(:author))

      raise invalid(catalog_id: ['cannot be combined with title or author'])
    end

    def existing_entry
      catalog_id = @attributes[:catalog_id].to_s
      raise invalid(catalog_id: ['is not a valid catalog ID']) unless CatalogEntry::CATALOG_ID_FORMAT.match?(catalog_id)

      CatalogEntry.lookup(catalog_id) || raise(LibraryError::CatalogEntryNotFound)
    end

    def new_entry
      CatalogEntry.new(title: @attributes[:title], author: @attributes[:author])
    end

    # Validates the copy and, for a new title, its entry, so every field's messages come back together.
    def ensure_valid(book)
      records = [book.catalog_entry, book].select(&:new_record?)
      errors = records.reject(&:valid?).map { |record| record.errors.to_hash }
      raise invalid(errors.reduce(:merge)) if errors.any?
    end

    def invalid(details)
      LibraryError::ValidationFailed.new(details:)
    end
  end
end

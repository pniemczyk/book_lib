# frozen_string_literal: true

require 'test_helper'

module Books
  class AddTest < ActiveSupport::TestCase
    SOLARIS_ID = '7831c745-3302-4430-af2b-6e32accb1ad2'

    def test_call_creates_entry_and_first_copy
      book = nil
      assert_difference -> { CatalogEntry.count } => 1, -> { Book.count } => 1 do
        book = Add.call(serial_number: '000300', title: 'Lalka', author: 'Bolesław Prus')
      end

      assert_predicate book, :persisted?
      assert_equal %w[000300 Lalka], [book.serial_number, book.title]
      assert_match CatalogEntry::CATALOG_ID_FORMAT, book.catalog_id
    end

    def test_call_with_duplicate_serial_rolls_back_entry
      error = nil
      assert_no_difference -> { CatalogEntry.count }, -> { Book.count } do
        error = assert_raises(LibraryError::ValidationFailed) do
          Add.call(serial_number: '000123', title: 'Lalka', author: 'Bolesław Prus')
        end
      end

      assert_equal({ serial_number: ['has already been taken'] }, error.details)
    end

    def test_call_maps_insert_race_to_validation_error
      race = ->(*) { raise ActiveRecord::RecordNotUnique }
      error = with_singleton_stub(Book, :transaction, race) do
        assert_raises(LibraryError::ValidationFailed) { Add.call(serial_number: '000301', catalog_id: SOLARIS_ID) }
      end

      assert_equal({ serial_number: ['has already been taken'] }, error.details)
    end

    def test_call_adds_copy_by_catalog_id
      book = nil
      assert_no_difference -> { CatalogEntry.count } do
        book = Add.call(serial_number: '000125', catalog_id: SOLARIS_ID)
      end

      assert_equal catalog_entries(:solaris), book.catalog_entry
    end

    def test_call_rejects_mixed_input
      error = assert_raises(LibraryError::ValidationFailed) do
        Add.call(serial_number: '000125', catalog_id: SOLARIS_ID, title: 'Solaris')
      end

      assert_equal({ catalog_id: ['cannot be combined with title or author'] }, error.details)
    end

    def test_call_rejects_malformed_catalog_id
      error = assert_raises(LibraryError::ValidationFailed) { Add.call(serial_number: '000125', catalog_id: 'abc') }

      assert_equal({ catalog_id: ['is not a valid catalog ID'] }, error.details)
    end

    def test_call_rejects_unknown_catalog_id
      assert_raises(LibraryError::CatalogEntryNotFound) do
        Add.call(serial_number: '000125', catalog_id: '00000000-0000-4000-8000-000000000000')
      end
    end

    def test_call_rejects_supplied_quantities
      error = assert_raises(LibraryError::ValidationFailed) do
        Add.call(serial_number: '000125', catalog_id: SOLARIS_ID, quantity: 5, available_quantity: 5)
      end

      assert_equal({ quantity: ['must not be supplied'], available_quantity: ['must not be supplied'] }, error.details)
    end

    def test_call_reports_every_invalid_field
      error = assert_raises(LibraryError::ValidationFailed) { Add.call(serial_number: '12', title: ' ') }

      expected = { title: ["can't be blank"], author: ["can't be blank"], serial_number: ['must be exactly 6 digits'] }

      assert_equal expected, error.details
    end

    def test_call_refuses_withdrawn_copy_serial
      assert_raises(LibraryError::ValidationFailed) { Add.call(serial_number: '000200', catalog_id: SOLARIS_ID) }
    end
  end
end

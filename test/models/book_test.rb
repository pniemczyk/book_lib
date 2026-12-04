# frozen_string_literal: true

require 'test_helper'

class BookTest < ActiveSupport::TestCase
  def new_book(serial_number)
    Book.new(catalog_entry: catalog_entries(:solaris), serial_number:)
  end

  def test_validation_requires_serial_number
    book = new_book(nil)

    assert_not book.valid?
    assert_equal ["can't be blank"], book.errors[:serial_number]
  end

  def test_validation_rejects_wrong_length_and_letters
    %w[12345 1234567 12345a].each do |serial|
      book = new_book(serial)

      assert_not book.valid?, serial
      assert_equal ['must be exactly 6 digits'], book.errors[:serial_number]
    end
  end

  def test_validation_rejects_taken_serial_including_withdrawn
    book = new_book('000200')

    assert_not book.valid?
    assert_equal ['has already been taken'], book.errors[:serial_number]
  end

  def test_validation_requires_catalog_entry
    book = Book.new(serial_number: '000777')

    assert_not book.valid?
    assert_equal ['must exist'], book.errors[:catalog_entry]
  end

  def test_serial_number_keeps_leading_zeros
    new_book('000042').save!

    assert_equal '000042', Book.find_by!(serial_number: '000042').serial_number
    assert_nil Book.find_by(serial_number: '42')
  end

  def test_active_excludes_withdrawn_copies
    assert_not_includes Book.active, books(:withdrawn)
    assert_includes Book.active, books(:solaris_first)
  end

  def test_delegates_entry_fields
    book = books(:solaris_first)

    assert_equal ['Solaris', 'Stanisław Lem'], [book.title, book.author]
    assert_equal catalog_entries(:solaris).catalog_id, book.catalog_id
  end

  def test_database_rejects_bad_serial_format
    assert_db_rejects(ActiveRecord::StatementInvalid) { books(:solaris_first).update_column(:serial_number, '12345') }
  end

  def test_database_rejects_duplicate_serial
    assert_db_rejects(ActiveRecord::RecordNotUnique) do
      Book.insert_all!([{ catalog_entry_id: catalog_entries(:solaris).id, serial_number: '000200' }])
    end
  end

  def test_database_rejects_book_without_entry
    assert_db_rejects(ActiveRecord::InvalidForeignKey) do
      Book.insert_all!([{ catalog_entry_id: 0, serial_number: '000777' }])
    end
  end
end

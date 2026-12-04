# frozen_string_literal: true

require 'test_helper'

class BorrowingTest < ActiveSupport::TestCase
  def test_current_borrowing_returns_open_loan
    assert_equal borrowings(:anna_solaris_first), books(:solaris_first).current_borrowing
    assert_not books(:solaris_first).available?
  end

  def test_current_borrowing_is_nil_after_return
    assert_nil books(:solaris_second).current_borrowing
    assert_predicate books(:solaris_second), :available?
  end

  def test_open_and_newest_first_scopes
    assert_equal [borrowings(:anna_solaris_first)], Borrowing.open.to_a
    assert_equal borrowings(:anna_solaris_first), Borrowing.newest_first.first
  end

  def test_database_rejects_second_open_loan
    assert_db_rejects(ActiveRecord::RecordNotUnique) { insert_loan(books(:solaris_first)) }
  end

  def test_database_rejects_second_open_loan_of_title_for_reader
    assert_db_rejects(ActiveRecord::RecordNotUnique) { insert_loan(books(:solaris_second), reader: readers(:anna)) }
  end

  def test_database_rejects_catalog_entry_other_than_the_copys
    assert_db_rejects(ActiveRecord::InvalidForeignKey) do
      insert_loan(books(:solaris_second), catalog_entry_id: catalog_entries(:lalka).id)
    end
  end

  def test_catalog_entry_defaults_to_the_copys
    loan = Borrowing.create!(book: books(:solaris_second), reader: readers(:jan), borrowed_at: Time.current,
                             due_at: 30.days.from_now)

    assert_equal catalog_entries(:solaris), loan.catalog_entry
  end

  def test_database_allows_new_loan_after_return
    assert_difference -> { Borrowing.count } do
      insert_loan(books(:solaris_second))
    end
  end

  def test_database_rejects_due_not_after_borrowed
    assert_db_rejects(ActiveRecord::StatementInvalid) { insert_loan(books(:solaris_second), due_at: 1.day.ago) }
  end

  def test_database_rejects_return_before_borrow
    assert_db_rejects(ActiveRecord::StatementInvalid) do
      borrowings(:anna_solaris_first).update_column(:returned_at, 28.days.ago)
    end
  end

  def test_due_on_uses_library_time_zone
    loan = Borrowing.new(due_at: Time.utc(2026, 12, 5, 23, 30))

    with_library_time_zone('Europe/Warsaw') { assert_equal Date.new(2026, 12, 6), loan.due_on }
    assert_equal Date.new(2026, 12, 5), loan.due_on
  end

  private

  def insert_loan(book, due_at: 30.days.from_now, reader: readers(:jan), catalog_entry_id: book.catalog_entry_id)
    Borrowing.insert_all!([{ book_id: book.id, catalog_entry_id:, reader_id: reader.id, borrowed_at: Time.current,
                             due_at: }])
  end
end

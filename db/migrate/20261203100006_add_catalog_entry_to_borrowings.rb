# frozen_string_literal: true

# One open loan per reader per catalogue entry (D-25). The loan copies its copy's catalogue entry so
# a partial unique index can express the rule; the composite foreign key keeps the copy truthful.
class AddCatalogEntryToBorrowings < ActiveRecord::Migration[8.1]
  FOREIGN_KEY = 'fk_borrowings_book_and_catalog_entry'
  INDEX = 'index_borrowings_one_open_per_reader_and_entry'

  def up
    add_reference :borrowings, :catalog_entry, index: false
    execute(<<~SQL.squish)
      UPDATE borrowings SET catalog_entry_id = books.catalog_entry_id
      FROM books WHERE books.id = borrowings.book_id
    SQL
    refuse_existing_violations
    change_column_null :borrowings, :catalog_entry_id, false

    add_index :books, %i[id catalog_entry_id], unique: true
    add_foreign_key :borrowings, :books, column: %i[book_id catalog_entry_id], primary_key: %i[id catalog_entry_id],
                                         on_delete: :restrict, name: FOREIGN_KEY
    add_index :borrowings, %i[reader_id catalog_entry_id], unique: true, where: 'returned_at IS NULL', name: INDEX
  end

  def down
    remove_index :borrowings, name: INDEX
    remove_foreign_key :borrowings, name: FOREIGN_KEY
    remove_index :books, %i[id catalog_entry_id]
    remove_reference :borrowings, :catalog_entry, index: false
  end

  private

  def refuse_existing_violations
    violations = select_rows(<<~SQL.squish)
      SELECT readers.card_number, catalog_entries.title
      FROM borrowings
      JOIN readers ON readers.id = borrowings.reader_id
      JOIN catalog_entries ON catalog_entries.id = borrowings.catalog_entry_id
      WHERE borrowings.returned_at IS NULL
      GROUP BY readers.card_number, catalog_entries.id, catalog_entries.title
      HAVING COUNT(*) > 1
    SQL
    return if violations.empty?

    listed = violations.map { |card_number, title| "reader #{card_number} — #{title}" }.join('; ')
    raise "Readers hold more than one copy of a title; return the extra copies, then migrate again: #{listed}"
  end
end

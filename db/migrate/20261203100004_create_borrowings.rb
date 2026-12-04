# frozen_string_literal: true

class CreateBorrowings < ActiveRecord::Migration[8.1]
  def change
    create_table :borrowings do |t|
      # The partial unique index below covers lookups by book_id, so no plain index on it.
      t.references :book, null: false, index: false, foreign_key: { on_delete: :restrict }
      t.references :reader, null: false, foreign_key: { on_delete: :restrict }
      t.datetime :borrowed_at, null: false
      t.datetime :due_at, null: false
      t.datetime :returned_at
      t.datetime :pre_due_reminder_sent_at
      t.datetime :due_reminder_sent_at
      t.timestamps

      # At most one open loan per book (NFR-1); the backstop behind the row lock.
      t.index :book_id, unique: true, where: 'returned_at IS NULL', name: 'index_borrowings_one_open_per_book'
      t.index %i[book_id borrowed_at]
      t.index :due_at, where: 'returned_at IS NULL', name: 'index_borrowings_open_on_due_at'

      t.check_constraint 'due_at > borrowed_at', name: 'borrowings_due_after_borrowed'
      t.check_constraint 'returned_at IS NULL OR returned_at >= borrowed_at', name: 'borrowings_returned_after_borrowed'
    end
  end
end

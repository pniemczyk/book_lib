# frozen_string_literal: true

class CreateBooks < ActiveRecord::Migration[8.1]
  def change
    create_table :books do |t|
      t.references :catalog_entry, null: false, foreign_key: { on_delete: :restrict }
      # Unique across deleted rows too: a withdrawn copy keeps its serial (D-08).
      t.string :serial_number, null: false, index: { unique: true }
      t.datetime :deleted_at
      t.timestamps

      t.check_constraint "serial_number ~ '^[0-9]{6}$'", name: 'books_serial_number_format'
    end
  end
end

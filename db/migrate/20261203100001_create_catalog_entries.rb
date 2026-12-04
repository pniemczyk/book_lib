# frozen_string_literal: true

class CreateCatalogEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_entries do |t|
      t.uuid :catalog_id, null: false, default: -> { 'gen_random_uuid()' }, index: { unique: true }
      t.string :title, null: false
      t.string :author, null: false
      t.timestamps

      t.check_constraint "btrim(title) <> ''", name: 'catalog_entries_title_not_blank'
      t.check_constraint "btrim(author) <> ''", name: 'catalog_entries_author_not_blank'
    end
  end
end

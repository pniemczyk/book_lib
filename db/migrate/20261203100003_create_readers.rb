# frozen_string_literal: true

class CreateReaders < ActiveRecord::Migration[8.1]
  def change
    create_table :readers do |t|
      t.string :card_number, null: false, index: { unique: true }
      t.string :name, null: false
      t.string :email, null: false, index: { unique: true }
      t.timestamps

      t.check_constraint "card_number ~ '^[0-9]{6}$'", name: 'readers_card_number_format'
      t.check_constraint "btrim(name) <> ''", name: 'readers_name_not_blank'
    end
  end
end

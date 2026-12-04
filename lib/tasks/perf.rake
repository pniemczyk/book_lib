# frozen_string_literal: true

namespace :perf do
  desc 'Development only: add 10,000 copies under one catalogue entry for the NFR-7 timing check'
  task load_books: :environment do
    abort 'perf:load_books runs in development only' unless Rails.env.development?

    entry = CatalogEntry.create!(title: 'Load test', author: 'perf:load_books')
    now = Time.current
    rows = (900_000...910_000).map do |serial|
      { catalog_entry_id: entry.id, serial_number: serial.to_s, created_at: now, updated_at: now }
    end
    Book.insert_all!(rows)
    puts "Added #{rows.size} copies; remove them with `docker compose down -v`."
  end
end

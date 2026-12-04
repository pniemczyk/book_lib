# frozen_string_literal: true

class CatalogEntry < ApplicationRecord
  CATALOG_ID_FORMAT = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

  has_many :books, dependent: :restrict_with_exception

  validates :title, :author, presence: true

  # Stock per entry in one grouped query (docs/03 "Derived state"). Both filters sit in the join
  # conditions so entries with no active copies survive with zero counts; the partial unique index
  # allows at most one open loan per copy, so COUNT(borrowings.id) counts copies on loan.
  scope :with_stock, lambda {
    joins(<<~SQL.squish)
      LEFT JOIN books ON books.catalog_entry_id = catalog_entries.id AND books.deleted_at IS NULL
      LEFT JOIN borrowings ON borrowings.book_id = books.id AND borrowings.returned_at IS NULL
    SQL
      .group(:id)
      .select('catalog_entries.*', 'COUNT(books.id) AS quantity',
              'COUNT(books.id) - COUNT(borrowings.id) AS available_quantity')
      .order(:title, :catalog_id)
  }

  # Finds an entry by its public ID; a malformed ID finds nothing instead of raising a database error.
  def self.lookup(catalog_id)
    find_by(catalog_id:) if CATALOG_ID_FORMAT.match?(catalog_id.to_s)
  end

  def to_param = catalog_id
end

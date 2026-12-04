# frozen_string_literal: true

class CatalogEntrySerializer
  # @example List item (entry loaded through CatalogEntry.with_stock)
  #   CatalogEntrySerializer.call(entry) # => { catalog_id:, title:, author:, quantity: 2, available_quantity: 1 }
  # @example Detail, with counts derived from the same snapshot as the copies
  #   CatalogEntrySerializer.call(entry, copies: books) # => { ..., copies: [{ serial_number:, available: }] }
  #
  # @param entry [CatalogEntry]
  # @param copies [Array<Book>, nil] active copies with current_borrowing loaded
  # @return [Hash]
  def self.call(entry, copies: nil)
    return summary(entry, entry.quantity, entry.available_quantity) unless copies

    summary(entry, copies.size, copies.count(&:available?))
      .merge(copies: copies.map { { serial_number: it.serial_number, available: it.available? } })
  end

  def self.summary(entry, quantity, available_quantity)
    { catalog_id: entry.catalog_id, title: entry.title, author: entry.author, quantity:, available_quantity: }
  end
  private_class_method :summary
end

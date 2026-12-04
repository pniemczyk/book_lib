# frozen_string_literal: true

class CatalogEntriesController < ApiController
  def index
    render json: { catalog_entries: CatalogEntry.with_stock.map { CatalogEntrySerializer.call(it) } }
  end

  def show
    entry = CatalogEntry.lookup(params[:catalog_id]) || raise(LibraryError::CatalogEntryNotFound)
    copies = entry.books.active.includes(:current_borrowing).order(:serial_number).to_a

    render json: CatalogEntrySerializer.call(entry, copies:)
  end
end

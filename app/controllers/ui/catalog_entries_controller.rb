# frozen_string_literal: true

module Ui
  class CatalogEntriesController < BaseController
    def index
      @entries = CatalogEntry.with_stock.to_a
    end

    def show
      @entry = CatalogEntry.lookup(params[:catalog_id]) || raise(LibraryError::CatalogEntryNotFound)
      @copies = @entry.books.active.includes(current_borrowing: :reader).order(:serial_number).to_a
      @errors = {}
    end
  end
end

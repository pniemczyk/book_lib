# frozen_string_literal: true

module Ui
  # Staff interface: HTML over the same models and services as the API (D-22). CSRF protection is on.
  # Typed errors become a "Not found" page, inline field errors (422) or a banner (409), never JSON.
  class BaseController < ApplicationController
    layout 'ui'

    rescue_from LibraryError::BookNotFound, LibraryError::CatalogEntryNotFound, LibraryError::ReaderNotFound,
                with: :not_found

    def not_found
      render 'ui/errors/not_found', status: :not_found
    end
  end
end

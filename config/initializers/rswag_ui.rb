# frozen_string_literal: true

if defined?(Rswag::Ui)
  Rswag::Ui.configure do |c|
    c.openapi_endpoint '/api-docs/v1/swagger.yaml', 'book_lib API v1'
  end
end

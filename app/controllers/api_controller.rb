# frozen_string_literal: true

class ApiController < ActionController::API
  include Api::ErrorHandling

  # Request bodies are flat JSON objects (docs/04), so no root-key wrapping.
  wrap_parameters false
end

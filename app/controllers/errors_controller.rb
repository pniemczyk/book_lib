# frozen_string_literal: true

class ErrorsController < ApiController
  def not_found
    render_error(code: 'not_found', message: 'Not found', status: :not_found)
  end
end

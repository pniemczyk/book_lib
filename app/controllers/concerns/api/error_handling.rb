# frozen_string_literal: true

module Api
  # Maps every failure to the { error: { code, message, details } } envelope (docs/04).
  # rescue_from handlers are searched last-declared first, so the most general one comes first.
  module ErrorHandling
    extend ActiveSupport::Concern

    included do
      rescue_from StandardError do |error|
        Rails.logger.error(([error.full_message(highlight: false)] + Array(error.backtrace)).join("\n"))
        render_error(code: 'internal_error', message: 'Internal server error', status: :internal_server_error)
      end

      rescue_from ActionDispatch::Http::Parameters::ParseError do
        render_error(code: 'bad_request', message: 'Request body is not valid JSON', status: :bad_request)
      end

      rescue_from ActiveRecord::RecordInvalid do |error|
        render_library_error(LibraryError::ValidationFailed.from(error.record))
      end

      rescue_from LibraryError, with: :render_library_error
    end

    private

    def render_library_error(error)
      render_error(code: error.code, message: error.message, status: error.status, details: error.details)
    end

    def render_error(code:, message:, status:, details: {})
      render json: { error: { code:, message:, details: } }, status:
    end
  end
end

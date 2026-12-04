# frozen_string_literal: true

require 'test_helper'

# The hand-written OpenAPI file (D-27) must stay in step with the application.
class ApiDocsTest < ActionDispatch::IntegrationTest
  API_CONTROLLERS = %w[books readers catalog_entries rails/health].freeze
  # Codes raised outside LibraryError: unparseable JSON, unknown route, unexpected failure (docs/04).
  OTHER_CODES = %w[bad_request not_found internal_error].freeze
  VERBS = %w[get post put patch delete].freeze

  def test_openapi_file_is_served
    get '/api-docs/v1/swagger.yaml'

    assert_response :ok
    assert_equal '3.0.3', YAML.safe_load(response.body)['openapi']
  end

  def test_swagger_ui_is_served
    get '/api-docs'
    follow_redirect!

    assert_response :ok
    assert_includes response.body, 'swagger-ui'
    assert_includes response.body, '/api-docs/v1/swagger.yaml'
  end

  def test_every_api_route_is_documented_and_nothing_else
    documented = spec['paths'].flat_map { |path, item| item.slice(*VERBS).keys.map { "#{it.upcase} #{path}" } }

    assert_equal api_routes.sort, documented.sort
  end

  def test_every_reference_resolves
    references = nodes(spec).filter_map { it['$ref'] }.uniq

    assert_operator references.size, :>, 10
    references.each do |reference|
      assert spec.dig(*reference.delete_prefix('#/').split('/')), "#{reference} is not defined"
    end
  end

  def test_every_documented_error_code_exists
    documented = nodes(spec).filter_map { it['error'].is_a?(Hash) && it.dig('error', 'code') }.grep(String).uniq
    known = LibraryError.subclasses.map { it::CODE } + OTHER_CODES

    assert_empty documented - known
    assert_empty LibraryError.subclasses.map { it::CODE } - documented, 'a LibraryError code is not documented'
  end

  private

  def spec = @spec ||= YAML.safe_load_file(Rails.root.join('swagger/v1/swagger.yaml'))

  # "GET /books/{serial_number}" for every route of the JSON API controllers.
  def api_routes
    Rails.application.routes.routes.filter_map do |route|
      next unless API_CONTROLLERS.include?(route.defaults[:controller])

      "#{route.verb} #{route.path.spec.to_s.delete_suffix('(.:format)').gsub(/:(\w+)/, '{\1}')}"
    end
  end

  # Every hash anywhere in the document.
  def nodes(value)
    case value
    when Hash then [value] + value.values.flat_map { nodes(it) }
    when Array then value.flat_map { nodes(it) }
    else []
    end
  end
end

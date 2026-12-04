# frozen_string_literal: true

require 'test_helper'

module Ui
  class InterfaceTest < ActionDispatch::IntegrationTest
    SCREENS = ['/ui', '/ui/catalog_entries/7831c745-3302-4430-af2b-6e32accb1ad2', '/ui/books/000123',
               '/ui/books/000124', '/ui/books', '/ui/readers', '/ui/books/new', '/ui/books/new?mode=existing'].freeze

    def test_root_redirects_to_interface
      get '/'

      assert_redirected_to '/ui'
    end

    def test_json_api_is_unchanged
      get '/books'

      assert_equal 'application/json', response.media_type
    end

    def test_unknown_interface_path_shows_not_found_page
      get '/ui/nope'

      assert_response :not_found
      assert_select 'h1', text: 'Not found'
    end

    def test_post_without_csrf_token_is_rejected
      ActionController::Base.allow_forgery_protection = true

      assert_no_difference -> { Reader.count } do
        post '/ui/readers', params: { card_number: '100050', name: 'Ewa Lis', email: 'ewa@example.com' }
      end
      assert_response :unprocessable_content
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    def test_screens_meet_automatable_accessibility_rules
      SCREENS.each do |path|
        get path

        assert_response :ok, path
        assert_select 'h1', { count: 1 }, path
        assert_select 'th:not([scope])', { count: 0 }, path
        assert_select 'a[href="#main"]', { text: 'Skip to main content' }, path
        css_select('input:not([type=hidden]):not([type=submit]), select').each do |input|
          assert_select "label[for=#{input['id']}]", { count: 1 }, "#{path}: label for #{input['id']}"
        end
      end
    end

    def test_navigation_links_to_api_docs
      get '/ui'

      assert_select 'nav[aria-label=Main] a[href="/api-docs"][data-turbo=false]', text: 'API docs'
    end

    def test_navigation_marks_current_section
      { '/ui' => 'Catalogue', '/ui/books/000123' => 'Copies', '/ui/readers' => 'Readers',
        '/ui/books/new' => 'Catalogue' }.each do |path, section|
        get path

        assert_select 'nav[aria-label=Main] a[aria-current=page]', { text: section }, path
      end
    end
  end
end

# frozen_string_literal: true

require 'test_helper'

module Ui
  # The reader lookup on the copy screen (docs/09, D-24). These requests are also its no-JavaScript path.
  class ReaderLookupTest < ActionDispatch::IntegrationTest
    def test_match_by_name_offers_selection_link
      lookup 'kowal'

      assert_response :ok
      assert_select 'turbo-frame#reader-lookup li', 1
      assert_select 'turbo-frame#reader-lookup li', text: /Anna Kowalska\s+· anna@example.com · 100001/
      assert_select 'li a[href="/ui/books/000124?card_number=100001"][data-turbo-frame=_top]',
                    text: /Select\s+Anna Kowalska, card 100001/
    end

    def test_match_by_email_ignores_case_and_surrounding_spaces
      lookup '  JAN@example '

      assert_select 'turbo-frame#reader-lookup li', 1
      assert_select 'li a[href="/ui/books/000124?card_number=100002"]'
    end

    def test_several_matches_are_ordered_by_name
      lookup 'example.com'

      assert_equal ['Anna Kowalska', 'Jan Nowak'], css_select('li span.font-medium').map(&:text)
      assert_select 'turbo-frame#reader-lookup p', 0
    end

    def test_short_query_asks_for_more_characters
      ['', 'a', ' a '].each do |query|
        lookup query

        assert_response :ok
        assert_select 'turbo-frame#reader-lookup p', text: 'Type at least 2 characters.'
        assert_select 'turbo-frame#reader-lookup li', 0
      end
    end

    def test_no_match_links_to_readers
      lookup 'zzz<b>'

      assert_select 'turbo-frame#reader-lookup p',
                    text: /No reader matches “zzz<b>”\. Check the spelling or\s+add the reader\./
      assert_select 'turbo-frame#reader-lookup a[href="/ui/readers"][data-turbo-frame=_top]', text: 'add the reader'
    end

    def test_more_matches_than_the_limit_shows_first_eight
      9.times do |index|
        Reader.create!(card_number: format('%06d', 300_000 + index), name: "Reader #{index}",
                       email: "bulk#{index}@example.org")
      end

      lookup 'bulk'

      assert_equal (0..7).map { "Reader #{it}" }, css_select('li span.font-medium').map(&:text)
      assert_select 'turbo-frame#reader-lookup p', text: 'Showing the first 8. Keep typing to narrow the list.'
    end

    def test_unknown_or_withdrawn_copy_shows_not_found_page
      %w[999999 000200].each do |serial|
        lookup 'anna', serial_number: serial

        assert_response :not_found
        assert_select 'h1', text: 'Not found'
      end
    end

    def test_page_links_back_to_the_copy
      lookup 'anna'

      assert_select 'a[href="/ui/books/000124"]', text: 'Back to copy 000124'
    end

    private

    def lookup(query, serial_number: '000124')
      get '/ui/readers/lookup', params: { q: query, serial_number: }
    end
  end
end

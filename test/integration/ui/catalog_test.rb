# frozen_string_literal: true

require 'test_helper'

module Ui
  class CatalogTest < ActionDispatch::IntegrationTest
    SOLARIS = '/ui/catalog_entries/7831c745-3302-4430-af2b-6e32accb1ad2'

    def test_index_lists_entries_with_counts_and_total
      get '/ui'

      assert_response :ok
      assert_select 'h1', text: 'Catalogue'
      assert_select 'a[href=?]', '/ui/books/new', text: 'Add a book'
      assert_select 'tbody tr', 2
      assert_select 'tbody tr:first-child td', text: '0', count: 2 # Lalka has no active copies
      assert_select 'p', text: /2 titles · 2 copies · 1 available\z/
    end

    def test_index_empty_state
      Borrowing.delete_all
      Book.delete_all
      CatalogEntry.delete_all

      get '/ui'

      assert_select 'p', text: 'No books yet'
    end

    def test_entry_shows_copies_with_status
      get SOLARIS

      assert_response :ok
      assert_select 'h1', text: 'Solaris'
      assert_select 'nav[aria-label=Breadcrumb] a[href="/ui"]', text: 'Catalogue'
      assert_select 'tbody tr', 2
      assert_select 'tbody tr:first-child', text: /000123.*Due in 3 days.*Anna Kowalska/m
      assert_select 'tbody tr:last-child span', text: 'Available'
    end

    def test_entry_without_copies
      get "/ui/catalog_entries/#{catalog_entries(:lalka).catalog_id}"

      assert_select 'p', text: 'No copies. Add one below.'
    end

    def test_add_copy_from_entry
      post '/ui/books',
           params: { origin: 'entry', catalog_id: catalog_entries(:solaris).catalog_id, serial_number: '000125' }

      assert_redirected_to '/ui/books/000125'
      assert_response :see_other
      follow_redirect!

      assert_select '[role=status]', text: 'Copy 000125 added.'
    end

    def test_add_copy_with_taken_serial_rerenders_entry
      post '/ui/books',
           params: { origin: 'entry', catalog_id: catalog_entries(:solaris).catalog_id, serial_number: '000200' }

      assert_response :unprocessable_content
      assert_select 'h1', text: 'Solaris'
      assert_select '#serial_number[value="000200"][autofocus][aria-invalid=true]'
      assert_select '#serial_number-error', text: 'This serial number is already in use (withdrawn copies keep theirs).'
    end

    def test_unknown_entry_shows_not_found_page
      get '/ui/catalog_entries/00000000-0000-4000-8000-000000000000'

      assert_response :not_found
      assert_select 'h1', text: 'Not found'
      assert_select 'a[href="/ui"]', text: 'Back to the catalogue'
    end
  end
end

# frozen_string_literal: true

require 'test_helper'

module Ui
  class AddBookTest < ActionDispatch::IntegrationTest
    def test_new_title_mode_by_default
      get '/ui/books/new'

      assert_response :ok
      assert_select 'form', 1
      assert_select 'input#mode_new_title[type=radio][checked]'
      %w[serial_number title author copy_serial_number catalog_id].each { assert_select "label[for=#{it}]" }
    end

    def test_existing_mode_preselects_entry
      solaris = catalog_entries(:solaris).catalog_id
      get '/ui/books/new', params: { mode: 'existing', catalog_id: solaris }

      assert_select 'input#mode_existing[type=radio][checked]'
      assert_select 'p', text: 'Options read "Title — Author". Pre-selected when opened from a catalogue entry.'
      assert_select 'select#catalog_id option[selected][value=?]', solaris, text: 'Solaris — Stanisław Lem'
    end

    def test_create_new_title_opens_copy
      post '/ui/books', params: { mode: 'new_title', serial_number: '000300', title: 'Lalka', author: 'Bolesław Prus' }

      assert_redirected_to '/ui/books/000300'
      assert_response :see_other
      follow_redirect!

      assert_select '[role=status]', text: 'Copy 000300 added.'
      assert_select 'h1', text: 'Copy 000300'
    end

    def test_create_with_invalid_fields_keeps_values
      post '/ui/books', params: { mode: 'new_title', serial_number: '42', title: 'Lalka', author: '' }

      assert_response :unprocessable_content
      assert_select '#serial_number-error', text: 'Must be exactly 6 digits.'
      assert_select '#serial_number[autofocus]'
      assert_select '#author-error', text: "Can't be blank."
      assert_select '#title[value=Lalka]'
    end

    def test_create_with_taken_serial
      post '/ui/books', params: { mode: 'new_title', serial_number: '000123', title: 'Lalka', author: 'Prus' }

      assert_select '#serial_number-error', text: 'This serial number is already in use (withdrawn copies keep theirs).'
    end

    def test_create_copy_without_choosing_title
      post '/ui/books', params: { mode: 'existing', copy_serial_number: '000300', catalog_id: '' }

      assert_response :unprocessable_content
      assert_select '#catalog_id-error', text: 'Choose a title.'
      assert_select '#catalog_id[autofocus]'
    end

    def test_create_copy_of_existing_title
      post '/ui/books',
           params: { mode: 'existing', copy_serial_number: '000300', catalog_id: catalog_entries(:lalka).catalog_id }

      assert_redirected_to '/ui/books/000300'
      assert_equal catalog_entries(:lalka), Book.find_by!(serial_number: '000300').catalog_entry
    end

    def test_create_copy_with_taken_serial_marks_its_own_panel
      post '/ui/books',
           params: { mode: 'existing', copy_serial_number: '000123', catalog_id: catalog_entries(:lalka).catalog_id }

      assert_response :unprocessable_content
      assert_select '#copy_serial_number[value="000123"][autofocus]'
      assert_select '#copy_serial_number-error',
                    text: 'This serial number is already in use (withdrawn copies keep theirs).'
      assert_select '#serial_number-error', 0
    end
  end
end

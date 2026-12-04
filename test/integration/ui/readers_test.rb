# frozen_string_literal: true

require 'test_helper'

module Ui
  class ReadersTest < ActionDispatch::IntegrationTest
    def test_index_lists_readers_and_form
      get '/ui/readers'

      assert_response :ok
      assert_select 'tbody tr', 2
      assert_select 'tbody tr:first-child', text: /100001.*Anna Kowalska.*anna@example.com/m
      assert_select 'h2', text: 'Add a reader'
      assert_select 'tbody tr:first-child a[href="/ui/readers/100001"]', text: 'Anna Kowalska'
    end

    def test_show_lists_current_loans_with_return
      get '/ui/readers/100001'

      assert_response :ok
      assert_select 'h1', text: 'Anna Kowalska'
      assert_select 'h1 + p', text: /100001 · anna@example.com/
      assert_select 'tbody tr', 1
      assert_select 'tbody tr', text: /Solaris.*000123.*Due in 3 days/m
    end

    def test_show_links_each_loan_and_offers_return
      get '/ui/readers/100001'

      assert_select 'tbody a[href="/ui/books/000123"]'
      assert_select "tbody a[href='/ui/catalog_entries/#{catalog_entries(:solaris).catalog_id}']", text: 'Solaris'
      assert_select 'form[action="/ui/readers/100001/return"] input[name=serial_number][value="000123"]'
      assert_select 'form[action="/ui/readers/100001/return"] button', text: /Return/
    end

    def test_show_without_loans_and_without_past_loans
      get '/ui/readers/100002' # Jan's only loan was returned

      assert_response :ok
      assert_select 'p', text: 'No copies on loan.'
      assert_select 'table', 0
    end

    def test_show_orders_loans_by_due_date_with_constant_queries
      get '/ui/readers/100001'
      baseline = count_queries { get '/ui/readers/100001' }
      3.times { |index| lend_new_title(format('%06d', 300 + index), due_in: index.days) }

      loaded = count_queries { get '/ui/readers/100001' }

      assert_equal baseline, loaded
      assert_equal %w[000300 000301 000302 000123], css_select('tbody td:nth-child(2)').map { it.text.strip }.to_a
      assert_select 'tbody tr:first-child span', text: 'Due today'
    end

    def test_show_unknown_or_malformed_reader
      %w[100009 abc].each do |card|
        get "/ui/readers/#{card}"

        assert_response :not_found
        assert_select 'h1', text: 'Not found'
      end
    end

    def test_return_from_reader_screen
      post '/ui/readers/100001/return', params: { serial_number: '000123' }

      assert_redirected_to '/ui/readers/100001'
      assert_response :see_other
      follow_redirect!

      assert_select '[role=status]', text: 'Copy 000123 returned by Anna Kowalska.'
      assert_select 'p', text: 'No copies on loan.'
    end

    def test_stale_return_shows_conflict_and_current_loans
      Borrowings::Return.call(serial_number: '000123')
      Borrowings::Borrow.call(serial_number: '000123', card_number: '100002') # re-lent to Jan meanwhile

      post '/ui/readers/100001/return', params: { serial_number: '000123' }

      assert_response :conflict
      assert_select '[role=alert]', text: 'This copy has already been returned.'
      assert_select 'p', text: 'No copies on loan.'
      assert_nil books(:solaris_first).current_borrowing.returned_at
    end

    def test_return_of_copy_not_on_loan_or_withdrawn_shows_conflict
      %w[000124 000200].each do |serial|
        post '/ui/readers/100001/return', params: { serial_number: serial }

        assert_response :conflict
        assert_select 'tbody tr', 1
      end
    end

    def test_return_for_unknown_reader
      post '/ui/readers/100009/return', params: { serial_number: '000123' }

      assert_response :not_found
      assert_nil borrowings(:anna_solaris_first).reload.returned_at
    end

    def test_create_reader
      post '/ui/readers', params: { card_number: '100009', name: 'Ewa Lis', email: 'Ewa.Lis@Example.com' }

      assert_redirected_to '/ui/readers'
      assert_response :see_other
      follow_redirect!

      assert_select '[role=status]', text: 'Reader Ewa Lis (100009) added.'
      assert_select 'td', text: 'ewa.lis@example.com'
    end

    def test_create_with_errors_keeps_values
      post '/ui/readers', params: { card_number: '10004', name: 'Piotr Zieliński', email: 'Anna@Example.com' }

      assert_response :unprocessable_content
      assert_select '#card_number-error', text: 'Must be exactly 6 digits.'
      assert_select '#card_number[autofocus]'
      assert_select '#email-error', text: 'Already registered to another reader.'
      assert_select '#name[value=?]', 'Piotr Zieliński'
    end

    private

    def lend_new_title(serial, due_in:)
      book = CatalogEntry.create!(title: "Title #{serial}", author: 'Test').books.create!(serial_number: serial)
      Borrowing.create!(book:, reader: readers(:anna), borrowed_at: 29.days.ago, due_at: Time.current + due_in)
    end
  end
end

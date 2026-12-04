# frozen_string_literal: true

require 'test_helper'

module Ui
  class CopiesTest < ActionDispatch::IntegrationTest
    def test_index_lists_copies_with_status_and_total
      get '/ui/books'

      assert_response :ok
      assert_select 'h1', text: 'All copies'
      assert_select 'tbody tr', 2
      assert_select 'tbody tr:first-child', text: /000123.*Solaris.*Due in 3 days.*Anna Kowalska/m
      assert_select 'p', text: /2 copies · 1 available · 1 on loan/
    end

    def test_copy_on_loan_offers_return
      get '/ui/books/000123'

      assert_select 'h1', text: 'Copy 000123'
      assert_select 'span', text: 'Due in 3 days'
      assert_select 'section[aria-label="Current loan"]', text: /Anna Kowalska.*100001/m
      assert_select 'form[action="/ui/books/000123/return"] button', text: 'Return'
    end

    def test_copy_on_loan_explains_why_withdrawal_is_disabled
      get '/ui/books/000123'

      assert_select 'button[disabled]', text: 'Withdraw copy'
      assert_select '#withdraw-note', text: 'Return this copy before withdrawing it.'
      assert_select 'tbody td', text: 'Not yet returned'
    end

    def test_available_copy_offers_borrow_form_and_history
      get '/ui/books/000124'

      assert_select 'span', text: 'Available'
      assert_select 'label[for=card_number]', text: "Reader's card number"
      assert_select '#card_number-hint', text: /Due date will be .+ \(30 days\)\./
      assert_select 'form[data-turbo-confirm] button', text: 'Withdraw copy'
      assert_select 'tbody tr', 1
    end

    def test_available_copy_offers_reader_lookup
      get '/ui/books/000124'

      assert_select 'form[action="/ui/readers/lookup"][method=get][data-controller=autosubmit]' \
                    '[data-turbo-frame=reader-lookup]' do
        assert_select 'input[type=hidden][name=serial_number][value="000124"]'
        assert_select 'label[for=q]', text: 'Find reader by name or email'
        assert_select 'input#q[data-action="input->autosubmit#submit"]'
      end
      assert_select '[aria-live=polite] turbo-frame#reader-lookup'
      assert_select '#selected-reader', 0
    end

    def test_selected_reader_is_identified_in_lend_form
      get '/ui/books/000124', params: { card_number: '100002' }

      assert_select '#card_number[value="100002"]'
      assert_select '#selected-reader', text: /Lending to\s+Jan Nowak\s+· jan@example.com/
      assert_select '#selected-reader a[href="/ui/readers/100002"]'
      assert_select 'input[type=submit][value=Borrow][autofocus]'
    end

    def test_unknown_or_malformed_card_number_param_identifies_nobody
      %w[100009 12345 abc].each do |card|
        get '/ui/books/000124', params: { card_number: card }

        assert_response :ok
        assert_select '#selected-reader', 0
        assert_select '#card_number-error', 0
      end
    end

    def test_copy_never_borrowed
      Borrowing.where(book: books(:solaris_second)).delete_all

      get '/ui/books/000124'

      assert_select 'p', text: 'This copy has not been borrowed yet.'
    end

    def test_borrow_redirects_with_confirmation
      freeze_time do
        post '/ui/books/000124/borrow', params: { card_number: '100002' }

        assert_redirected_to '/ui/books/000124'
        assert_response :see_other
        follow_redirect!

        due = 30.days.from_now.to_date.to_fs(:library)

        assert_select '[role=status]', text: "Copy 000124 lent to Jan Nowak. Due #{due}."
        assert_select 'span', text: 'On loan'
      end
    end

    def test_borrow_without_card_number
      post '/ui/books/000124/borrow', params: { card_number: '' }

      assert_response :unprocessable_content
      assert_select '#card_number[autofocus][aria-describedby~=card_number-error]'
      assert_select '#card_number-error', text: "Can't be blank."
    end

    def test_borrow_with_malformed_card_number
      post '/ui/books/000124/borrow', params: { card_number: '12345' }

      assert_response :unprocessable_content
      assert_select '#card_number[value="12345"]'
      assert_select '#card_number-error', text: 'Must be exactly 6 digits.'
    end

    def test_borrow_with_unknown_card_number_links_to_readers
      post '/ui/books/000124/borrow', params: { card_number: '100009' }

      assert_response :unprocessable_content
      assert_select '#card_number-error', text: 'No reader with card number 100009. Check the number or add the reader.'
      assert_select '#card_number-error a[href="/ui/readers"]'
      assert_select '#card_number[value="100009"]'
    end

    def test_stale_borrow_shows_conflict_and_current_state
      post '/ui/books/000123/borrow', params: { card_number: '100002' }

      assert_response :conflict
      assert_select '[role=alert]', text: 'This copy was just lent to someone else.'
      assert_select 'section[aria-label="Current loan"]', text: /Anna Kowalska/
    end

    def test_borrow_second_copy_of_title_shows_conflict
      post '/ui/books/000124/borrow', params: { card_number: '100001' }

      assert_response :conflict
      assert_select '[role=alert]', text: 'This reader already has a copy of this title on loan.'
      assert_select '#card_number[value="100001"]'
    end

    def test_return_redirects_with_confirmation
      post '/ui/books/000123/return'

      assert_redirected_to '/ui/books/000123'
      follow_redirect!

      assert_select '[role=status]', text: 'Copy 000123 returned by Anna Kowalska.'
      assert_select 'span', text: 'Available'
    end

    def test_stale_return_shows_conflict
      post '/ui/books/000124/return'

      assert_response :conflict
      assert_select '[role=alert]', text: 'This copy has already been returned.'
    end

    def test_withdraw_redirects_to_entry
      delete '/ui/books/000124'

      assert_redirected_to "/ui/catalog_entries/#{catalog_entries(:solaris).catalog_id}"
      follow_redirect!

      assert_select '[role=status]', text: 'Copy 000124 withdrawn. Its history is kept.'
      assert_select 'tbody tr', 1
    end

    def test_withdraw_on_loan_shows_conflict
      delete '/ui/books/000123'

      assert_response :conflict
      assert_select '[role=alert]', text: 'Return this copy before withdrawing it.'
      assert_nil books(:solaris_first).reload.deleted_at
    end

    def test_unknown_or_withdrawn_copy_shows_not_found_page
      %w[999999 000200].each do |serial|
        get "/ui/books/#{serial}"

        assert_response :not_found
        assert_select 'h1', text: 'Not found'
      end
    end
  end
end

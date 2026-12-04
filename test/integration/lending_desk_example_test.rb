# frozen_string_literal: true

require 'test_helper'

# The two-copy example at the lending desk in docs/01, walked through the API.
class LendingDeskExampleTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  SOLARIS_ID = '7831c745-3302-4430-af2b-6e32accb1ad2'

  def test_counts_and_histories_follow_each_event
    assert_equal [2, 1], counts # Anna has 000123, 000124 is on the shelf

    post_json '/books/000124/borrow', card_number: '100002'

    assert_equal [2, 0], counts # Jan borrows the second copy

    post '/books/000123/return'

    assert_equal [2, 1], counts # Anna returns the first copy

    delete '/books/000123'

    assert_equal [1, 0], counts # staff withdraw the returned copy

    get '/books/000124'

    assert_equal(%w[100002 100002], response.parsed_body['borrowings'].map { it['reader']['card_number'] })
    assert_equal(['100001'], Borrowing.where(book: books(:solaris_first)).map { it.reader.card_number })
  end

  def test_reminder_goes_to_the_reader_who_still_holds_a_copy
    post_json '/books/000124/borrow', card_number: '100002'
    post '/books/000123/return'

    travel(27.days) { perform_enqueued_jobs { SendDueRemindersJob.perform_now } }

    assert_equal ['jan@example.com'], ActionMailer::Base.deliveries.flat_map(&:to)
  end

  private

  def counts
    get "/catalog_entries/#{SOLARIS_ID}"
    response.parsed_body.values_at('quantity', 'available_quantity')
  end
end

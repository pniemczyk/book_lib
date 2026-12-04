# frozen_string_literal: true

require 'test_helper'

class BooksListTest < ActionDispatch::IntegrationTest
  def test_index_lists_active_copies_by_serial
    get '/books'

    assert_response :ok
    assert_equal %w[books], response.parsed_body.keys
    assert_equal %w[000123 000124], serials
  end

  def test_index_shows_borrower_of_copy_on_loan
    get '/books'

    on_loan, available = response.parsed_body['books']

    assert_not on_loan['available']
    assert_equal %w[borrowed_at due_at reader returned_at], on_loan['current_borrowing'].keys.sort
    assert_equal({ 'card_number' => '100001', 'name' => 'Anna Kowalska', 'email' => 'anna@example.com' },
                 on_loan['current_borrowing']['reader'])
    assert_match(/\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\z/, on_loan['current_borrowing']['borrowed_at'])
    assert_equal [true, nil], available.values_at('available', 'current_borrowing')
  end

  def test_index_issues_constant_number_of_queries
    get '/books' # warm up schema and connection queries
    before = count_queries { get '/books' }
    add_borrowed_copies(10)
    after = count_queries { get '/books' }

    assert_equal 12, serials.size
    assert_operator before, :>, 0
    assert_equal before, after
  end

  private

  def serials = response.parsed_body['books'].pluck('serial_number')

  def add_borrowed_copies(count)
    entry = CatalogEntry.create!(title: 'Lalka', author: 'Bolesław Prus')
    count.times do |index|
      book = entry.books.create!(serial_number: format('%06d', 500 + index))
      reader = Reader.create!(card_number: format('%06d', 200_000 + index), name: "Reader #{index}",
                              email: "reader#{index}@example.com")
      Borrowing.create!(book:, reader:, borrowed_at: Time.current, due_at: 30.days.from_now)
    end
  end
end

# frozen_string_literal: true

require 'test_helper'

# Real concurrency needs real commits, so this class runs outside the per-test transaction and cleans up after itself.
class ConcurrentBorrowTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  def setup
    @entry = CatalogEntry.create!(title: 'Concurrency', author: 'Test')
    @books = %w[700001 700002].map { @entry.books.create!(serial_number: it) }
    @readers = %w[700001 700002].map do |card|
      Reader.create!(card_number: card, name: "Reader #{card}", email: "r#{card}@example.com")
    end
  end

  def teardown
    Borrowing.where(book: @books).delete_all
    Book.where(id: @books).delete_all
    @entry.delete
    Reader.where(id: @readers).delete_all
  end

  def test_two_borrows_of_one_copy_create_one_loan
    results = race(%w[700001 700001])

    assert_equal 1, results.count(Borrowing)
    assert_equal 1, results.count(LibraryError::BookAlreadyBorrowed)
    assert_equal 1, Borrowing.open.where(book: @books.first).count
  end

  def test_two_borrows_of_different_copies_both_succeed
    results = race(%w[700001 700002])

    assert_equal [Borrowing, Borrowing], results
    assert_equal 2, Borrowing.open.where(book: @books).count
  end

  def test_two_borrows_of_sibling_copies_by_one_reader_create_one_loan
    results = race(%w[700001 700002], cards: %w[700001 700001])

    assert_equal 1, results.count(Borrowing)
    assert_equal 1, results.count(LibraryError::TitleAlreadyBorrowed)
    assert_equal 1, Borrowing.open.where(reader: @readers.first).count
  end

  private

  # Starts one borrow per serial on its own connection, releases them together and returns the
  # class of each outcome. Each borrow uses its own reader unless cards are given.
  def race(serials, cards: @readers.map(&:card_number))
    # Load before threads start.
    [Borrowings::Borrow, LibraryError::BookAlreadyBorrowed, LibraryError::TitleAlreadyBorrowed]
    start = Queue.new
    threads = serials.each_with_index.map do |serial, index|
      Thread.new do
        start.pop
        ActiveRecord::Base.connection_pool.with_connection do
          Borrowings::Borrow.call(serial_number: serial, card_number: cards[index]).class
        rescue LibraryError => e
          e.class
        end
      end
    end
    serials.size.times { start << :go }
    threads.map(&:value)
  end
end

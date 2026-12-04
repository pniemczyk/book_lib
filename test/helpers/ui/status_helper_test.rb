# frozen_string_literal: true

require 'test_helper'

module Ui
  class StatusHelperTest < ActionView::TestCase
    include Ui::FormatHelper

    def setup
      travel_to Time.utc(2026, 12, 10, 9)
    end

    def test_status_for_each_threshold
      { 10.days => ['On loan', :on_loan], 4.days => ['On loan', :on_loan], 3.days => ['Due in 3 days', :due_soon],
        1.day => ['Due in 1 day', :due_soon], 2.hours => ['Due today', :due_soon],
        -1.day => ['Overdue', :overdue] }.each do |due_in, expected|
        assert_equal expected, status_for(book_due_at(Time.current + due_in)), due_in.inspect
      end
    end

    def test_status_for_available_copy
      assert_equal ['Available', :available], status_for(books(:solaris_second))
    end

    def test_status_for_uses_library_time_zone
      travel_to Time.utc(2026, 12, 10, 23, 30) # already 11 Dec in Warsaw
      book = book_due_at(Time.utc(2026, 12, 11, 12))

      assert_equal ['Due in 1 day', :due_soon], status_for(book)
      with_library_time_zone('Europe/Warsaw') { assert_equal ['Due today', :due_soon], status_for(book) }
    end

    private

    def book_due_at(due_at)
      Book.new(current_borrowing: Borrowing.new(borrowed_at: due_at - 30.days, due_at:))
    end
  end
end

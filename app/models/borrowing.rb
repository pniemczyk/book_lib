# frozen_string_literal: true

class Borrowing < ApplicationRecord
  LOAN_TERM = 30.days

  # The partial unique index behind "one open loan per reader per catalogue entry" (D-25).
  ONE_OPEN_PER_READER_AND_ENTRY = 'index_borrowings_one_open_per_reader_and_entry'

  belongs_to :book
  belongs_to :reader
  # Copied from the copy so the rule above can be indexed; a composite foreign key keeps it truthful.
  belongs_to :catalog_entry, default: -> { book&.catalog_entry }

  scope :open, -> { where(returned_at: nil) }
  scope :newest_first, -> { order(borrowed_at: :desc) }

  # The due date as a calendar date in the library time zone (D-09).
  def due_on
    due_at.in_time_zone(Rails.configuration.x.library_time_zone).to_date
  end
end

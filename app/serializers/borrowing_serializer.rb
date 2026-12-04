# frozen_string_literal: true

class BorrowingSerializer
  # @param borrowing [Borrowing] with its reader loaded
  # @return [Hash] UTC ISO 8601 times and the nested reader
  def self.call(borrowing)
    {
      borrowed_at: borrowing.borrowed_at.utc.iso8601,
      due_at: borrowing.due_at.utc.iso8601,
      returned_at: borrowing.returned_at&.utc&.iso8601,
      reader: ReaderSerializer.call(borrowing.reader)
    }
  end
end

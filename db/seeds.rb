# frozen_string_literal: true

# The two-copy Solaris example (docs/01, docs/03). Idempotent: rows are found by their natural keys,
# and a copy's loans are created only while it has no history at all. Loan dates are relative to the
# first seeding, so the open loan is due in three days on the day the stack is first started.
anna = Reader.find_or_create_by!(card_number: '100001') do |reader|
  reader.name = 'Anna Kowalska'
  reader.email = 'anna@example.com'
end
# Not jan@example.com: the docs/04 example session registers that address itself.
jan = Reader.find_or_create_by!(card_number: '100002') do |reader|
  reader.name = 'Jan Wiśniewski'
  reader.email = 'jan.wisniewski@example.com'
end

solaris = Book.find_by(serial_number: '000123')&.catalog_entry ||
          CatalogEntry.create!(title: 'Solaris', author: 'Stanisław Lem')
on_loan, on_shelf = %w[000123 000124].map { |serial| solaris.books.find_or_create_by!(serial_number: serial) }

now = Time.current
unless on_loan.borrowings.exists?
  borrowed_at = now - 27.days
  on_loan.borrowings.create!(reader: anna, borrowed_at:, due_at: borrowed_at + Borrowing::LOAN_TERM)
end
unless on_shelf.borrowings.exists?
  borrowed_at = now - 60.days
  on_shelf.borrowings.create!(reader: jan, borrowed_at:, due_at: borrowed_at + Borrowing::LOAN_TERM,
                              returned_at: borrowed_at + 20.days)
end

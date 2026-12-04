# frozen_string_literal: true

module Ui
  module StatusHelper
    BADGE_TONES = {
      available: 'bg-emerald-100 text-emerald-800 ring-emerald-600/20',
      on_loan: 'bg-slate-100 text-slate-700 ring-slate-500/20',
      due_soon: 'bg-amber-100 text-amber-900 ring-amber-600/30',
      overdue: 'bg-red-100 text-red-800 ring-red-600/20'
    }.freeze

    # The copy's status badge. Thresholds match the reminder rules (docs/05, docs/09), counted in
    # calendar days in the library time zone.
    #
    # @example
    #   status_for(book) # => ['Due in 3 days', :due_soon]
    #
    # @param book [Book] with current_borrowing loaded
    # @return [Array(String, Symbol)] label and tone
    def status_for(book)
      loan = book.current_borrowing
      return ['Available', :available] unless loan

      days = (loan.due_on - library_today).to_i
      if days.negative? then ['Overdue', :overdue]
      elsif days.zero? then ['Due today', :due_soon]
      elsif days <= SendDueRemindersJob::REMINDER_LEAD_DAYS then ["Due in #{days} #{'day'.pluralize(days)}", :due_soon]
      else ['On loan', :on_loan]
      end
    end
  end
end

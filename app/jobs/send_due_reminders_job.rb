# frozen_string_literal: true

# Hourly sweep over open loans (docs/05, D-10, D-11). Ranges rather than exact days are the catch-up
# rule: a reminder missed during an outage goes out on the next run. Each reminder is claimed once.
class SendDueRemindersJob < ApplicationJob
  REMINDER_LEAD_DAYS = 3

  def perform
    pre_due = sweep(:pre_due, :pre_due_reminder_sent_at,
                    Borrowing.open.where(due_at: day_start(1)...day_start(REMINDER_LEAD_DAYS + 1)))
    due_today = sweep(:due_today, :due_reminder_sent_at, Borrowing.open.where(due_at: ...day_start(1)))
    Rails.logger.info("event=reminders.sweep pre_due=#{pre_due} due_today=#{due_today}")
  end

  private

  # The instant the library-zone date `days` after today begins. Comparing due_at with instants,
  # not dates, keeps the queries on the partial index on due_at.
  def day_start(days)
    @zone ||= ActiveSupport::TimeZone[Rails.configuration.x.library_time_zone]
    @today ||= @zone.today
    (@today + days).in_time_zone(@zone)
  end

  # @return [Integer] how many reminders of this kind were claimed and enqueued
  def sweep(kind, column, loans)
    loans.where(column => nil).find_each.count do |borrowing|
      claim_and_enqueue(kind, column, borrowing)
    rescue StandardError => e
      # The claim rolled back with the failure, so the next sweep retries this loan.
      Rails.logger.error("event=reminder.failed borrowing_id=#{borrowing.id} kind=#{kind} " \
                         "error=#{e.class}: #{e.message}")
      false
    end
  end

  # Claims the reminder and enqueues its email in one transaction. Solid Queue shares this database,
  # so the job row commits or rolls back with the claim (NFR-4). requires_new gives a savepoint when
  # already inside a transaction, so a failure still undoes the claim.
  def claim_and_enqueue(kind, column, borrowing)
    Borrowing.transaction(requires_new: true) do
      # Conditional update: only one sweep can move the column off NULL, and only while the loan is open.
      claimed = Borrowing.open.where(id: borrowing.id, column => nil).update_all(column => Time.current)
      next false unless claimed == 1

      ReminderMailer.with(borrowing:).public_send(kind).deliver_later
      true
    end
  end
end

# frozen_string_literal: true

# The two loan reminders (docs/05). Delivery is simulated; each sent reminder writes one structured log line.
class ReminderMailer < ApplicationMailer
  after_deliver :log_reminder

  # @example
  #   ReminderMailer.with(borrowing:).pre_due.deliver_later
  def pre_due
    reminder(:pre_due) { |title, date| "Reminder: #{title} is due on #{date}" }
  end

  # @example
  #   ReminderMailer.with(borrowing:).due_today.deliver_later
  def due_today
    reminder(:due_today) { |title, date| "Due date reached: #{title} was due on #{date}" }
  end

  private

  def reminder(kind)
    @borrowing = params[:borrowing]
    # A return between the sweep's claim and this delivery cancels the email: without a mail call nothing is sent.
    return if @borrowing.returned_at

    @kind = kind
    @due_on = @borrowing.due_on
    mail(to: @borrowing.reader.email, subject: yield(@borrowing.book.title, @due_on.to_fs(:library)))
  end

  def log_reminder
    return unless @kind

    Rails.logger.info("event=reminder.sent borrowing_id=#{@borrowing.id} kind=#{@kind} " \
                      "to=#{@borrowing.reader.email} due_on=#{@due_on.iso8601}")
  end
end

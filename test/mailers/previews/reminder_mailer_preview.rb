# frozen_string_literal: true

# Preview at /rails/mailers/reminder_mailer, rendered from the first open loan (the seeds provide one).
class ReminderMailerPreview < ActionMailer::Preview
  def pre_due
    ReminderMailer.with(borrowing: Borrowing.open.first).pre_due
  end

  def due_today
    ReminderMailer.with(borrowing: Borrowing.open.first).due_today
  end
end

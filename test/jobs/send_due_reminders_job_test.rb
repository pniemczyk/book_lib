# frozen_string_literal: true

require 'test_helper'

class SendDueRemindersJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  def setup
    travel_to Time.utc(2026, 12, 10, 9)
    Borrowing.delete_all
    @serial = 800
  end

  def test_pre_due_reminder_for_loans_due_in_one_to_three_days
    loans = [3, 2, 1].map { loan(due_in: it.days) }

    assert_enqueued_emails(3) { perform }
    loans.each do |borrowing|
      assert_enqueued_email_with ReminderMailer, :pre_due, params: { borrowing: }
      assert_not_nil borrowing.reload.pre_due_reminder_sent_at
    end
  end

  def test_nothing_for_loan_due_in_four_days
    loan(due_in: 4.days)

    assert_no_enqueued_emails { perform }
  end

  def test_due_today_gets_due_reminder_only
    borrowing = loan(due_in: 5.hours)

    assert_enqueued_emails(1) { perform }
    assert_enqueued_email_with ReminderMailer, :due_today, params: { borrowing: }
    assert_nil borrowing.reload.pre_due_reminder_sent_at
  end

  def test_overdue_loan_never_reminded_gets_one_due_reminder
    borrowing = loan(due_in: -10.days)

    assert_enqueued_emails(1) { perform }
    assert_enqueued_email_with ReminderMailer, :due_today, params: { borrowing: }
    assert_no_enqueued_emails { perform }
  end

  def test_second_run_sends_nothing
    loan(due_in: 2.days)
    loan(due_in: -1.hour)
    perform

    assert_no_enqueued_emails { perform }
  end

  def test_returned_loans_get_nothing
    [2.days, -1.hour, -3.days].each { loan(due_in: it, returned_at: Time.current) }

    assert_no_enqueued_emails { perform }
  end

  def test_skipped_day_is_caught_up_next_day
    borrowing = loan(due_in: 3.days)
    travel 1.day # no sweep ran on day -3

    assert_enqueued_emails(1) { perform }
    assert_enqueued_email_with ReminderMailer, :pre_due, params: { borrowing: }
  end

  def test_missed_pre_due_window_sends_only_due_reminder
    borrowing = loan(due_in: 3.days)
    travel 3.days

    assert_enqueued_emails(1) { perform }
    assert_enqueued_email_with ReminderMailer, :due_today, params: { borrowing: }
    assert_nil borrowing.reload.pre_due_reminder_sent_at
  end

  def test_day_boundaries_follow_library_time_zone
    travel_to Time.utc(2026, 12, 10, 22, 30) # 23:30 on 10 Dec in Warsaw
    loan(due_at: Time.utc(2026, 12, 13, 23, 15)) # 14 Dec in Warsaw, 13 Dec in UTC

    with_library_time_zone('Europe/Warsaw') { assert_no_enqueued_emails { perform } }
    assert_enqueued_emails(1) { perform }
  end

  def test_failed_enqueue_rolls_back_its_claim_and_continues
    failing = loan(due_in: 2.days)
    other = loan(due_in: 1.day)
    real_with = ReminderMailer.method(:with)
    with = ->(**params) { params[:borrowing] == failing ? raise('queue unavailable') : real_with.call(**params) }

    lines = with_singleton_stub(ReminderMailer, :with, with) { capture_log { perform } }

    assert_nil failing.reload.pre_due_reminder_sent_at
    assert_not_nil other.reload.pre_due_reminder_sent_at
    assert_enqueued_email_with ReminderMailer, :pre_due, params: { borrowing: other }
    assert_equal 1, lines.grep(/event=reminder.failed borrowing_id=#{failing.id} kind=pre_due/).size
    assert_includes lines, 'event=reminders.sweep pre_due=1 due_today=0'
  end

  def test_reminder_goes_to_reader_who_still_holds_a_copy
    anna = loan(due_in: 2.days)
    jan = loan(due_in: 2.days, reader: readers(:jan))
    Borrowings::Return.call(serial_number: anna.book.serial_number)

    assert_enqueued_emails(1) { perform }
    assert_enqueued_email_with ReminderMailer, :pre_due, params: { borrowing: jan }
  end

  def test_mail_job_after_return_delivers_nothing
    borrowing = loan(due_in: 2.days)
    perform
    borrowing.update!(returned_at: Time.current)

    assert_no_emails { perform_enqueued_jobs }
  end

  private

  def perform = SendDueRemindersJob.perform_now

  def loan(due_in: nil, due_at: Time.current + due_in, reader: readers(:anna), **attributes)
    # One entry per loan: a reader holds at most one copy of a title (D-25).
    entry = CatalogEntry.create!(title: 'Solaris', author: 'Stanisław Lem')
    book = entry.books.create!(serial_number: format('%06d', @serial += 1))
    Borrowing.create!(book:, reader:, borrowed_at: due_at - Borrowing::LOAN_TERM, due_at:, **attributes)
  end
end

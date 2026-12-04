# frozen_string_literal: true

require 'test_helper'

class ReminderMailerTest < ActionMailer::TestCase
  def setup
    @borrowing = borrowings(:anna_solaris_first)
    @borrowing.update!(due_at: Time.utc(2026, 12, 5, 23, 30))
  end

  def test_pre_due_addresses_reader_with_loan_details
    email = ReminderMailer.with(borrowing: @borrowing).pre_due

    assert_emails(1) { email.deliver_now }
    assert_equal ['anna@example.com'], email.to
    assert_equal 'Reminder: Solaris is due on 5 Dec 2026', email.subject
    assert_loan_details(email.body.to_s)
  end

  def test_due_today_addresses_reader_with_loan_details
    email = ReminderMailer.with(borrowing: @borrowing).due_today

    assert_emails(1) { email.deliver_now }
    assert_equal 'Due date reached: Solaris was due on 5 Dec 2026', email.subject
    assert_loan_details(email.body.to_s)
  end

  def test_dates_follow_library_time_zone
    with_library_time_zone('Europe/Warsaw') do
      assert_equal 'Reminder: Solaris is due on 6 Dec 2026', ReminderMailer.with(borrowing: @borrowing).pre_due.subject
    end
  end

  def test_returned_loan_sends_nothing
    @borrowing.update!(returned_at: Time.current)

    assert_no_emails { ReminderMailer.with(borrowing: @borrowing).due_today.deliver_now }
  end

  def test_delivery_logs_one_structured_line
    lines = capture_log { ReminderMailer.with(borrowing: @borrowing).pre_due.deliver_now }

    expected = "event=reminder.sent borrowing_id=#{@borrowing.id} kind=pre_due to=anna@example.com due_on=2026-12-05"

    assert_equal [expected], lines.grep(/event=reminder/)
  end

  def test_returned_loan_logs_nothing
    @borrowing.update!(returned_at: Time.current)

    assert_empty(capture_log { ReminderMailer.with(borrowing: @borrowing).pre_due.deliver_now }.grep(/event=/))
  end

  private

  def assert_loan_details(body)
    ['Anna Kowalska', 'Solaris', 'Stanisław Lem', '000123', '5 Dec 2026'].each { assert_includes body, it }
  end
end

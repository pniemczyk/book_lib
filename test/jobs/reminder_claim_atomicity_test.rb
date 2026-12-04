# frozen_string_literal: true

require 'test_helper'

# Proves NFR-4 against the real Solid Queue tables: a failure after the enqueue, inside the claim's
# transaction, leaves neither the claim nor the job row. Needs real commits, so no test transaction.
class ReminderClaimAtomicityTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  def setup
    @adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :solid_queue
    Borrowing.delete_all # only this test's loan is due
    @entry = CatalogEntry.create!(title: 'Atomicity', author: 'Test')
    @reader = Reader.create!(card_number: '710001', name: 'Atomic Reader', email: 'atomic@example.com')
    now = Time.current
    @borrowing = Borrowing.create!(book: @entry.books.create!(serial_number: '710001'), reader: @reader,
                                   borrowed_at: now - 28.days, due_at: now + 2.days)
  end

  def teardown
    ActiveJob::Base.queue_adapter = @adapter
    SolidQueue::Job.delete_all
    # Rows were changed outside a transaction: make the next test class reload every fixture table.
    ActiveRecord::FixtureSet.reset_cache
  end

  def test_enqueue_joins_the_claim_transaction
    fail_after_enqueue = ->(*) { raise 'crash after enqueue' }
    ActiveSupport::Notifications.subscribed(fail_after_enqueue, 'enqueue.active_job') do
      SendDueRemindersJob.perform_now
    end

    assert_nil @borrowing.reload.pre_due_reminder_sent_at
    assert_equal 0, SolidQueue::Job.count
  end

  def test_successful_claim_commits_with_its_job
    SendDueRemindersJob.perform_now

    assert_not_nil @borrowing.reload.pre_due_reminder_sent_at
    assert_equal ['ActionMailer::MailDeliveryJob'], SolidQueue::Job.pluck(:class_name)
  end
end

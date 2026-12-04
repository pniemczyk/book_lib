# frozen_string_literal: true

require 'test_helper'

class ReaderTest < ActiveSupport::TestCase
  def test_matching_finds_name_or_email_substring_ignoring_case
    assert_equal [readers(:anna)], Reader.matching('KOWAL').to_a
    assert_equal [readers(:jan)], Reader.matching('Jan@Example').to_a
    assert_empty Reader.matching('100001')
  end

  def test_matching_orders_by_name_then_card_number
    Reader.create!(card_number: '100000', name: 'Jan Nowak', email: 'other@example.org')

    assert_equal %w[100001 100000 100002], Reader.matching('a').pluck(:card_number)
  end

  def test_matching_treats_like_wildcards_literally
    assert_empty Reader.matching('%')
    assert_empty Reader.matching('ann_')
    Reader.create!(card_number: '100003', name: '100% Reader', email: 'percent@example.com')

    assert_equal %w[100003], Reader.matching('0%').pluck(:card_number)
  end

  def new_reader(**attributes)
    Reader.new(card_number: '100050', name: 'Ewa Lis', email: 'ewa@example.com', **attributes)
  end

  def test_validation_accepts_valid_reader
    assert_predicate new_reader, :valid?
  end

  def test_validation_requires_each_field
    reader = Reader.new

    assert_not reader.valid?
    %i[card_number name email].each { |field| assert_equal ["can't be blank"], reader.errors[field], field }
  end

  def test_validation_rejects_bad_card_number
    %w[12345 1234567 abcdef].each do |card|
      reader = new_reader(card_number: card)

      assert_not reader.valid?, card
      assert_equal ['must be exactly 6 digits'], reader.errors[:card_number]
    end
  end

  def test_validation_rejects_malformed_email
    reader = new_reader(email: 'not-an-email')

    assert_not reader.valid?
    assert_equal ['is invalid'], reader.errors[:email]
  end

  def test_validation_rejects_taken_card_number
    reader = new_reader(card_number: '100001')

    assert_not reader.valid?
    assert_equal ['has already been taken'], reader.errors[:card_number]
  end

  def test_email_is_normalised
    assert_equal 'anna@example.org', new_reader(email: ' Anna@Example.ORG ').email
  end

  def test_email_uniqueness_ignores_case
    reader = new_reader(email: 'ANNA@example.com')

    assert_not reader.valid?
    assert_equal ['has already been taken'], reader.errors[:email]
  end

  def test_database_rejects_bad_card_number
    assert_db_rejects(ActiveRecord::StatementInvalid) { readers(:anna).update_column(:card_number, '1') }
  end

  def test_database_rejects_blank_name
    assert_db_rejects(ActiveRecord::StatementInvalid) { readers(:anna).update_column(:name, ' ') }
  end

  def test_database_rejects_duplicate_email
    assert_db_rejects(ActiveRecord::RecordNotUnique) { readers(:jan).update_column(:email, 'anna@example.com') }
  end

  def test_database_rejects_duplicate_card_number
    assert_db_rejects(ActiveRecord::RecordNotUnique) { readers(:jan).update_column(:card_number, '100001') }
  end
end

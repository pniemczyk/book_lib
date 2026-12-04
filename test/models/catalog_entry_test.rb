# frozen_string_literal: true

require 'test_helper'

class CatalogEntryTest < ActiveSupport::TestCase
  def test_validation_requires_title_and_author
    entry = CatalogEntry.new

    assert_not entry.valid?
    assert_equal ["can't be blank"], entry.errors[:title]
    assert_equal ["can't be blank"], entry.errors[:author]
  end

  def test_create_generates_distinct_catalog_ids_for_identical_text
    first = CatalogEntry.create!(title: 'Ulysses', author: 'James Joyce')
    second = CatalogEntry.create!(title: 'Ulysses', author: 'James Joyce')

    assert_match(/\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/, first.catalog_id)
    assert_not_equal first.catalog_id, second.catalog_id
  end

  def test_to_param_is_catalog_id
    assert_equal '7831c745-3302-4430-af2b-6e32accb1ad2', catalog_entries(:solaris).to_param
  end

  def test_database_rejects_blank_title
    assert_db_rejects(ActiveRecord::StatementInvalid) { catalog_entries(:solaris).update_column(:title, '  ') }
  end

  def test_database_rejects_blank_author
    assert_db_rejects(ActiveRecord::StatementInvalid) { catalog_entries(:solaris).update_column(:author, '') }
  end

  def test_database_rejects_duplicate_catalog_id
    assert_db_rejects(ActiveRecord::RecordNotUnique) do
      catalog_entries(:lalka).update_column(:catalog_id, catalog_entries(:solaris).catalog_id)
    end
  end

  def test_database_restricts_deleting_entry_with_copies
    error = assert_db_rejects(ActiveRecord::StatementInvalid) { catalog_entries(:solaris).delete }

    assert_kind_of PG::RestrictViolation, error.cause
  end
end

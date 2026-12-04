# frozen_string_literal: true

require 'test_helper'

class CatalogEntriesTest < ActionDispatch::IntegrationTest
  SOLARIS_ID = '7831c745-3302-4430-af2b-6e32accb1ad2'

  def test_index_lists_entries_with_stock_by_title
    get '/catalog_entries'

    assert_response :ok
    entries = response.parsed_body['catalog_entries']

    assert_equal %w[Lalka Solaris], entries.pluck('title')
    assert_equal %w[author available_quantity catalog_id quantity title], entries.first.keys.sort
    assert_equal([[0, 0], [2, 1]], entries.map { it.values_at('quantity', 'available_quantity') })
  end

  def test_index_keeps_identical_titles_as_separate_entries
    other = CatalogEntry.create!(title: 'Solaris', author: 'Stanisław Lem')
    other.books.create!(serial_number: '000400')

    get '/catalog_entries'

    solaris = response.parsed_body['catalog_entries'].select { it['title'] == 'Solaris' }

    assert_equal [SOLARIS_ID, other.catalog_id].sort, solaris.pluck('catalog_id')
    assert_equal({ SOLARIS_ID => 2, other.catalog_id => 1 }, solaris.to_h { [it['catalog_id'], it['quantity']] })
  end

  def test_index_issues_constant_number_of_queries
    get '/catalog_entries'
    before = count_queries { get '/catalog_entries' }
    10.times do |index|
      CatalogEntry.create!(title: "Title #{index}",
                           author: 'Author').books.create!(serial_number: format('%06d',
                                                                                 600 + index))
    end
    after = count_queries { get '/catalog_entries' }

    assert_equal 12, response.parsed_body['catalog_entries'].size
    assert_operator before, :>, 0
    assert_equal before, after
  end

  def test_show_returns_counts_and_copies_by_serial
    get "/catalog_entries/#{SOLARIS_ID}"

    assert_response :ok
    assert_equal({ 'catalog_id' => SOLARIS_ID, 'title' => 'Solaris', 'author' => 'Stanisław Lem', 'quantity' => 2,
                   'available_quantity' => 1,
                   'copies' => [{ 'serial_number' => '000123', 'available' => false },
                                { 'serial_number' => '000124', 'available' => true }] },
                 response.parsed_body)
  end

  def test_show_zero_stock_entry
    get "/catalog_entries/#{catalog_entries(:lalka).catalog_id}"

    assert_response :ok
    assert_equal [0, 0, []], response.parsed_body.values_at('quantity', 'available_quantity', 'copies')
  end

  def test_show_unknown_or_malformed_id_returns_not_found
    ['00000000-0000-4000-8000-000000000000', 'not-a-uuid'].each do |id|
      get "/catalog_entries/#{id}"

      assert_response :not_found
      assert_error_envelope('catalog_entry_not_found')
    end
  end
end

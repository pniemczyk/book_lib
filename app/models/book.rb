# frozen_string_literal: true

class Book < ApplicationRecord
  belongs_to :catalog_entry
  has_many :borrowings, dependent: :restrict_with_exception
  has_one :current_borrowing, -> { open }, class_name: 'Borrowing', inverse_of: :book, dependent: nil

  scope :active, -> { where(deleted_at: nil) }

  validates :serial_number, presence: true,
                            format: { with: /\A\d{6}\z/, message: :six_digits, allow_blank: true },
                            uniqueness: true

  delegate :title, :author, :catalog_id, to: :catalog_entry

  # Locks the active copy's row (SELECT ... FOR UPDATE) so borrow, return and withdrawal of one copy
  # run one at a time (D-07). Call inside a transaction.
  def self.lock_active!(serial_number)
    active.lock.find_by(serial_number:) || raise(LibraryError::BookNotFound)
  end

  def available? = current_borrowing.nil?

  def to_param = serial_number
end

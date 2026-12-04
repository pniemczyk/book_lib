# frozen_string_literal: true

class Reader < ApplicationRecord
  has_many :borrowings, dependent: :restrict_with_exception

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :card_number, presence: true,
                          format: { with: /\A\d{6}\z/, message: :six_digits, allow_blank: true },
                          uniqueness: true
  validates :name, presence: true
  validates :email, presence: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true },
                    uniqueness: true

  # Readers whose name or email contains the text, ignoring case; % and _ are matched literally (D-24).
  scope :matching, lambda { |query|
    pattern = "%#{sanitize_sql_like(query)}%"
    where('name ILIKE :pattern OR email ILIKE :pattern', pattern:).order(:name, :card_number)
  }

  def to_param = card_number
end

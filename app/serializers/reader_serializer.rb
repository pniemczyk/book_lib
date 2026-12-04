# frozen_string_literal: true

class ReaderSerializer
  # @param reader [Reader]
  # @return [Hash] card_number, name, email
  def self.call(reader)
    { card_number: reader.card_number, name: reader.name, email: reader.email }
  end
end

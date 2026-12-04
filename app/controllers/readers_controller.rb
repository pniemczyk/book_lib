# frozen_string_literal: true

class ReadersController < ApiController
  def index
    render json: { readers: Reader.order(:card_number).map { ReaderSerializer.call(it) } }
  end

  def create
    reader = Reader.create!(params.permit(:card_number, :name, :email))
    render json: ReaderSerializer.call(reader), status: :created
  end
end

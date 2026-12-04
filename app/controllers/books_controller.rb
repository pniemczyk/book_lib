# frozen_string_literal: true

class BooksController < ApiController
  def index
    render json: { books: listed_books.order(:serial_number).map { BookSerializer.call(it) } }
  end

  def show
    book = listed_books.find_by(serial_number: params[:serial_number]) || raise(LibraryError::BookNotFound)
    render json: BookSerializer.call(book, history: true)
  end

  def create
    book = Books::Add.call(params.permit(:serial_number, :title, :author, :catalog_id, :quantity, :available_quantity))
    render json: BookSerializer.call(book), status: :created
  end

  def destroy
    Books::Delete.call(serial_number: params[:serial_number])
    head :no_content
  end

  def borrow
    card_number = params.permit(:card_number)[:card_number]
    borrowing = Borrowings::Borrow.call(serial_number: params[:serial_number], card_number:)
    render json: BorrowingSerializer.call(borrowing), status: :created
  end

  def return_book
    render json: BorrowingSerializer.call(Borrowings::Return.call(serial_number: params[:serial_number]))
  end

  private

  def listed_books = Book.active.includes(:catalog_entry, current_borrowing: :reader)
end

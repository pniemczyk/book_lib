# frozen_string_literal: true

module Ui
  class ReadersController < BaseController
    LOOKUP_MIN_LENGTH = 2
    LOOKUP_LIMIT = 8

    def index
      @readers = Reader.order(:card_number).to_a
      @errors = {}
    end

    def show
      render_reader(:ok)
    end

    def create
      reader = Reader.new(params.permit(:card_number, :name, :email))
      if reader.save
        redirect_to ui_readers_path, notice: "Reader #{reader.name} (#{reader.card_number}) added.", status: :see_other
      else
        @readers = Reader.order(:card_number).to_a
        @errors = reader.errors.to_hash
        render :index, status: :unprocessable_content
      end
    end

    # Reader lookup for the lend form on a copy's screen (D-24): a Turbo Frame of matches by name or email.
    def lookup
      @book = Book.active.find_by(serial_number: params[:serial_number]) || raise(LibraryError::BookNotFound)
      @query = params[:q].to_s.strip
      # One row beyond the limit tells the view that more readers match.
      @readers = Reader.matching(@query).limit(LOOKUP_LIMIT + 1).to_a if @query.length >= LOOKUP_MIN_LENGTH
    end

    def return_book
      borrowing = Borrowings::Return.call(serial_number: params[:serial_number], card_number: params[:card_number])
      notice = "Copy #{borrowing.book.serial_number} returned by #{borrowing.reader.name}."
      redirect_to ui_reader_path(borrowing.reader), notice:, status: :see_other
    rescue LibraryError::BookNotBorrowed, LibraryError::BookNotFound
      render_reader(:conflict, alert: BooksController::CONFLICTS.fetch(LibraryError::BookNotBorrowed))
    end

    private

    # The reader screen, also re-rendered with the current loans after a stale return (409).
    def render_reader(status, alert: nil)
      @reader = Reader.find_by(card_number: params[:card_number]) || raise(LibraryError::ReaderNotFound)
      @loans = @reader.borrowings.open.includes(book: %i[catalog_entry current_borrowing]).order(:due_at).to_a
      flash.now[:alert] = alert if alert
      render :show, status:
    end
  end
end

# frozen_string_literal: true

module Ui
  class BooksController < BaseController
    CONFLICTS = {
      LibraryError::BookAlreadyBorrowed => 'This copy was just lent to someone else.',
      LibraryError::TitleAlreadyBorrowed => 'This reader already has a copy of this title on loan.',
      LibraryError::BookNotBorrowed => 'This copy has already been returned.',
      LibraryError::BookOnLoan => 'Return this copy before withdrawing it.'
    }.freeze
    MALFORMED = 'must be exactly 6 digits'

    rescue_from(*CONFLICTS.keys) { |error| render_copy(:conflict, alert: CONFLICTS.fetch(error.class)) }

    def index
      @books = Book.active.includes(:catalog_entry, current_borrowing: :reader).order(:serial_number).to_a
    end

    def show
      render_copy(:ok)
    end

    def new
      render_new(:ok)
    end

    def create
      book = Books::Add.call(book_params)
      redirect_to ui_book_path(book), notice: "Copy #{book.serial_number} added.", status: :see_other
    rescue LibraryError::ValidationFailed => e
      params[:origin] == 'entry' ? render_entry(e.details) : render_new(:unprocessable_content, errors: e.details)
    end

    def destroy
      book = Books::Delete.call(serial_number: params[:serial_number])
      redirect_to ui_catalog_entry_path(book.catalog_entry),
                  notice: "Copy #{book.serial_number} withdrawn. Its history is kept.", status: :see_other
    end

    def borrow
      card_number = params[:card_number].to_s.strip
      return render_copy(:unprocessable_content, errors: { card_number: [MALFORMED] }) if malformed?(card_number)

      borrowing = Borrowings::Borrow.call(serial_number: params[:serial_number], card_number:)
      redirect_to ui_book_path(borrowing.book), notice: lent_notice(borrowing), status: :see_other
    rescue LibraryError::ValidationFailed => e
      render_copy(:unprocessable_content, errors: e.details)
    rescue LibraryError::ReaderNotFound
      render_copy(:unprocessable_content, errors: { card_number: [:reader_not_found] })
    end

    def return_book
      borrowing = Borrowings::Return.call(serial_number: params[:serial_number])
      notice = "Copy #{borrowing.book.serial_number} returned by #{borrowing.reader.name}."
      redirect_to ui_book_path(borrowing.book), notice:, status: :see_other
    end

    private

    # docs/09 wants the format message here; the API answers a malformed number with 404 (docs/04).
    def malformed?(card_number) = card_number.present? && !card_number.match?(/\A\d{6}\z/)

    def lent_notice(borrowing)
      "Copy #{borrowing.book.serial_number} lent to #{borrowing.reader.name}. " \
        "Due #{helpers.format_date(borrowing.due_at)}."
    end

    def existing_title? = params[:mode] == 'existing'

    # The add-a-book form has a serial field in each panel; the entry screen's form has one.
    def book_params
      return params.permit(:serial_number, :catalog_id) if params[:origin] == 'entry'
      return { serial_number: params[:copy_serial_number], catalog_id: params[:catalog_id] } if existing_title?

      params.permit(:serial_number, :title, :author)
    end

    # The copy screen, also re-rendered with the current state after a rejected form (422) or a conflict (409).
    def render_copy(status, errors: {}, alert: nil)
      load_copy
      @errors = errors
      flash.now[:alert] = alert if alert
      render :show, status:
    end

    def load_copy
      @book = Book.active.includes(:catalog_entry, current_borrowing: :reader)
                  .find_by(serial_number: params[:serial_number]) || raise(LibraryError::BookNotFound)
      @history = @book.borrowings.newest_first.includes(:reader).to_a
      # Who the card number in the lend form belongs to, typed or chosen from the lookup (D-24).
      @selected_reader = Reader.find_by(card_number: params[:card_number].to_s.strip)
    end

    def render_new(status, errors: {})
      @mode = existing_title? ? 'existing' : 'new_title'
      @entries = CatalogEntry.order(:title, :catalog_id).to_a
      @errors = if existing_title?
                  errors.transform_keys { it == :serial_number ? :copy_serial_number : it }
                else
                  errors
                end
      render :new, status:
    end

    # A rejected "Add a copy" form on the catalogue entry screen re-renders that screen.
    def render_entry(errors)
      @entry = CatalogEntry.lookup(params[:catalog_id]) || raise(LibraryError::CatalogEntryNotFound)
      @copies = @entry.books.active.includes(current_borrowing: :reader).order(:serial_number).to_a
      @errors = errors
      render 'ui/catalog_entries/show', status: :unprocessable_content
    end
  end
end

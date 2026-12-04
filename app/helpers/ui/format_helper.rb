# frozen_string_literal: true

module Ui
  module FormatHelper
    BUTTON_BASE = 'inline-flex items-center rounded-md px-3.5 py-2 text-sm font-semibold ' \
                  'focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-teal-600'
    BUTTONS = {
      primary: 'bg-teal-700 text-white hover:bg-teal-800',
      secondary: 'border border-slate-300 bg-white text-slate-700 hover:bg-slate-50',
      danger: 'border border-red-300 bg-white text-red-700 hover:bg-red-50',
      disabled: 'border border-slate-200 bg-slate-100 text-slate-500 cursor-not-allowed'
    }.freeze
    LINK = 'font-medium text-teal-700 underline decoration-teal-300 hover:decoration-teal-700 ' \
           'focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-teal-600'
    CELL = 'px-4 py-2.5 text-sm text-slate-700'
    HEAD = 'px-4 py-2 text-left text-xs font-semibold uppercase tracking-wide text-slate-600'

    def button_class(kind) = "#{BUTTON_BASE} #{BUTTONS.fetch(kind)}"

    # Which top-bar section the current screen belongs to.
    def nav_section
      return :readers if controller_name == 'readers'
      return :copies if controller_name == 'books' && %w[new create].exclude?(action_name)

      :catalogue
    end

    def library_today = Time.current.in_time_zone(Rails.configuration.x.library_time_zone).to_date

    # @example
    #   format_date(Time.utc(2026, 12, 5, 10)) # => "5 Dec 2026"
    def format_date(time)
      time.in_time_zone(Rails.configuration.x.library_time_zone).to_date.to_fs(:library)
    end

    # Serial and card numbers in a monospaced face, leading zeros kept.
    def mono(text) = tag.span(text, class: 'font-mono text-[13px] text-slate-900')

    def dash = tag.span('—', class: 'text-slate-500')

    # The docs/09 wording for a validation message from the models or services.
    #
    # @param field [Symbol] the form field
    # @param message [String, Symbol] the model or service message, or :reader_not_found
    # @param value [String] what was typed
    def field_error_message(field, message, value)
      case message
      when :reader_not_found
        safe_join(["No reader with card number #{value}. Check the number or ",
                   link_to('add the reader', ui_readers_path, class: LINK), '.'])
      when 'must be exactly 6 digits' then 'Must be exactly 6 digits.'
      when 'is not a valid catalog ID' then 'Choose a title.'
      when 'has already been taken' then taken_message(field)
      else "#{message.to_s.upcase_first}."
      end
    end

    # The first of the form's fields that has an error, to receive focus.
    def first_invalid(errors, *fields) = fields.find { errors.key?(it) }

    private

    def taken_message(field)
      if field.to_s.end_with?('serial_number')
        return 'This serial number is already in use (withdrawn copies keep theirs).'
      end

      'Already registered to another reader.'
    end
  end
end

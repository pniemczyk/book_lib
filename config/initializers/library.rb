# frozen_string_literal: true

# All timestamps are timestamptz, stored in UTC (docs/03).
ActiveSupport.on_load(:active_record_postgresqladapter) do
  self.datetime_type = :timestamptz
end

# Reminder days are calendar dates in this zone (D-09). A typo fails at boot, not at the first sweep.
library_time_zone = ENV.fetch('LIBRARY_TIME_ZONE', 'UTC')
raise ArgumentError, "Unknown LIBRARY_TIME_ZONE: #{library_time_zone}" unless ActiveSupport::TimeZone[library_time_zone]

Rails.configuration.x.library_time_zone = library_time_zone

# Dates for people (screens and emails), e.g. "5 Dec 2026" (docs/09).
Date::DATE_FORMATS[:library] = '%-d %b %Y'

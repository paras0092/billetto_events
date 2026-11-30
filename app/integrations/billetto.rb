# frozen_string_literal: true

# Anti-corruption layer for the Billetto API. HTTP, URLs and Billetto's
# field names stay inside this module; callers get Page and Billetto errors.
module Billetto
  class Error < StandardError; end
  class Unauthorized < Error; end
  class RateLimited < Error; end
  class Unavailable < Error; end
  class InvalidResponse < Error; end

  Page = Data.define(:events, :next_cursor) do
    def initialize(events:, next_cursor:)
      super(events: events.dup.freeze, next_cursor: next_cursor&.to_s.presence)
    end

    def last?
      next_cursor.nil?
    end
  end
end

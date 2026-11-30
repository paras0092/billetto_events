# frozen_string_literal: true

# Anti-corruption layer for the Billetto API. HTTP, URLs and Billetto's
# field names stay inside this module; callers get Page and Billetto errors.
module Billetto
  DEFAULT_BASE_URL = "https://billetto.dk/api/v3"

  class Error < StandardError; end
  class Unauthorized < Error; end
  class RateLimited < Error; end
  class Unavailable < Error; end
  class InvalidResponse < Error; end

  Page = Data.define(:events, :next_cursor) do
    def initialize(events:, next_cursor:)
      super(events: events.dup.freeze, next_cursor: next_cursor.presence)
    end

    def last?
      next_cursor.nil?
    end
  end

  def self.build_adapter(rails_env: Rails.env, env: ENV, logger: Rails.logger)
    return FakeAdapter.new if rails_env.test?

    key_id = env["BILLETTO_API_KEY_ID"].presence
    secret = env["BILLETTO_API_SECRET"].presence

    if key_id && secret
      base_url = env["BILLETTO_API_BASE_URL"].presence || DEFAULT_BASE_URL
      return Adapter.new(base_url: base_url, key_id: key_id, secret: secret)
    end

    if rails_env.development?
      logger.warn("Billetto keys missing: using FakeAdapter with fixture data")
      return FakeAdapter.new
    end

    raise KeyError, "BILLETTO_API_KEY_ID and BILLETTO_API_SECRET must be set"
  end
end

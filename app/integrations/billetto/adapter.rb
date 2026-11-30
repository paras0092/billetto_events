# frozen_string_literal: true

require "faraday"
require "faraday/retry"

module Billetto
  # GETs public events from Billetto, returns a Page, raises Billetto errors.
  class Adapter
    PATH = "public/events"
    DEFAULT_PAGE_SIZE = 50
    RETRY_STATUSES = [ 429, 500, 502, 503, 504 ].freeze
    RETRY_EXCEPTIONS = [
      Faraday::TooManyRequestsError,
      Faraday::ServerError,
      Faraday::TimeoutError,
      Faraday::ConnectionFailed,
      Faraday::RetriableResponse
    ].freeze

    def initialize(base_url:, key_id:, secret:, page_size: DEFAULT_PAGE_SIZE, timeout: 10, open_timeout: 5,
                   max_retries: 3, retry_interval: 0.5)
      @page_size = page_size
      @connection = Faraday.new(url: normalize(base_url)) do |f|
        f.headers["Api-Keypair"] = "#{key_id}:#{secret}"
        f.headers["Accept"] = "application/json"
        f.options.timeout = timeout
        f.options.open_timeout = open_timeout
        f.request :retry, max: max_retries, interval: retry_interval, backoff_factor: 2, max_interval: 10,
                          methods: [ :get ], retry_statuses: RETRY_STATUSES, exceptions: RETRY_EXCEPTIONS
        f.response :raise_error
        f.response :json, content_type: /\bjson$/
      end
    end

    def list_events(cursor: nil)
      response = @connection.get(PATH, { limit: @page_size, after: cursor.presence }.compact)
      build_page(response.body)
    rescue Faraday::UnauthorizedError, Faraday::ForbiddenError => e
      raise Unauthorized, "Billetto rejected the API key pair (HTTP #{e.response_status}#{error_detail(e)})"
    rescue Faraday::TooManyRequestsError
      raise RateLimited, "Billetto rate limit reached"
    rescue Faraday::ServerError, Faraday::TimeoutError, Faraday::ConnectionFailed => e
      raise Unavailable, "Billetto is unavailable (#{e.class.name})"
    rescue Faraday::ParsingError
      raise InvalidResponse, "Billetto returned invalid JSON"
    rescue Faraday::Error => e
      raise Error, "Billetto request failed (#{e.class.name})"
    end

    private

    def normalize(base_url)
      base_url.end_with?("/") ? base_url : "#{base_url}/"
    end

    def error_detail(error)
      body = error.response_body
      message = body.dig("error", "message") if body.is_a?(Hash)
      message.present? ? ": #{message}" : ""
    end

    def build_page(body)
      unless body.is_a?(Hash) && body["data"].is_a?(Array)
        raise InvalidResponse, "Expected a JSON object with a data array"
      end

      Page.new(events: body["data"], next_cursor: next_cursor(body))
    end

    def next_cursor(body)
      return unless body["has_more"] == true

      after = URI.decode_www_form(URI(body["next_url"].to_s).query.to_s).to_h["after"]
      raise InvalidResponse, "has_more is true but next_url has no cursor" if after.blank?

      after
    rescue URI::InvalidURIError
      raise InvalidResponse, "has_more is true but next_url is not a valid URL"
    end
  end
end

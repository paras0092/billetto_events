# frozen_string_literal: true

module Billetto
  # Test double with the same interface as Adapter. Serves the fixture pages
  # with index cursors ("1", "2", ...).
  class FakeAdapter
    FIXTURES = %w[public_events.json public_events_page_2.json].freeze

    attr_reader :requested_cursors

    def initialize(pages: nil)
      @pages = pages
      @requested_cursors = []
      @error = nil
    end

    def fail_with(error)
      @error = error
      self
    end

    def list_events(cursor: nil)
      @requested_cursors << cursor
      raise @error if @error

      index = cursor.blank? ? 0 : Integer(cursor, 10)
      raise IndexError, "unknown cursor #{cursor.inspect}" if index.negative?

      events = pages.fetch(index)
      next_cursor = (index + 1).to_s if index + 1 < pages.size

      Page.new(events: events, next_cursor: next_cursor)
    end

    private

    def pages
      @pages ||= FIXTURES.map do |name|
        JSON.parse(Rails.root.join("spec/fixtures/billetto", name).read).fetch("data")
      end
      @pages.empty? ? [ [] ] : @pages
    end
  end
end

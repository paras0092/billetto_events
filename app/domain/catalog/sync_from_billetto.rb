# frozen_string_literal: true

module Catalog
  class SyncFromBilletto
    include CommandBusInjector

    MAX_PAGES = 100
    STAT_KEYS = %i[ imported updated unchanged skipped ].freeze

    def initialize(adapter: Rails.configuration.billetto, max_pages: MAX_PAGES, logger: Rails.logger)
      @adapter = adapter
      @max_pages = max_pages
      @logger = logger
    end

    def call
      totals = { imported: 0, updated: 0, unchanged: 0, skipped: 0, pages: 0 }
      cursor = nil
      seen_cursors = Set.new

      @max_pages.times do
        page = @adapter.list_events(cursor: cursor)
        stats = command_bus.call(ImportEvents.new(events: page.events))

        STAT_KEYS.each { |key| totals[key] += stats.fetch(key, 0) }
        totals[:pages] += 1
        return totals if page.last?

        raise Billetto::InvalidResponse, "Billetto repeated a cursor (#{page.next_cursor}); paging would loop" unless seen_cursors.add?(page.next_cursor)

        cursor = page.next_cursor
      end

      @logger.warn("[Billetto import] stopped after #{@max_pages} pages; more events may exist")
      totals
    end
  end
end

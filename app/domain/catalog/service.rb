# frozen_string_literal: true

module Catalog
  class Service
    include Command::Handler
    include EventStoreInjector

    handles ImportEvents, :import_events

    TRACKED_ATTRIBUTES = %w[ title description starts_at ends_at image_url url ].freeze

    def initialize(logger: Rails.logger)
      @logger = logger
    end

    private

    def import_events(command)
      results = command.events.map { |raw| Billetto::EventMapper.call(raw) }
      existing = load_existing(results)

      stats = { imported: 0, updated: 0, unchanged: 0, skipped: 0 }
      results.each { |result| stats[import_one(result, existing)] += 1 }

      event_store.publish(EventsBatchImported.strict(data: stats))
      stats
    end

    def load_existing(results)
      ids = results.select(&:valid?).map { |result| result.attributes[:external_id] }.uniq
      return {} if ids.empty?

      Event.where(external_id: ids).index_by(&:external_id)
    end

    def import_one(result, existing)
      return skip(result.attributes[:external_id] || "?", result.errors) unless result.valid?

      external_id = result.attributes[:external_id]
      event = existing[external_id] || Event.new(external_id: external_id)
      event.assign_attributes(result.attributes.slice(*TRACKED_ATTRIBUTES.map(&:to_sym)))
      return :unchanged if event.persisted? && !event.changed?

      changed = event.changed & TRACKED_ATTRIBUTES
      created = event.new_record?
      event.raw = result.attributes[:raw]

      unless event.save
        reasons = event.errors.full_messages
        event.restore_attributes if event.persisted?
        return skip(external_id, reasons)
      end

      existing[external_id] = event
      created ? publish_imported(event) : publish_updated(event, changed)
    end

    def publish_imported(event)
      event_store.publish(
        EventImported.strict(data: { event_id: event.id, external_id: event.external_id, title: event.title })
      )
      :imported
    end

    def publish_updated(event, changed)
      event_store.publish(
        EventUpdated.strict(data: { event_id: event.id, external_id: event.external_id, changed_attributes: changed })
      )
      :updated
    end

    def skip(external_id, reasons)
      @logger.warn("[Billetto import] skipped event #{external_id}: #{reasons.to_sentence}")
      :skipped
    end
  end
end

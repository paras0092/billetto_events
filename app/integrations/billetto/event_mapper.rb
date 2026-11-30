# frozen_string_literal: true

module Billetto
  # Maps one raw Billetto event to our attributes. Never raises for bad data;
  # problems come back in Result#errors.
  class EventMapper
    Result = Data.define(:attributes, :errors) do
      def initialize(attributes:, errors:)
        super(attributes: attributes.dup.freeze, errors: errors.dup.freeze)
      end

      def valid?
        errors.empty?
      end
    end

    def self.call(raw)
      new(raw).call
    end

    def initialize(raw)
      @raw = raw
    end

    def call
      return Result.new(attributes: {}, errors: [ "event is not a JSON object" ]) unless @raw.is_a?(Hash)

      attributes = {
        external_id: text(@raw["id"]),
        title: text(@raw["title"]),
        description: text(@raw["description"]),
        starts_at: parse_time(@raw["startdate"]),
        ends_at: parse_time(@raw["enddate"]),
        image_url: text(@raw["image_link"]),
        url: text(@raw["url"]),
        raw: @raw
      }

      Result.new(attributes: attributes, errors: errors_for(attributes))
    end

    private

    def errors_for(attributes)
      errors = []
      errors << "id is missing" if attributes[:external_id].nil?
      errors << "title is missing" if attributes[:title].nil?
      errors << "startdate is missing or not ISO 8601" if attributes[:starts_at].nil?
      errors << "enddate is not ISO 8601" if @raw["enddate"].present? && attributes[:ends_at].nil?
      unless @raw["state"] == "published"
        errors << "state is #{@raw['state'].inspect}, only published events are imported"
      end
      errors
    end

    def text(value)
      value.to_s.strip.presence
    end

    def parse_time(value)
      return if value.blank?

      Time.iso8601(value.to_s.strip).in_time_zone
    rescue ArgumentError
      nil
    end
  end
end

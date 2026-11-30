# frozen_string_literal: true

module Catalog
  class ImportEvents
    include Command::Attributes

    attribute :events, default: -> { [] }

    validate :events_must_be_an_array

    private

    def events_must_be_an_array
      errors.add(:events, "must be a list") unless events.is_a?(Array)
    end
  end
end

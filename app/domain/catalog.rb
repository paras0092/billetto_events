# frozen_string_literal: true

module Catalog
  class EventImported < Fact
    SCHEMA = { event_id: Integer, external_id: String, title: String }.freeze

    def stream_names = [ "Catalog$Event$#{data.fetch(:event_id)}", "Catalog$Imports" ]
  end

  class EventUpdated < Fact
    SCHEMA = { event_id: Integer, external_id: String, changed_attributes: Array }.freeze

    def stream_names = [ "Catalog$Event$#{data.fetch(:event_id)}" ]
  end

  class EventsBatchImported < Fact
    SCHEMA = { imported: Integer, updated: Integer, unchanged: Integer, skipped: Integer }.freeze

    def stream_names = [ "Catalog$Imports" ]
  end

  def self.subscriptions = {}
end

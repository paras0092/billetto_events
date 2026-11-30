# frozen_string_literal: true

require "rails_helper"

RSpec.describe Catalog do
  let(:imported) { Catalog::EventImported.strict(data: { event_id: 1, external_id: "2102745", title: "Jazz" }) }

  it "EventImported goes to the event's stream and the imports stream" do
    expect(imported.stream_names).to eq([ "Catalog$Event$1", "Catalog$Imports" ])
  end

  it "EventUpdated goes to the event's stream" do
    fact = Catalog::EventUpdated.strict(data: { event_id: 1, external_id: "2102745", changed_attributes: [ "title" ] })

    expect(fact.stream_names).to eq([ "Catalog$Event$1" ])
  end

  it "EventsBatchImported goes to the imports stream" do
    fact = Catalog::EventsBatchImported.strict(data: { imported: 1, updated: 0, unchanged: 0, skipped: 0 })

    expect(fact.stream_names).to eq([ "Catalog$Imports" ])
  end

  it "facts reject data that does not match their schema" do
    expect { Catalog::EventImported.strict(data: { event_id: "1", external_id: "x", title: "y" }) }
      .to raise_error(Fact::SchemaError)
  end

  it "external_id must be a string, as in the real API" do
    expect { Catalog::EventImported.strict(data: { event_id: 1, external_id: 2_102_745, title: "y" }) }
      .to raise_error(Fact::SchemaError)
  end

  it "has no subscriptions yet" do
    expect(described_class.subscriptions).to eq({})
  end

  it "facts publish and read back from the event store" do
    EventStore.new.publish(imported)
    store = Rails.configuration.event_store

    stored = store.read.stream("Catalog$Event$1").to_a
    expect(stored.map(&:event_id)).to eq([ imported.event_id ])
    expect(stored.first).to be_a(Catalog::EventImported)
    expect(stored.first.data).to eq(event_id: 1, external_id: "2102745", title: "Jazz")
    expect(store.read.stream("Catalog$Imports").map(&:event_id)).to include(imported.event_id)
  end
end

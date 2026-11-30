# frozen_string_literal: true

require "rails_helper"

RSpec.describe Catalog::Service do
  let(:logger) { instance_double(Logger, warn: nil) }
  let(:bus) { Command::Bus.new.register_handler(described_class.new(logger: logger)) }
  let(:raw_events) { JSON.parse(Rails.root.join("spec/fixtures/billetto/public_events.json").read)["data"] }
  let(:first_raw) { raw_events.first }

  def import(events = raw_events) = bus.call(Catalog::ImportEvents.new(events: events))
  def facts(stream) = Rails.configuration.event_store.read.stream(stream).to_a
  def row_for(raw) = Catalog::Event.find_by(external_id: raw["id"])

  def with_first(changes)
    [ first_raw.merge(changes), *raw_events.drop(1) ]
  end

  it "imports every valid event from a real page" do
    stats = import

    expect(stats[:imported]).to eq(raw_events.size)
    expect(Catalog::Event.count).to eq(raw_events.size)
  end

  it "publishes EventImported for each new event" do
    import

    stream = facts("Catalog$Event$#{row_for(first_raw).id}")
    expect(stream.map(&:class)).to eq([ Catalog::EventImported ])
  end

  it "is idempotent" do
    import
    stream = "Catalog$Event$#{row_for(first_raw).id}"
    rows = Catalog::Event.count
    event_facts = facts(stream).size

    stats = import

    expect(stats).to include(imported: 0, updated: 0, unchanged: raw_events.size)
    expect(Catalog::Event.count).to eq(rows)
    expect(facts(stream).size).to eq(event_facts)
  end

  it "updates a changed event and lists what changed" do
    import
    stats = import(with_first("title" => "New title"))

    expect(stats[:updated]).to eq(1)
    expect(row_for(first_raw).title).to eq("New title")
    update = facts("Catalog$Event$#{row_for(first_raw).id}").last
    expect(update).to be_a(Catalog::EventUpdated)
    expect(update.data[:changed_attributes]).to eq([ "title" ])
  end

  it "ignores changes to fields it does not track" do
    import
    stats = import(raw_events.map { |raw| raw.merge("availability" => false) })

    expect(stats).to include(updated: 0, unchanged: raw_events.size)
  end

  it "skips events the mapper rejects, and logs why" do
    stats = import(with_first("state" => "draft"))

    expect(stats[:skipped]).to eq(1)
    expect(row_for(first_raw)).to be_nil
    expect(logger).to have_received(:warn).with(/skipped event .*only published/)
  end

  it "skips events the model rejects" do
    stats = import(with_first("enddate" => "2000-01-01T00:00:00Z"))

    expect(stats[:skipped]).to eq(1)
    expect(logger).to have_received(:warn).with(/must be after the start date/)
  end

  it "one bad event does not stop the page" do
    stats = import(with_first("id" => nil))

    expect(stats[:imported]).to eq(raw_events.size - 1)
    expect(Catalog::Event.count).to eq(raw_events.size - 1)
  end

  it "treats a duplicate id in one page as one event" do
    stats = import([ first_raw, first_raw ])

    expect(stats).to include(imported: 1, unchanged: 1)
    expect(Catalog::Event.count).to eq(1)
  end

  it "does not keep a failed update in memory for a duplicate in the same page" do
    import([ first_raw ])
    bad = first_raw.merge("title" => "a" * 256)

    stats = import([ bad, first_raw ])

    expect(stats).to include(skipped: 1, unchanged: 1)
    expect(row_for(first_raw).title).to eq(first_raw["title"].strip)
  end

  it "records a batch summary" do
    stats = import

    batch = facts("Catalog$Imports").grep(Catalog::EventsBatchImported).last
    expect(batch.data).to eq(stats)
  end

  it "rolls back the whole page when publishing fails" do
    allow_any_instance_of(EventStore).to receive(:publish).and_raise("boom")

    expect { import }.to raise_error(RuntimeError, "boom")
    expect(Catalog::Event.count).to eq(0)
  end

  it "loads existing events in one query" do
    import
    queries = []
    counter = lambda do |*, payload|
      next if payload[:name] == "SCHEMA" || payload[:cached]

      queries << payload[:sql] if payload[:sql].match?(/SELECT .*FROM "catalog_events"/)
    end

    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { import }

    expect(queries.size).to eq(1)
  end

  it "handles an empty page" do
    expect(import([])).to eq(imported: 0, updated: 0, unchanged: 0, skipped: 0)
  end

  it "rejects a command whose events are not a list" do
    expect { bus.call(Catalog::ImportEvents.new(events: "x")) }.to raise_error(Command::Invalid)
  end
end

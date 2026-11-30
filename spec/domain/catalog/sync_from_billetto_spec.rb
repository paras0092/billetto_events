# frozen_string_literal: true

require "rails_helper"

RSpec.describe Catalog::SyncFromBilletto do
  let(:logger) { instance_double(Logger, warn: nil) }
  let(:fake) { Billetto::FakeAdapter.new }
  let(:fixture_count) do
    %w[ public_events.json public_events_page_2.json ].sum do |name|
      JSON.parse(Rails.root.join("spec/fixtures/billetto", name).read)["data"].size
    end
  end

  def raw(id) = { "id" => id, "title" => "Event #{id}", "startdate" => 3.days.from_now.utc.iso8601, "state" => "published" }
  def sync(adapter = fake, **options) = described_class.new(adapter: adapter, logger: logger, **options).call

  it "imports every page" do
    totals = sync

    expect(totals).to include(pages: 2, imported: fixture_count)
    expect(Catalog::Event.count).to eq(fixture_count)
    expect(fake.requested_cursors).to eq([ nil, "1" ])
  end

  it "adds up the stats of all pages" do
    adapter = Billetto::FakeAdapter.new(pages: [ [ raw("1"), raw("2") ], [ raw("3") ] ])

    expect(sync(adapter)).to include(imported: 3, pages: 2)
  end

  it "is idempotent across a whole sync" do
    sync

    expect(sync(Billetto::FakeAdapter.new)).to include(imported: 0, unchanged: fixture_count)
  end

  it "stops at the page limit and warns" do
    adapter = Billetto::FakeAdapter.new(pages: [ [ raw("1") ], [ raw("2") ], [ raw("3") ] ])

    totals = sync(adapter, max_pages: 2)

    expect(totals[:pages]).to eq(2)
    expect(Catalog::Event.count).to eq(2)
    expect(logger).to have_received(:warn).with(/stopped after 2 pages/)
  end

  it "keeps pages already imported when a later page fails" do
    adapter = Billetto::FakeAdapter.new(pages: [ [ raw("1"), raw("2") ], [ raw("3") ] ])
    allow(adapter).to receive(:list_events).and_call_original
    allow(adapter).to receive(:list_events).with(cursor: "1").and_raise(Billetto::Unavailable, "down")

    expect { sync(adapter) }.to raise_error(Billetto::Unavailable)
    expect(Catalog::Event.pluck(:external_id)).to contain_exactly("1", "2")
  end

  it "fails when the API repeats a cursor" do
    adapter = instance_double(Billetto::Adapter)
    allow(adapter).to receive(:list_events).and_return(Billetto::Page.new(events: [], next_cursor: "5"))

    expect { sync(adapter) }.to raise_error(Billetto::InvalidResponse, /repeated a cursor/)
  end

  it "fails when the API cycles between cursors" do
    adapter = instance_double(Billetto::Adapter)
    pages = { nil => "a", "a" => "b", "b" => "a" }
    allow(adapter).to receive(:list_events) { |cursor:| Billetto::Page.new(events: [], next_cursor: pages[cursor]) }

    expect { sync(adapter) }.to raise_error(Billetto::InvalidResponse)
  end

  it "calls Billetto outside any database transaction" do
    baseline = ApplicationRecord.connection.open_transactions
    seen = []
    allow(fake).to receive(:list_events).and_wrap_original do |original, **args|
      seen << ApplicationRecord.connection.open_transactions
      original.call(**args)
    end

    sync

    expect(seen.size).to eq(2)
    expect(seen).to all(eq(baseline))
  end
end

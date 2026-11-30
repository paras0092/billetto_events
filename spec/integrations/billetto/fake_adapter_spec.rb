# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billetto::FakeAdapter do
  subject(:fake) { described_class.new }

  let(:page_one_events) { JSON.parse(Rails.root.join("spec/fixtures/billetto/public_events.json").read)["data"] }
  let(:page_two_events) { JSON.parse(Rails.root.join("spec/fixtures/billetto/public_events_page_2.json").read)["data"] }

  it "serves the real fixture pages by default" do
    page = fake.list_events

    expect(page).to be_a(Billetto::Page)
    expect(page.events).to eq(page_one_events)
    expect(page.next_cursor).to eq("1")
  end

  it "serves the next page for its cursor" do
    page = fake.list_events(cursor: "1")

    expect(page.events).to eq(page_two_events)
    expect(page).to be_last
  end

  it "serves custom pages" do
    fake = described_class.new(pages: [ [ { "id" => "a" } ], [ { "id" => "b" } ] ])

    first = fake.list_events
    second = fake.list_events(cursor: first.next_cursor)

    expect(first.events.map { |e| e["id"] }).to eq([ "a" ])
    expect(first.next_cursor).to eq("1")
    expect(second.events.map { |e| e["id"] }).to eq([ "b" ])
    expect(second).to be_last
  end

  it "records the cursors it was asked for" do
    fake.list_events
    fake.list_events(cursor: "1")

    expect(fake.requested_cursors).to eq([ nil, "1" ])
  end

  it "raises the configured error" do
    fake.fail_with(Billetto::Unavailable.new("down"))

    expect { fake.list_events(cursor: "1") }.to raise_error(Billetto::Unavailable, "down")
    expect(fake.requested_cursors).to eq([ "1" ])
  end

  it "rejects a cursor it never issued" do
    expect { fake.list_events(cursor: "9") }.to raise_error(IndexError)
    expect { fake.list_events(cursor: "-1") }.to raise_error(IndexError)
    expect { fake.list_events(cursor: "abc") }.to raise_error(ArgumentError)
  end

  it "has the same list_events signature as the real adapter" do
    expect(described_class.instance_method(:list_events).parameters)
      .to eq(Billetto::Adapter.instance_method(:list_events).parameters)
  end

  it "serves one empty last page when given no pages" do
    page = described_class.new(pages: []).list_events

    expect(page.events).to be_empty
    expect(page).to be_last
  end
end

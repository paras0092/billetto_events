# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billetto do
  it "all errors share one base class" do
    [ Billetto::Unauthorized, Billetto::RateLimited, Billetto::Unavailable, Billetto::InvalidResponse ].each do |error|
      expect(error).to be < Billetto::Error
    end
  end

  it "the base error is a StandardError" do
    expect(Billetto::Error).to be < StandardError
  end

  it "a page with a cursor is not the last page" do
    page = Billetto::Page.new(events: [], next_cursor: "2102596")

    expect(page).not_to be_last
  end

  it "a page without a cursor is the last page" do
    expect(Billetto::Page.new(events: [], next_cursor: nil)).to be_last
    expect(Billetto::Page.new(events: [], next_cursor: "")).to be_last
  end

  it "a page is immutable" do
    page = Billetto::Page.new(events: [ { "id" => "1" } ], next_cursor: nil)

    expect(page).to be_frozen
    expect(page.events).to be_frozen
  end

  it "a page requires both attributes" do
    expect { Billetto::Page.new(events: []) }.to raise_error(ArgumentError)
  end

  it "does not freeze the array it was given" do
    events = [ { "id" => "1" } ]
    Billetto::Page.new(events: events, next_cursor: nil)

    expect(events).not_to be_frozen
 end
end

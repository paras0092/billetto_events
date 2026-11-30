# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billetto::EventMapper do
  let(:fixture_events) { JSON.parse(Rails.root.join("spec/fixtures/billetto/public_events.json").read)["data"] }
  let(:page_two_events) { JSON.parse(Rails.root.join("spec/fixtures/billetto/public_events_page_2.json").read)["data"] }
  let(:raw) { fixture_events.first }

  def map(input) = described_class.call(input)

  it "maps a real event" do
    result = map(raw)

    expect(result).to be_valid
    expect(result.attributes).to include(
      external_id: raw["id"],
      title: raw["title"].strip,
      starts_at: Time.iso8601(raw["startdate"]),
      image_url: raw["image_link"],
      url: raw["url"]
    )
    expect(result.attributes[:ends_at]).to eq(raw["enddate"] && Time.iso8601(raw["enddate"]))
  end

  it "maps every event in both real pages" do
    (fixture_events + page_two_events).each do |event|
      result = map(event)

      expect(result.errors).to be_empty, "event #{event['id']}: #{result.errors.join(', ')}"
    end
  end

  it "keeps the original payload" do
    expect(map(raw).attributes[:raw]).to eq(raw)
  end

  it "strips whitespace from text" do
    expect(map(raw.merge("title" => " Jazz ")).attributes[:title]).to eq("Jazz")
  end

  it "treats blank optional text as missing" do
    result = map(raw.merge("description" => " ", "image_link" => ""))

    expect(result.attributes[:description]).to be_nil
    expect(result.attributes[:image_url]).to be_nil
    expect(result).to be_valid
  end

  it "allows a missing end date" do
    result = map(raw.merge("enddate" => nil))

    expect(result).to be_valid
    expect(result.attributes[:ends_at]).to be_nil
  end

  it "reports a missing id" do
    result = map(raw.merge("id" => nil))

    expect(result).not_to be_valid
    expect(result.errors).to include("id is missing")
  end

  it "reports a blank title" do
    expect(map(raw.merge("title" => " ")).errors).to include("title is missing")
  end

  it "reports a start date that is not ISO 8601" do
    expect(map(raw.merge("startdate" => "next friday")).errors)
      .to include("startdate is missing or not ISO 8601")
  end

  it "reports an unparseable end date" do
    expect(map(raw.merge("enddate" => "soon")).errors).to include("enddate is not ISO 8601")
  end

  it "rejects events that are not published" do
    expect(map(raw.merge("state" => "draft")).errors)
      .to include(match(/only published events are imported/))
  end

  it "reports all problems at once" do
    expect(map(raw.merge("id" => nil, "title" => "")).errors.size).to eq(2)
  end

  it "rejects input that is not a Hash" do
    [ nil, "text" ].each do |input|
      result = map(input)

      expect(result).not_to be_valid
      expect(result.errors).to eq([ "event is not a JSON object" ])
    end
  end

  it "does not change its input" do
    frozen = raw.deep_dup.freeze

    expect { map(frozen) }.not_to raise_error
    expect(frozen).to eq(raw)
  end

  it "returns times in the app's time zone" do
    expect(map(raw).attributes[:starts_at]).to be_a(ActiveSupport::TimeWithZone)
  end

  it "rejects Unix timestamps because the API sends ISO 8601" do
    expect(map(raw.merge("startdate" => 1_906_570_800)).errors)
        .to include("startdate is missing or not ISO 8601")
  end

  it "converts a numeric id to a string" do
    expect(map(raw.merge("id" => 42)).attributes[:external_id]).to eq("42")
  end
end

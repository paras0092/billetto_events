# frozen_string_literal: true

require "rails_helper"

RSpec.describe Catalog::Event, type: :model do
  it "is valid with the factory defaults" do
    expect(build(:catalog_event)).to be_valid
  end

  it "requires an external id" do
    expect(build(:catalog_event, external_id: nil)).not_to be_valid
  end

  it "requires a title" do
    expect(build(:catalog_event, title: "")).not_to be_valid
  end

  it "limits the title to 255 characters" do
    expect(build(:catalog_event, title: "a" * 256)).not_to be_valid
  end

  it "requires a start date" do
    expect(build(:catalog_event, starts_at: nil, ends_at: nil)).not_to be_valid
  end

  it "allows a missing end date" do
    expect(build(:catalog_event, ends_at: nil)).to be_valid
  end

  it "requires the end date to be after the start date" do
    event = build(:catalog_event)
    event.ends_at = event.starts_at - 1.hour

    expect(event).not_to be_valid
    expect(event.errors[:ends_at]).to include("must be after the start date")
  end

  it "requires a unique external id" do
    create(:catalog_event, external_id: "dup")

    expect(build(:catalog_event, external_id: "dup")).not_to be_valid
  end

  it "rejects URLs that are not http(s)" do
    expect(build(:catalog_event, url: "javascript:alert(1)")).not_to be_valid
    expect(build(:catalog_event, image_url: "javascript:alert(1)//https://example.com")).not_to be_valid
  end

  it "the database rejects duplicate external ids" do
    create(:catalog_event, external_id: "dup")
    now = Time.current

    expect { described_class.insert!({ external_id: "dup", title: "x", starts_at: now, created_at: now, updated_at: now }) }
      .to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "the database rejects an end before the start" do
    event = create(:catalog_event)

    expect { event.update_columns(ends_at: event.starts_at - 1.hour) }
      .to raise_error(ActiveRecord::StatementInvalid, /catalog_events_ends_after_starts/)
  end

  it "upcoming includes running, excludes finished, sorts by start" do
    travel_to Time.zone.parse("2027-01-10 12:00") do
      create(:catalog_event, starts_at: 3.days.ago, ends_at: 1.day.ago)
      future = create(:catalog_event, starts_at: 1.day.from_now, ends_at: nil)
      running = create(:catalog_event, starts_at: 2.days.ago, ends_at: 2.days.from_now)

      expect(described_class.upcoming).to eq([ running, future ])
    end
  end
end

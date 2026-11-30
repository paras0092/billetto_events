# frozen_string_literal: true

require "rails_helper"

RSpec.describe Voting::EventVoteCount, type: :model do
  let(:event) { create(:catalog_event) }

  it "the database rejects negative counts" do
    count = described_class.create!(event: event)

    expect { count.update_columns(likes: -1) }.to raise_error(ActiveRecord::StatementInvalid)
  end

  it "the database rejects a second row for the same event" do
    described_class.create!(event: event)

    expect { described_class.create!(event: event) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "the database rejects a row for an unknown event" do
    now = Time.current

    expect { described_class.insert!({ event_id: 999_999, created_at: now, updated_at: now }) }
      .to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it "rejects negative counts in validation" do
    expect(described_class.new(event: event, dislikes: -1)).not_to be_valid
  end
end

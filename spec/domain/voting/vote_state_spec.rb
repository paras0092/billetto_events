# frozen_string_literal: true

require "rails_helper"

RSpec.describe Voting::VoteState do
  def up(previous = nil) = Voting::EventUpvoted.strict(data: { event_id: 1, user_id: "user_1", previous_vote: previous })
  def down(previous = nil) = Voting::EventDownvoted.strict(data: { event_id: 1, user_id: "user_1", previous_vote: previous })

  it "starts with no vote and version :none" do
    expect(described_class.initial).to have_attributes(vote: nil, version: :none)
  end

  it "from([]) equals initial" do
    expect(described_class.from([])).to eq(described_class.initial)
  end

  it "one upvote gives up, version 0" do
    expect(described_class.from([ up ])).to have_attributes(vote: "up", version: 0)
  end

  it "up then down gives down, version 1" do
    expect(described_class.from([ up, down("up") ])).to have_attributes(vote: "down", version: 1)
  end

  it "down, up, down gives down, version 2" do
    expect(described_class.from([ down, up("down"), down("up") ])).to have_attributes(vote: "down", version: 2)
  end

  it "raises on an unknown fact" do
    imported = Catalog::EventImported.strict(data: { event_id: 1, external_id: "1", title: "x" })

    expect { described_class.from([ imported ]) }.to raise_error(ArgumentError, /Unknown voting fact/)
  end

  it "is frozen" do
    expect(described_class.initial).to be_frozen
  end

  it "accepts any enumerable, such as an RES reader" do
    expect(described_class.from([ up ].each)).to have_attributes(vote: "up", version: 0)
  end

  it "rejects invalid values" do
    expect { described_class.new(vote: "sideways", version: 0) }.to raise_error(ArgumentError)
    expect { described_class.new(vote: nil, version: -1) }.to raise_error(ArgumentError)
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe Voting::VotePolicy do
  def state(vote) = Voting::VoteState.new(vote: vote, version: vote ? 0 : :none)
  def decide(vote, direction) = described_class.decide(state: state(vote), direction: direction, event_id: 7, user_id: "user_1")

  it "no vote + up gives EventUpvoted with no previous vote" do
    fact = decide(nil, "up")

    expect(fact).to be_a(Voting::EventUpvoted)
    expect(fact.data[:previous_vote]).to be_nil
  end

  it "no vote + down gives EventDownvoted with no previous vote" do
    fact = decide(nil, "down")

    expect(fact).to be_a(Voting::EventDownvoted)
    expect(fact.data[:previous_vote]).to be_nil
  end

  it "down + up gives EventUpvoted with previous vote down" do
    fact = decide("down", "up")

    expect(fact).to be_a(Voting::EventUpvoted)
    expect(fact.data[:previous_vote]).to eq("down")
  end

  it "up + down gives EventDownvoted with previous vote up" do
    fact = decide("up", "down")

    expect(fact).to be_a(Voting::EventDownvoted)
    expect(fact.data[:previous_vote]).to eq("up")
  end

  it "up + up does nothing" do
    expect(decide("up", "up")).to be_nil
  end

  it "down + down does nothing" do
    expect(decide("down", "down")).to be_nil
  end

  it "puts the event and user on the fact" do
    expect(decide(nil, "up").data).to include(event_id: 7, user_id: "user_1")
  end

  it "rejects an unknown direction" do
    expect { decide(nil, "sideways") }.to raise_error(ArgumentError, /sideways/)
    expect { decide("up", nil) }.to raise_error(ArgumentError)
  end

  it "accepts a symbol direction" do
    expect(decide(nil, :up)).to be_a(Voting::EventUpvoted)
  end

  it "covers exactly the allowed votes" do
    expect(described_class::FACTS.keys).to eq(Voting::VOTES)
  end
end

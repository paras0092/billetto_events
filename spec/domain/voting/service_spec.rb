# frozen_string_literal: true

require "rails_helper"

RSpec.describe Voting::Service do
  let(:bus) { Rails.configuration.command_bus }
  let(:store) { Rails.configuration.event_store }
  let(:event) { create(:catalog_event) }
  let(:user_id) { "user_2NNEqL2nrIRdJ194ndJqAHwEfxC" }

  def upvote(user = user_id, id = event.id) = bus.call(Voting::Upvote.new(event_id: id, user_id: user))
  def downvote(user = user_id, id = event.id) = bus.call(Voting::Downvote.new(event_id: id, user_id: user))
  def read(stream) = store.read.stream(stream).to_a
  def vote_facts(user = user_id) = read(Voting.vote_stream(event.id, user))

  def publish_existing_upvote
    EventStore.new.publish(
      Voting::EventUpvoted.strict(data: { event_id: event.id, user_id: user_id, previous_vote: nil }),
      expected_version: :none
    )
  end

  it "first upvote publishes EventUpvoted with no previous vote" do
    upvote

    expect(vote_facts.size).to eq(1)
    expect(vote_facts.first).to be_a(Voting::EventUpvoted)
    expect(vote_facts.first.data).to eq(event_id: event.id, user_id: user_id, previous_vote: nil)
  end

  it "links the fact into the event and user streams" do
    upvote
    id = vote_facts.first.event_id

    expect(read(Voting.event_stream(event.id)).map(&:event_id)).to eq([ id ])
    expect(read(Voting.user_stream(user_id)).map(&:event_id)).to eq([ id ])
  end

  it "records one fact when the same vote is sent twice" do
    upvote
    upvote

    expect(vote_facts.size).to eq(1)
  end

  it "records a change of vote with the previous vote" do
    upvote
    downvote

    expect(vote_facts.map(&:class)).to eq([ Voting::EventUpvoted, Voting::EventDownvoted ])
    expect(vote_facts.last.data[:previous_vote]).to eq("up")
  end

  it "rejects an unknown event and publishes nothing" do
    expect { upvote(user_id, 999_999) }.to raise_error(Command::Invalid, /does not exist/)
    expect(read(Voting.vote_stream(999_999, user_id))).to be_empty
  end

  it "rejects a blank user id" do
    expect { upvote("") }.to raise_error(Command::Invalid, /User can't be blank/)
  end

  it "rejects a user id that would break the stream name" do
    expect { upvote("user$1") }.to raise_error(Command::Invalid)
  end

  it "rejects a non-numeric event id" do
    expect { bus.call(Voting::Upvote.new(event_id: "abc", user_id: user_id)) }.to raise_error(Command::Invalid)
  end

  it "retries a real conflict and records nothing twice" do
    publish_existing_upvote
    calls = 0
    allow(Voting::VoteState).to receive(:from).and_wrap_original do |original, facts|
      calls += 1
      calls == 1 ? Voting::VoteState.initial : original.call(facts)
    end

    expect { upvote }.not_to raise_error

    expect(calls).to eq(2)
    expect(vote_facts.size).to eq(1)
  end

  it "gives up after #{described_class::MAX_ATTEMPTS} conflicts" do
    publish_existing_upvote
    allow(Voting::VoteState).to receive(:from).and_return(Voting::VoteState.initial)

    expect { upvote }.to raise_error(RubyEventStore::WrongExpectedEventVersion)
    expect(Voting::VoteState).to have_received(:from).exactly(described_class::MAX_ATTEMPTS).times
    expect(vote_facts.size).to eq(1)
  end

  it "reads facts back as voting fact classes" do
    upvote
    downvote

    expect(vote_facts).to all(be_a(Voting::EventUpvoted).or(be_a(Voting::EventDownvoted)))
    expect(vote_facts.last.data[:event_id]).to be_an(Integer)
  end

  it "lets different users vote on the same event" do
    upvote("user_a")
    downvote("user_b")

    expect(vote_facts("user_a").size).to eq(1)
    expect(vote_facts("user_b").size).to eq(1)
    expect(read(Voting.event_stream(event.id)).size).to eq(2)
  end
end

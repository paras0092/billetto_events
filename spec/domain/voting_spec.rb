# frozen_string_literal: true

require "rails_helper"

RSpec.describe Voting do
  let(:clerk_id) { "user_2NNEqL2nrIRdJ194ndJqAHwEfxC" }
  let(:data) { { event_id: 42, user_id: "user_1", previous_vote: nil } }

  it "EventUpvoted builds with valid data" do
    expect(Voting::EventUpvoted.strict(data: data).data).to eq(data)
  end

  it "EventDownvoted builds with valid data" do
    fact = Voting::EventDownvoted.strict(data: data.merge(previous_vote: "up"))

    expect(fact.data[:previous_vote]).to eq("up")
  end

  it "missing user_id raises Fact::SchemaError" do
    expect { Voting::EventUpvoted.strict(data: data.except(:user_id)) }.to raise_error(Fact::SchemaError)
  end

  it "missing event_id raises Fact::SchemaError" do
    expect { Voting::EventUpvoted.strict(data: data.except(:event_id)) }.to raise_error(Fact::SchemaError)
  end

  it "previous_vote may be nil" do
    expect { Voting::EventDownvoted.strict(data: data) }.not_to raise_error
  end

  it "uses the vote stream as the main stream, then the event and user streams" do
    fact = Voting::EventUpvoted.strict(data: data)

    expect(fact.stream_names).to eq([ "Voting$Vote$42$user_1", "Voting$Event$42", "Voting$User$user_1" ])
  end

  it "builds exact stream names for a real Clerk ID" do
    fact = Voting::EventDownvoted.strict(data: data.merge(user_id: clerk_id))

    expect(fact.stream_names).to eq([
      "Voting$Vote$42$#{clerk_id}",
      "Voting$Event$42",
      "Voting$User$#{clerk_id}"
    ])
    expect(fact.stream_names.first).to eq(described_class.vote_stream(42, clerk_id))
  end

  it "refuses user IDs that would make a stream name ambiguous" do
    expect { described_class.vote_stream(42, "user$1") }.to raise_error(ArgumentError)
    expect { described_class.user_stream(" ") }.to raise_error(ArgumentError)
  end

  it "refuses event IDs that are not positive integers" do
    [ nil, 0, -1, "42" ].each do |bad_id|
      expect { described_class.event_stream(bad_id) }.to raise_error(ArgumentError, /positive Integer/)
      expect { described_class.vote_stream(bad_id, "user_1") }.to raise_error(ArgumentError)
    end
  end

  it "shares one schema between both facts" do
    expect(Voting::EventUpvoted::SCHEMA).to equal(Voting::EventDownvoted::SCHEMA)
  end

  it "publishes into all three streams" do
    event_id = create(:catalog_event).id
    fact = Voting::EventUpvoted.strict(data: data.merge(event_id: event_id, user_id: clerk_id))
    EventStore.new.publish(fact)
    store = Rails.configuration.event_store

    [ described_class.vote_stream(event_id, clerk_id), described_class.event_stream(event_id), described_class.user_stream(clerk_id) ]
      .each do |stream|
        expect(store.read.stream(stream).map(&:event_id)).to eq([ fact.event_id ])
      end
  end

  it "is wired into ApplicationSubscriptions" do
    subscriber = ->(_fact) { }
    allow(described_class).to receive(:subscriptions).and_return(subscriber => [ Voting::EventUpvoted ])
    event_store = instance_double(RailsEventStore::JSONClient, subscribe: nil)

    ApplicationSubscriptions.new(event_store).call

    expect(event_store).to have_received(:subscribe).with(subscriber, to: [ Voting::EventUpvoted ])
  end

  it "subscribes CountVotes to both voting facts" do
    expect(described_class.subscriptions).to eq(
      Voting::CountVotes.subscriber => [ Voting::EventUpvoted, Voting::EventDownvoted ]
    )
  end

  it "rejects a String event_id in the fact" do
   expect { Voting::EventUpvoted.strict(data: data.merge(event_id: "42")) }.to raise_error(Fact::SchemaError)
  end
end

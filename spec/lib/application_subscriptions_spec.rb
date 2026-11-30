# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationSubscriptions do
  let(:event_store) { instance_double(RailsEventStore::JSONClient, subscribe: nil) }
  let(:sub_a) { ->(_fact) { } }
  let(:sub_b) { ->(_fact) { } }

  before do
    stub_const("FactA", Class.new(Fact))
    stub_const("FactB", Class.new(Fact))
  end

  it "subscribes each handler to its facts" do
    described_class.new(event_store, handlers: { sub_a => [ FactA ], sub_b => [ FactA, FactB ] }).call

    expect(event_store).to have_received(:subscribe).with(sub_a, to: [ FactA ])
    expect(event_store).to have_received(:subscribe).with(sub_b, to: [ FactA, FactB ])
  end

  it "skips handlers with no facts" do
    described_class.new(event_store, handlers: { sub_a => [], sub_b => nil }).call

    expect(event_store).not_to have_received(:subscribe)
  end

  it "subscribes the vote counts projection by default" do
    described_class.new(event_store).call

    expect(event_store).to have_received(:subscribe).once
    expect(event_store).to have_received(:subscribe)
      .with(Voting::CountVotes.subscriber, to: [ Voting::EventUpvoted, Voting::EventDownvoted ])
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe EventStore do
  subject(:store) { described_class.new }

  before do
    stub_const(
      "TwoStreamFact",
      Class.new(Fact) do
        const_set(:SCHEMA, { id: Integer }.freeze)

        def stream_names = [ "Main$#{data.fetch(:id)}", "Linked$all" ]
      end
    )
  end

  def read_stream(name)
    Rails.configuration.event_store.read.stream(name).to_a
  end

  it "publishes to the first stream and links to the others" do
    fact = store.publish(TwoStreamFact.strict(data: { id: 7 }))

    expect(read_stream("Main$7").map(&:event_id)).to eq([ fact.event_id ])
    expect(read_stream("Linked$all").map(&:event_id)).to include(fact.event_id)
  end

  it "returns the published fact" do
    fact = TwoStreamFact.strict(data: { id: 7 })

    expect(store.publish(fact)).to be(fact)
  end

  it "passes expected_version to the main stream" do
    store.publish(TwoStreamFact.strict(data: { id: 8 }), expected_version: :none)

    expect do
      store.publish(TwoStreamFact.strict(data: { id: 8 }), expected_version: :none)
    end.to raise_error(RubyEventStore::WrongExpectedEventVersion)
  end

  it "publishes with expected_version :none into an empty stream" do
    fact = store.publish(TwoStreamFact.strict(data: { id: 10 }), expected_version: :none)

    expect(read_stream("Main$10").map(&:event_id)).to eq([ fact.event_id ])
  end

  it "only locks the main stream, not the linked ones" do
    store.publish(TwoStreamFact.strict(data: { id: 11 }), expected_version: :none)

    expect { store.publish(TwoStreamFact.strict(data: { id: 12 }), expected_version: :none) }.not_to raise_error
    expect(read_stream("Linked$all").size).to be >= 2
  end

  it "delegates reads to the client" do
    store.publish(TwoStreamFact.strict(data: { id: 9 }))

    expect(store.read.stream("Main$9").to_a.size).to eq(1)
  end
end

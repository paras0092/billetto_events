# frozen_string_literal: true

# EventStore is a thin wrapper around the Rails Event Store client so code can
# publish a fact without a stream name:
#
#   event_store.publish(RfcIssued.strict(data: { ... }))
#
# The fact knows its own streams (#stream_names). The first one is the main
# stream and gets the fact; the rest get a link to the same event.
#
# This is safe because every publish runs inside the command bus transaction,
# so the fact and its links are saved together or not at all.
class EventStore
  delegate :read, :subscribe, :link, :with_metadata, :deserialize, to: :client

  def initialize(client = nil)
    @client = client
  end

  def publish(fact, expected_version: :any)
    main_stream, *linked_streams = fact.stream_names
    raise ArgumentError, "#{fact.class.name} has no stream names" if main_stream.nil?

    client.publish(fact, stream_name: main_stream, expected_version: expected_version)
    linked_streams.each do |stream_name|
      client.link(fact.event_id, stream_name: stream_name)
    end

    fact
  end

  private

  # Read lazily: initializers run alphabetically, so the app's client may not
  # exist yet when an EventStore is built. In development this also picks up
  # the new client after each code reload.
  def client
    @client || Rails.configuration.event_store
  end
end

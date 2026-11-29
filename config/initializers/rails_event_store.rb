# frozen_string_literal: true

# One shared event store client for the whole app (jsonb columns).
# Subscriptions are wired in one place: ApplicationSubscriptions.
Rails.configuration.to_prepare do
  Rails.configuration.event_store = RailsEventStore::JSONClient.new
  ApplicationSubscriptions.new(Rails.configuration.event_store).call
end

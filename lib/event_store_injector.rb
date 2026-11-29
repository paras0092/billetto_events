# frozen_string_literal: true

# Include in any command, model or handler to get an #event_store method.
module EventStoreInjector
  def event_store
    @event_store ||= EventStore.new
  end
end

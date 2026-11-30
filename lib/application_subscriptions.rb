# frozen_string_literal: true

# Wires every handler to the event store at boot (and on each reload).
# To add a module, merge its subscriptions in default_handlers:
#
#   top_level_subscriptions.merge(Voting.subscriptions).merge(Voting.subscriptions)
class ApplicationSubscriptions
  def initialize(event_store, handlers: nil)
    @event_store = event_store
    @handlers = handlers
  end

  def call
    handlers.each do |subscriber, fact_classes|
      next if fact_classes.blank?

      @event_store.subscribe(subscriber, to: fact_classes)
    end

    self
  end

  private

  def handlers
    @handlers || default_handlers
  end

  def default_handlers
     top_level_subscriptions
      .merge(Catalog.subscriptions)
      .merge(Voting.subscriptions)
  end

  def top_level_subscriptions
    {}
  end
end

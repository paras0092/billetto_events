# frozen_string_literal: true

# class EventVoteCounts
#   include Handler.async(queue: "low")
#   subscribes_to EventUpvoted
#
#   def call(fact) = ...
# end
#
# RES runs only ActiveJob subscribers after commit, so async defines
# EventVoteCounts::Job which calls the handler.
# AsyncHandler captures Rails.configuration.event_store when the Job class is
# created; reloading rebuilds both, so they stay in sync.

module Handler
  module ClassMethods
    def subscribes_to(*fact_classes)
      @subscribed_facts = subscribed_facts | fact_classes
    end

    def subscribed_facts
      @subscribed_facts || []
    end

    def subscriptions
      { subscriber => subscribed_facts }
    end
  end

  def self.async(queue: "default")
    Module.new do
      define_singleton_method(:included) do |base|
        base.extend(ClassMethods)

        job = Class.new(ApplicationJob) do
          queue_as queue
          prepend RailsEventStore::AsyncHandler

          define_method(:perform) do |fact|
            Command::Context.set(causing_fact: fact) { base.new.call(fact) }
          end
        end

        base.const_set(:Job, job)
        base.define_singleton_method(:subscriber) { job }
      end
    end
  end

  def self.sync
    Module.new do
      define_singleton_method(:included) do |base|
        base.extend(ClassMethods)

        subscriber = ->(fact) { Command::Context.set(causing_fact: fact) { base.new.call(fact) } }
        base.define_singleton_method(:subscriber) { subscriber }
      end
    end
  end
end

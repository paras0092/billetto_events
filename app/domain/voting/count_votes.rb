# frozen_string_literal: true

module Voting
  class CountVotes
    include Handler.sync
    subscribes_to EventUpvoted, EventDownvoted

    def self.deltas_for(fact)
      previous = fact.data[:previous_vote]

      case fact
      when EventUpvoted
        check_previous!(fact, previous, "down")
        { likes: 1, dislikes: previous == "down" ? -1 : 0 }
      when EventDownvoted
        check_previous!(fact, previous, "up")
        { likes: previous == "up" ? -1 : 0, dislikes: 1 }
      else
        raise ArgumentError, "CountVotes can't apply #{fact.class.name}"
      end
    end

    def self.check_previous!(fact, previous, allowed)
      return if previous.nil? || previous == allowed

      raise ArgumentError, "#{fact.class.name} #{fact.event_id} has an impossible previous_vote #{previous.inspect}"
    end
    private_class_method :check_previous!

    def call(fact)
      event_id = fact.data.fetch(:event_id)
      deltas = self.class.deltas_for(fact)

      EventVoteCount.insert({ event_id: event_id }, unique_by: :event_id)
      EventVoteCount.where(event_id: event_id).update_counters(**deltas, touch: true)
    end
  end
end

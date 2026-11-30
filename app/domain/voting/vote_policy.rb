# frozen_string_literal: true

module Voting
  class VotePolicy
    FACTS = { "up" => EventUpvoted, "down" => EventDownvoted }.freeze

    def self.decide(state:, direction:, event_id:, user_id:)
      direction = direction.to_s
      fact_class = FACTS.fetch(direction) do
        raise ArgumentError, "direction must be one of #{VOTES.join(', ')}, got #{direction.inspect}"
      end
      return if state.vote == direction

      fact_class.strict(data: { event_id: event_id, user_id: user_id, previous_vote: state.vote })
    end
  end
end

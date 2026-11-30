# frozen_string_literal: true

module Voting
  class Service
    include Command::Handler
    include EventStoreInjector

    MAX_ATTEMPTS = 3

    handles Upvote, :upvote
    handles Downvote, :downvote

    private

    def upvote(command) = vote(command.event_id, command.user_id, "up")
    def downvote(command) = vote(command.event_id, command.user_id, "down")

    def vote(event_id, user_id, direction)
      attempts = 0

      begin
        attempts += 1
        state = VoteState.from(event_store.read.stream(Voting.vote_stream(event_id, user_id)))
        fact = VotePolicy.decide(state: state, direction: direction, event_id: event_id, user_id: user_id)
        return unless fact

        ApplicationRecord.transaction(requires_new: true) do
          event_store.publish(fact, expected_version: state.version)
        end
      rescue RubyEventStore::WrongExpectedEventVersion
        retry if attempts < MAX_ATTEMPTS
        raise
      end
    end
  end
end

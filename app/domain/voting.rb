# frozen_string_literal: true

module Voting
  VOTES = %w[ up down ].freeze
  VOTE_SCHEMA = { event_id: Integer, user_id: String, previous_vote: [ String, NilClass ] }.freeze

  def self.vote_stream(event_id, user_id) = "Voting$Vote$#{safe_event_id(event_id)}$#{safe_user_id(user_id)}"
  def self.event_stream(event_id) = "Voting$Event$#{safe_event_id(event_id)}"
  def self.user_stream(user_id) = "Voting$User$#{safe_user_id(user_id)}"

  def self.safe_user_id(user_id)
    user_id = user_id.to_s
    raise ArgumentError, "user_id can't be blank" if user_id.blank?
    raise ArgumentError, "user_id can't contain $" if user_id.include?("$")

    user_id
  end

  def self.safe_event_id(event_id)
    raise ArgumentError, "event_id must be a positive Integer" unless event_id.is_a?(Integer) && event_id.positive?

    event_id
  end

  private_class_method :safe_user_id, :safe_event_id

  module VoteStreams
    def stream_names
      event_id = data.fetch(:event_id)
      user_id = data.fetch(:user_id)

      [ Voting.vote_stream(event_id, user_id), Voting.event_stream(event_id), Voting.user_stream(user_id) ]
    end
  end

  class EventUpvoted < Fact
    include VoteStreams

    SCHEMA = VOTE_SCHEMA
  end

  class EventDownvoted < Fact
    include VoteStreams

    SCHEMA = VOTE_SCHEMA
  end

  def self.subscriptions = CountVotes.subscriptions
end

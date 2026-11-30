# frozen_string_literal: true

module Voting
  VoteState = Data.define(:vote, :version) do
    def self.initial = new(vote: nil, version: :none)

    def self.from(facts)
      facts = facts.to_a
      state = facts.reduce(initial) { |current, fact| current.apply(fact) }
      state.with(version: facts.empty? ? :none : facts.size - 1)
    end

    def initialize(vote:, version:)
      raise ArgumentError, "vote must be nil or one of #{VOTES.join(', ')}" unless vote.nil? || VOTES.include?(vote)
      raise ArgumentError, "version must be :none or a non-negative Integer" unless version == :none || (version.is_a?(Integer) && version >= 0)

      super
    end

    def apply(fact)
      case fact
      when EventUpvoted then with(vote: "up")
      when EventDownvoted then with(vote: "down")
      else raise ArgumentError, "Unknown voting fact: #{fact.class.name}"
      end
    end
  end
end

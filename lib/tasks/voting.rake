# frozen_string_literal: true

namespace :voting do
  desc "Rebuild vote counts from every voting fact in the event store"
  task rebuild_counts: :environment do
    applied = 0

    ApplicationRecord.transaction do
      ApplicationRecord.connection.execute("LOCK TABLE voting_event_vote_counts IN EXCLUSIVE MODE")
      Voting::EventVoteCount.delete_all

      Rails.configuration.event_store.read.of_type([ Voting::EventUpvoted, Voting::EventDownvoted ]).each do |fact|
        Voting::CountVotes.new.call(fact)
        applied += 1
      end
    end

    puts "Rebuilt vote counts from #{applied} facts"
  end
end

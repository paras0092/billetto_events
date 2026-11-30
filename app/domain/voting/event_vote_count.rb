# frozen_string_literal: true

module Voting
  class EventVoteCount < ApplicationRecord
    self.table_name = "voting_event_vote_counts"

    belongs_to :event, class_name: "Catalog::Event"

    validates :likes, :dislikes, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  end
end

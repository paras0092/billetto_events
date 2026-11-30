# frozen_string_literal: true

module Voting
  module VoteCommand
    extend ActiveSupport::Concern

    included do
      include Command::Attributes

      attribute :event_id, :integer
      attribute :user_id, :string

      validates :user_id, presence: true, format: { without: /\$/, message: "is not a valid user id" }
      validates :event_id, numericality: { only_integer: true, greater_than: 0 }
      validate :event_must_exist
    end

    private

    def event_must_exist
      return unless event_id.is_a?(Integer) && event_id.positive?

      errors.add(:event_id, "does not exist") unless Catalog::Event.exists?(id: event_id)
    end
  end
end

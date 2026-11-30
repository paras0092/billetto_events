class CreateVotingEventVoteCounts < ActiveRecord::Migration[8.1]
  def change
    create_table :voting_event_vote_counts do |t|
      t.references :event, null: false, foreign_key: { to_table: :catalog_events }, index: { unique: true }
      t.integer :likes, null: false, default: 0
      t.integer :dislikes, null: false, default: 0

      t.timestamps
    end

    add_check_constraint :voting_event_vote_counts, "likes >= 0", name: "voting_event_vote_counts_likes_non_negative"
    add_check_constraint :voting_event_vote_counts, "dislikes >= 0",
                         name: "voting_event_vote_counts_dislikes_non_negative"
  end
end

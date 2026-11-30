# frozen_string_literal: true

require "rails_helper"
require "rake"

RSpec.describe Voting::CountVotes do
  let(:bus) { Rails.configuration.command_bus }
  let(:event) { create(:catalog_event) }

  before(:all) { Rails.application.load_tasks if Rake::Task.tasks.empty? }

  def rebuild_counts
    Rake::Task["voting:rebuild_counts"].reenable
    expect { Rake::Task["voting:rebuild_counts"].invoke }.to output(/Rebuilt vote counts/).to_stdout
  end

  def up(user, target = event) = bus.call(Voting::Upvote.new(event_id: target.id, user_id: user))
  def down(user, target = event) = bus.call(Voting::Downvote.new(event_id: target.id, user_id: user))
  def counts(target = event) = Voting::EventVoteCount.find_by(event_id: target.id)&.slice(:likes, :dislikes)&.symbolize_keys

  it "counts a first upvote" do
    up("user_a")

    expect(counts).to eq(likes: 1, dislikes: 0)
  end

  it "counts a first downvote" do
    down("user_a")

    expect(counts).to eq(likes: 0, dislikes: 1)
  end

  it "moves a vote from up to down" do
    up("user_a")
    down("user_a")

    expect(counts).to eq(likes: 0, dislikes: 1)
  end

  it "moves a vote from down to up" do
    down("user_a")
    up("user_a")

    expect(counts).to eq(likes: 1, dislikes: 0)
  end

  it "counts the same vote once" do
    up("user_a")
    up("user_a")

    expect(counts).to eq(likes: 1, dislikes: 0)
  end

  it "counts several users" do
    up("user_a")
    up("user_b")
    down("user_c")

    expect(counts).to eq(likes: 2, dislikes: 1)
  end

  it "counts events separately" do
    other = create(:catalog_event)
    up("user_a")
    down("user_a", other)

    expect(counts).to eq(likes: 1, dislikes: 0)
    expect(counts(other)).to eq(likes: 0, dislikes: 1)
  end

  it "rolls the vote back when counting fails" do
    allow(Voting::EventVoteCount).to receive(:where).and_raise("boom")

    expect { up("user_a") }.to raise_error(RuntimeError, "boom")
    expect(Rails.configuration.event_store.read.stream(Voting.vote_stream(event.id, "user_a")).to_a).to be_empty
    expect(Voting::EventVoteCount.count).to eq(0)
  end

  it "rebuilds the same counts from the facts" do
    other = create(:catalog_event)
    up("user_a")
    down("user_a")
    up("user_b")
    up("user_c", other)
    live = [ counts, counts(other) ]

    rebuild_counts

    expect([ counts, counts(other) ]).to eq(live)
  end

  it "repairs wrong counts on rebuild" do
    up("user_a")
    Voting::EventVoteCount.find_by(event_id: event.id).update_columns(likes: 99)

    rebuild_counts

    expect(counts).to eq(likes: 1, dislikes: 0)
  end

  it "rejects a fact with an impossible previous vote" do
    fact = Voting::EventUpvoted.strict(data: { event_id: event.id, user_id: "user_a", previous_vote: "up" })

    expect { described_class.deltas_for(fact) }.to raise_error(ArgumentError, /impossible/)
  end
end

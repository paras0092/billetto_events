# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Votes", type: :request do
  let(:event) { create(:catalog_event) }
  let(:user_id) { "user_2NNEqL2nrIRdJ194ndJqAHwEfxC" }
  let(:json) { { "Accept" => "application/json" } }

  before { Rails.cache.clear }

  def vote_facts(user = user_id, id = event.id) = Rails.configuration.event_store.read.stream(Voting.vote_stream(id, user)).to_a

  context "as a guest" do
    it "redirects home and records nothing" do
      post event_vote_path(event, direction: "up")

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(root_path)
      expect(vote_facts).to be_empty
    end

    it "shows the sign-in message after the redirect" do
      post event_vote_path(event, direction: "up")
      follow_redirect!

      expect(response.body).to include("Please sign in to vote.")
    end

    it "gets 401 as JSON" do
      post event_vote_path(event, direction: "up"), headers: json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  context "when signed in" do
    before { sign_in_as(user_id) }

    it "records an upvote" do
      post event_vote_path(event, direction: "up")

      expect(response).to have_http_status(:see_other)
      expect(vote_facts.map(&:class)).to eq([ Voting::EventUpvoted ])
      expect(vote_facts.first.data[:user_id]).to eq(user_id)
    end

    it "records a downvote" do
      post event_vote_path(event, direction: "down")

      expect(vote_facts.map(&:class)).to eq([ Voting::EventDownvoted ])
    end

    it "ignores a user_id sent in the params" do
      post event_vote_path(event, direction: "up"), params: { user_id: "someone_else" }

      expect(vote_facts.size).to eq(1)
      expect(vote_facts("someone_else")).to be_empty
    end

    it "records the same vote only once" do
      2.times { post event_vote_path(event, direction: "up") }

      expect(vote_facts.size).to eq(1)
    end

    it "rejects an unknown event" do
      post event_vote_path(999_999, direction: "up")
      follow_redirect!

      expect(response.body).to include(ERB::Util.html_escape("That event can't be voted on."))
      expect(vote_facts(user_id, 999_999)).to be_empty
    end

    it "returns 404 for an unknown direction" do
      post "/events/#{event.id}/votes/sideways"

      expect(response).to have_http_status(:not_found)
    end

    it "redirects back to the referring page" do
      post event_vote_path(event, direction: "up"), headers: { "HTTP_REFERER" => events_url(page: 2) }

      expect(response.location).to include("page=2")
    end

    it "does not redirect to another host" do
      post event_vote_path(event, direction: "up"), headers: { "HTTP_REFERER" => "https://evil.example/phish" }

      expect(response).to redirect_to(root_path)
    end

    it "returns 204 as JSON" do
      post event_vote_path(event, direction: "up"), headers: json

      expect(response).to have_http_status(:no_content)
    end

    it "returns 422 as JSON for an unknown event" do
      post event_vote_path(999_999, direction: "up"), headers: json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "shows a friendly message when the vote keeps conflicting" do
      allow(Rails.configuration.command_bus).to receive(:call).and_raise(RubyEventStore::WrongExpectedEventVersion)

      post event_vote_path(event, direction: "up")
      follow_redirect!

      expect(response.body).to include(ERB::Util.html_escape("Your vote couldn't be saved"))
    end

    it "returns 409 as JSON when the vote keeps conflicting" do
      allow(Rails.configuration.command_bus).to receive(:call).and_raise(RubyEventStore::WrongExpectedEventVersion)

      post event_vote_path(event, direction: "up"), headers: json

      expect(response).to have_http_status(:conflict)
    end

    it "returns 422 for a very large event id" do
      post event_vote_path(99_999_999_999_999_999_999, direction: "up"), headers: json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "limits how fast one user can vote" do
      30.times { post event_vote_path(event, direction: "up"), headers: json }
      expect(response).to have_http_status(:no_content)

      post event_vote_path(event, direction: "up"), headers: json
      expect(response).to have_http_status(:too_many_requests)
    end

    it "rate limits each user separately" do
      31.times { post event_vote_path(event, direction: "up"), headers: json }

      sign_in_as("user_other")
      post event_vote_path(event, direction: "up"), headers: json

      expect(response).to have_http_status(:no_content)
    end
  end
end

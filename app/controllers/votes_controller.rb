# frozen_string_literal: true

class VotesController < ApplicationController
  include CommandBusInjector

  COMMANDS = { "up" => Voting::Upvote, "down" => Voting::Downvote }.freeze
  RATE_LIMIT = 30

  before_action :require_authentication!
  rate_limit to: RATE_LIMIT, within: 1.minute, only: :create, by: -> { current_user_id },
           with: -> { respond(status: :too_many_requests, alert: "You're voting too fast. Please wait a moment.") }

  def create
    command = COMMANDS.fetch(params[:direction]).new(event_id: params[:event_id], user_id: current_user_id)
    command_bus.call(command)
    respond(status: :no_content)
  rescue Command::Invalid
    respond(status: :unprocessable_content, alert: "That event can't be voted on.")
  rescue RubyEventStore::WrongExpectedEventVersion
    respond(status: :conflict, alert: "Your vote couldn't be saved. Please try again.")
  end

  private

  def respond(status:, alert: nil)
    respond_to do |format|
      format.any(:html, :turbo_stream) { redirect_back_or_to root_path, alert: alert, status: :see_other }
      format.any { head status }
    end
  end
end

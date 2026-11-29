# frozen_string_literal: true

module Command
  # Per-request / per-job storage, reset by Rails after every request and job.
  # - causing_fact: set by Handler.async (Step 2.6) so new facts point back to
  #   the fact that caused them.
  # - correlation_id: set by the Correlation step while a command runs, so a
  #   command sent from inside another command keeps the same correlation id.
  class Context < ActiveSupport::CurrentAttributes
    attribute :causing_fact, :correlation_id
  end
end

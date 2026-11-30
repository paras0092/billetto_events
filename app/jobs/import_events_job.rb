# frozen_string_literal: true

class ImportEventsJob < ApplicationJob
  queue_as :default
  sidekiq_options retry: 0

  retry_on Billetto::Unavailable, Billetto::RateLimited, wait: :polynomially_longer, attempts: 5

  discard_on Billetto::Unauthorized, Billetto::InvalidResponse do |_job, error|
    Rails.logger.error("[Billetto import] #{error.class.name}: #{error.message}")
  end

  def perform
    totals = Catalog::SyncFromBilletto.new.call
    Rails.logger.info("[Billetto import] finished: #{totals}")
  end
end

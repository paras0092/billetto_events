# frozen_string_literal: true

require "rails_helper"

RSpec.describe ImportEventsJob, type: :job do
  include ActiveJob::TestHelper

  let(:billetto) { Rails.configuration.billetto }
  let(:fixture_count) do
    %w[ public_events.json public_events_page_2.json ].sum do |name|
      JSON.parse(Rails.root.join("spec/fixtures/billetto", name).read)["data"].size
    end
  end

  before { allow(Rails.logger).to receive(:error) }

  it "imports events from Billetto" do
    described_class.perform_now

    expect(Catalog::Event.count).to eq(fixture_count)
  end

  it "runs on the default queue" do
    expect(described_class.new.queue_name).to eq("default")
  end

  it "retries when Billetto is unavailable" do
    billetto.fail_with(Billetto::Unavailable.new("down"))

    expect { described_class.perform_now }.to have_enqueued_job(described_class)
  end

  it "retries when rate limited" do
    billetto.fail_with(Billetto::RateLimited.new("slow down"))

    expect { described_class.perform_now }.to have_enqueued_job(described_class)
  end

  it "discards and logs when the keys are wrong" do
    billetto.fail_with(Billetto::Unauthorized.new("bad keys"))

    expect { described_class.perform_now }.not_to have_enqueued_job(described_class)
    expect(Rails.logger).to have_received(:error).with(/Unauthorized: bad keys/)
  end

  it "discards and logs on an invalid response" do
    billetto.fail_with(Billetto::InvalidResponse.new("bad"))

    expect { described_class.perform_now }.not_to have_enqueued_job(described_class)
    expect(Rails.logger).to have_received(:error).with(/InvalidResponse: bad/)
  end

  it "lets unknown errors fail" do
    billetto.fail_with(RuntimeError.new("bug"))

    expect { described_class.perform_now }.to raise_error(RuntimeError, "bug")
  end

  it "leaves retries to ActiveJob, not Sidekiq" do
    expect(described_class.get_sidekiq_options["retry"]).to eq(0)
  end
end

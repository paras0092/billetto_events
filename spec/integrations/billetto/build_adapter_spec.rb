# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Billetto.build_adapter" do
  let(:logger) { instance_double(Logger, warn: nil) }
  let(:keys) { { "BILLETTO_API_KEY_ID" => "key", "BILLETTO_API_SECRET" => "secret" } }

  def env(name) = ActiveSupport::EnvironmentInquirer.new(name)

  it "uses the fake adapter in tests" do
    expect(Billetto.build_adapter(rails_env: env("test"), env: {})).to be_a(Billetto::FakeAdapter)
  end

  it "uses the real adapter when keys are set" do
    expect(Billetto.build_adapter(rails_env: env("production"), env: keys)).to be_a(Billetto::Adapter)
  end

  it "falls back to the fake in development without keys" do
    adapter = Billetto.build_adapter(rails_env: env("development"), env: {}, logger: logger)

    expect(adapter).to be_a(Billetto::FakeAdapter)
    expect(logger).to have_received(:warn).with(/Billetto keys missing/)
  end

  it "refuses to boot in production without keys" do
    expect { Billetto.build_adapter(rails_env: env("production"), env: {}) }.to raise_error(KeyError)
  end

  it "requires both keys" do
    expect { Billetto.build_adapter(rails_env: env("production"), env: keys.except("BILLETTO_API_SECRET")) }
      .to raise_error(KeyError)
  end

  it "treats blank keys as missing" do
    blank = { "BILLETTO_API_KEY_ID" => "", "BILLETTO_API_SECRET" => " " }

    expect { Billetto.build_adapter(rails_env: env("production"), env: blank) }.to raise_error(KeyError)
  end

  it "the test suite uses a fresh fake" do
    expect(Rails.configuration.billetto).to be_a(Billetto::FakeAdapter)
    expect(Rails.configuration.billetto.requested_cursors).to be_empty
  end
end

# frozen_string_literal: true

RSpec.configure do |config|
  config.before do
    Rails.configuration.billetto = Billetto::FakeAdapter.new
  end
end

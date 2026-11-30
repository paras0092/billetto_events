# frozen_string_literal: true

Rails.configuration.to_prepare do
  next if ENV["SECRET_KEY_BASE_DUMMY"].present?

  Rails.configuration.billetto = Billetto.build_adapter
end

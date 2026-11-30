# frozen_string_literal: true

# The command bus is the single entry point for every state change.
# Handlers for plain (non-executable) commands are registered here.
Rails.configuration.to_prepare do
  Rails.configuration.command_bus = Command::Bus.new
    .register_handler(Catalog::Service.new)
    .register_handler(Voting::Service.new)
end

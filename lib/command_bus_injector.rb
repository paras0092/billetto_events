# frozen_string_literal: true

# Include in controllers and jobs to get a #command_bus method.
module CommandBusInjector
  def command_bus
    Rails.configuration.command_bus
  end
end

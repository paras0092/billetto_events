# frozen_string_literal: true

module Command
  # Emits "command.billetto_events" around the whole command (commit included).
  # If the command raises, ActiveSupport adds :exception to the payload, so
  # subscribers can count failures too.
  class Instrumentation
    EVENT_NAME = "command.billetto_events"

    def initialize(next_step)
      @next_step = next_step
    end

    def call(command)
      ActiveSupport::Notifications.instrument(EVENT_NAME, command: command.class.name) do
        @next_step.call(command)
      end
    end
  end
end

# frozen_string_literal: true

module Command
  # The single entry point for running a command. A chain of responsibility:
  # Validation -> Instrumentation -> Transaction -> Correlation -> Dispatcher.
  # Every step returns what the next one returns, so #call gives back the
  # command's result.
  #
  #   bus = Command::Bus.new.register_handler(Catalog::Service.new)
  #   bus.call(Catalog::ImportEvents.new(events: page.events))
  class Bus
    def initialize(event_store: EventStore.new)
      @dispatcher = Dispatcher.new
      @chain =
        Validation.new(
          Instrumentation.new(
            Transaction.new(
              Correlation.new(@dispatcher, event_store: event_store)
            )
          )
        )
    end

    def register(command_class, handler)
      @dispatcher.register(command_class, handler)
      self
    end

    def register_handler(handler)
      handler.class.handled_commands.each do |command_class|
        register(command_class, handler)
      end
      self
    end

    def call(command)
      @chain.call(command)
    end
  end
end

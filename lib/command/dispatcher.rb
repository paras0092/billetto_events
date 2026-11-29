# frozen_string_literal: true

module Command
  # End of the chain: runs executable commands, sends plain ones to their handler.
  class Dispatcher
    UnregisteredCommand = Class.new(StandardError)

    def initialize
      @handlers = {}
    end

    def register(command_class, handler)
      if @handlers.key?(command_class)
        raise ArgumentError, "#{command_class.name} already registered to #{@handlers[command_class].class.name}"
      end

      @handlers[command_class] = handler
    end

    def call(command)
      return command.call if command.is_a?(Executable)

      handler = @handlers.fetch(command.class) do
        raise UnregisteredCommand, "No handler registered for #{command.class.name}"
      end

      handler.handle(command)
    end
  end
end

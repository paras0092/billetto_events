# frozen_string_literal: true

module Command
  # First step: bad input never opens a database transaction.
  class Validation
    def initialize(next_step)
      @next_step = next_step
    end

    def call(command)
      raise Invalid, command if command.invalid?

      @next_step.call(command)
    end
  end
end

# frozen_string_literal: true

module Command
  # Makes each command all-or-nothing: records and facts commit together or
  # roll back together. RES queues async handlers only after the commit.
  # A command sent from inside another command joins the outer transaction.
  class Transaction
    def initialize(next_step)
      @next_step = next_step
    end

    def call(command)
      ApplicationRecord.transaction { @next_step.call(command) }
    end
  end
end

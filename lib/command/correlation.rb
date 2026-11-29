# frozen_string_literal: true

module Command
  # Stamps every fact published inside the command with:
  # - correlation_id: groups everything caused by one user action or job
  # - causation_id:   the fact that directly triggered this command (if any)
  class Correlation
    def initialize(next_step, event_store:)
      @next_step = next_step
      @event_store = event_store
    end

    def call(command)
      current = metadata

      Context.set(correlation_id: current.fetch(:correlation_id)) do
        @event_store.with_metadata(current) { @next_step.call(command) }
      end
    end

    private

    def metadata
      fact = Context.causing_fact

      if fact
        {
          correlation_id: fact.correlation_id || fact.event_id,
          causation_id: fact.event_id
        }
      else
        # Reuse the outer command's id when commands are nested, otherwise
        # start a new one shared by every fact of this command.
        { correlation_id: Context.correlation_id || SecureRandom.uuid }
      end
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe Command::Bus do
  subject(:bus) { described_class.new }

  before do
    stub_const(
      "PingHappened",
      Class.new(Fact) do
        const_set(:SCHEMA, { name: String }.freeze)

        def stream_names = [ "Ping$#{data.fetch(:name)}" ]
      end
    )

    stub_const(
      "Ping",
      Class.new do
        include Command::Executable
        include EventStoreInjector

        attribute :name, :string
        validates :name, presence: true

        def call
          2.times { event_store.publish(PingHappened.strict(data: { name: name })) }
          :pong
        end
      end
    )

    stub_const(
      "FailingPing",
      Class.new do
        include Command::Executable
        include EventStoreInjector

        def call
          event_store.publish(PingHappened.strict(data: { name: "rolled-back" }))
          raise "boom"
        end
      end
    )

    # Edge case: a command sent from inside another command.
    stub_const(
      "OuterPing",
      Class.new do
        include Command::Executable
        include EventStoreInjector
        include CommandBusInjector

        def call
          event_store.publish(PingHappened.strict(data: { name: "outer" }))
          command_bus.call(Ping.new(name: "inner"))
        end
      end
    )

    stub_const("Hello", Class.new { include Command::Attributes })

    stub_const(
      "HelloService",
      Class.new do
        include Command::Handler

        handles Hello, :hello

        private def hello(_command) = :handled
      end
    )
  end

  def facts_in(stream) = Rails.configuration.event_store.read.stream(stream).to_a

  it "runs an executable command and returns its result" do
    expect(bus.call(Ping.new(name: "a"))).to eq(:pong)
  end

  it "rejects an invalid command before running it" do
    expect { bus.call(Ping.new(name: "")) }
      .to raise_error(Command::Invalid, /Name can't be blank/)
    expect(facts_in("Ping$")).to be_empty
  end

  it "rolls back everything when the command fails" do
    expect { bus.call(FailingPing.new) }.to raise_error(RuntimeError, "boom")
    expect(facts_in("Ping$rolled-back")).to be_empty
  end

  it "gives all facts of one command the same correlation id" do
    bus.call(Ping.new(name: "b"))

    ids = facts_in("Ping$b").map(&:correlation_id)
    expect(ids.size).to eq(2)
    expect(ids.uniq.size).to eq(1)
    expect(ids.first).not_to be_nil
  end

  it "gives each command its own correlation id" do
    bus.call(Ping.new(name: "e"))
    bus.call(Ping.new(name: "f"))

    expect(facts_in("Ping$e").first.correlation_id)
      .not_to eq(facts_in("Ping$f").first.correlation_id)
  end

  it "sets causation from the fact that triggered the command" do
    cause = PingHappened.strict(data: { name: "cause" })
    Rails.configuration.event_store.publish(cause, stream_name: "Causes")
    stored = Rails.configuration.event_store.read.event(cause.event_id)

    Command::Context.set(causing_fact: stored) { bus.call(Ping.new(name: "c")) }

    fact = facts_in("Ping$c").first
    expect(fact.causation_id).to eq(stored.event_id)
    expect(fact.correlation_id).to eq(stored.correlation_id || stored.event_id)
  end

  it "keeps the outer correlation id for nested commands" do
    bus.call(OuterPing.new)

    outer_id = facts_in("Ping$outer").first.correlation_id
    expect(facts_in("Ping$inner").map(&:correlation_id)).to all(eq(outer_id))
  end

  it "does not leak the correlation id after the command finishes" do
    bus.call(Ping.new(name: "g"))

    expect(Command::Context.correlation_id).to be_nil
  end

  it "dispatches plain commands to their registered handler" do
    bus.register_handler(HelloService.new)

    expect(bus.call(Hello.new)).to eq(:handled)
  end

  it "raises for a plain command without a handler" do
    expect { bus.call(Hello.new) }
      .to raise_error(Command::Dispatcher::UnregisteredCommand, /No handler registered for Hello/)
  end

  it "refuses to register two handlers for the same command" do
    bus.register_handler(HelloService.new)

    expect { bus.register_handler(HelloService.new) }
      .to raise_error(ArgumentError, /Hello already registered/)
  end

  it "returns itself from register_handler so calls can be chained" do
    expect(bus.register_handler(HelloService.new)).to be(bus)
  end

  it "publishes an instrumentation event" do
    payloads = []
    callback = ->(*args) { payloads << args.last }

    ActiveSupport::Notifications.subscribed(callback, Command::Instrumentation::EVENT_NAME) do
      bus.call(Ping.new(name: "d"))
    end

    expect(payloads.map { |payload| payload[:command] }).to eq([ "Ping" ])
  end

  it "reports failures in the instrumentation payload" do
    payloads = []
    callback = ->(*args) { payloads << args.last }

    ActiveSupport::Notifications.subscribed(callback, Command::Instrumentation::EVENT_NAME) do
      expect { bus.call(FailingPing.new) }.to raise_error("boom")
    end

    expect(payloads.first[:exception]).to eq([ "RuntimeError", "boom" ])
  end
end

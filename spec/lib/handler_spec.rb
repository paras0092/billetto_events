# frozen_string_literal: true

require "rails_helper"

RSpec.describe Handler, type: :job do
  include ActiveJob::TestHelper

  let(:bus) { Command::Bus.new }
  let(:event_store) { Rails.configuration.event_store }
  let(:unsubscribers) { [] }

  before do
    stub_const("PingHappened", Class.new(Fact) do
      const_set(:SCHEMA, { name: String }.freeze)

      def stream_names = [ "Ping$#{data.fetch(:name)}" ]
    end)

    stub_const("Ping", Class.new do
      include Command::Executable
      include EventStoreInjector

      attribute :name, :string

      def call
        event_store.publish(PingHappened.strict(data: { name: name }))
      end
    end)

    stub_const("FailingPing", Class.new do
      include Command::Executable
      include EventStoreInjector

      def call
        event_store.publish(PingHappened.strict(data: { name: "failed" }))
        raise "boom"
      end
    end)

    stub_const("AsyncPingHandler", Class.new do
      include Handler.async(queue: "low")
      subscribes_to PingHappened

      def self.calls = (@calls ||= [])

      def call(fact)
        self.class.calls << [ fact.data[:name], Command::Context.causing_fact&.event_id ]
      end
    end)

    stub_const("SyncPingHandler", Class.new do
      include Handler.sync
      subscribes_to PingHappened

      def self.calls = (@calls ||= [])

      def call(fact)
        self.class.calls << [ fact.data[:name], Command::Context.causing_fact&.event_id ]
      end
    end)
  end

  after { unsubscribers.each(&:call) }

  def subscribe(handler)
    unsubscribers << event_store.subscribe(handler.subscriber, to: handler.subscribed_facts)
  end

  it "creates a named job class" do
    expect(AsyncPingHandler::Job.name).to eq("AsyncPingHandler::Job")
    expect(AsyncPingHandler::Job).to be < ApplicationJob
  end

  it "puts the job on the given queue" do
    expect(AsyncPingHandler::Job.queue_name).to eq("low")
  end

  it "lists its subscriptions" do
    expect(AsyncPingHandler.subscriptions).to eq(AsyncPingHandler::Job => [ PingHappened ])
  end

  it "does not run the handler before the transaction commits" do
    subscribe(AsyncPingHandler)

    expect { bus.call(Ping.new(name: "a")) }.to have_enqueued_job(AsyncPingHandler::Job)
    expect(AsyncPingHandler.calls).to be_empty
  end

  it "runs the handler after commit with the fact" do
    subscribe(AsyncPingHandler)

    perform_enqueued_jobs { bus.call(Ping.new(name: "b")) }

    expect(AsyncPingHandler.calls.first.first).to eq("b")
  end

  it "sets the causing fact while the handler runs" do
    subscribe(AsyncPingHandler)

    perform_enqueued_jobs { bus.call(Ping.new(name: "b")) }

    fact = event_store.read.stream("Ping$b").first
    expect(AsyncPingHandler.calls.first.last).to eq(fact.event_id)
    expect(Command::Context.causing_fact).to be_nil
  end

  it "does not run the handler when the command fails" do
    subscribe(AsyncPingHandler)

    perform_enqueued_jobs do
      expect { bus.call(FailingPing.new) }.to raise_error(RuntimeError, "boom")
    end

    expect(AsyncPingHandler.calls).to be_empty
    expect(performed_jobs).to be_empty
  end

  it "sync handler runs inside the transaction" do
    subscribe(SyncPingHandler)

    bus.call(Ping.new(name: "c"))

    expect(SyncPingHandler.calls.first.first).to eq("c")
    expect(enqueued_jobs).to be_empty
  end

  it "sync subscriber is a callable" do
    expect(SyncPingHandler.subscriber).to respond_to(:call)
    expect(SyncPingHandler.subscriber).to be(SyncPingHandler.subscriber)
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe Command do
  before do
    stub_const(
      "Greet",
      Class.new do
        include Command::Attributes

        attribute :name, :string
        validates :name, presence: true
      end
    )

    stub_const(
      "Wave",
      Class.new do
        include Command::Attributes
      end
    )

    stub_const(
      "GreetingService",
      Class.new do
        include Command::Handler

        handles Greet, :greet

        private def greet(command) = "Hello #{command.name}"
      end
    )

    stub_const(
      "OtherService",
      Class.new do
        include Command::Handler

        handles Wave, :wave

        private def wave(_command) = "*waves*"
      end
    )

    stub_const(
      "Shout",
      Class.new do
        include Command::Executable
      end
    )
  end

  it "casts attributes and validates" do
    command = Greet.new(name: "")

    expect(command.valid?).to be(false)
    expect(command.errors[:name]).to be_present
    expect(Greet.new(name: 42).name).to eq("42")
  end

  it "handler runs the mapped method" do
    expect(GreetingService.new.handle(Greet.new(name: "Paras"))).to eq("Hello Paras")
  end

  it "handler lists the commands it handles" do
    expect(GreetingService.handled_commands).to eq([ Greet ])
  end

  it "handlers keep separate registries" do
    expect(OtherService.handled_commands).to eq([ Wave ])
  end

  it "handler rejects commands it doesn't handle" do
    expect { GreetingService.new.handle(Wave.new) }
      .to raise_error(ArgumentError, /does not handle Wave/)
  end

  it "Executable without call raises" do
    expect { Shout.new.call }.to raise_error(NotImplementedError)
  end

  it "Invalid explains what's wrong" do
    command = Greet.new(name: "")
    command.valid?
    error = Command::Invalid.new(command)

    expect(error.message).to match(/Greet is invalid: Name can't be blank/)
    expect(error.command).to be(command)
  end

  it "handlers keep separate registries" do
    expect(GreetingService.handled_commands).to eq([ Greet ])
    expect(OtherService.handled_commands).to eq([ Wave ])
  end

  it "Executable commands get typed attributes and validations" do
    stub_const("Ping", Class.new do
        include Command::Executable
        attribute :count, :integer
    end)

    expect(Ping.new(count: "3").count).to eq(3)
    expect(Ping.new).to respond_to(:valid?)
  end
end

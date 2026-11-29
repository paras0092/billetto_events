# frozen_string_literal: true

require "rails_helper"

RSpec.describe Fact do
  before do
    stub_const(
      "TestFact",
      Class.new(Fact) do
        const_set(:SCHEMA, { id: Integer, note: [ String, NilClass ] }.freeze)

        def stream_names = [ "Test$#{data.fetch(:id)}" ]
      end
    )
  end

  it "builds a fact when the data matches the schema" do
    fact = TestFact.strict(data: { id: 1, note: nil })

    expect(fact.data).to eq({ id: 1, note: nil })
  end

  it "rejects missing keys" do
    expect { TestFact.strict(data: { id: 1 }) }
      .to raise_error(Fact::SchemaError, /missing keys/)
  end

  it "rejects unknown keys" do
    expect { TestFact.strict(data: { id: 1, note: "x", extra: true }) }
      .to raise_error(Fact::SchemaError, /unknown keys/)
  end

  it "rejects values of the wrong type" do
    expect { TestFact.strict(data: { id: "1", note: "x" }) }
      .to raise_error(Fact::SchemaError, /id must be Integer/)
  end

  it "requires subclasses to define stream_names" do
    stub_const(
      "NoStreamFact",
      Class.new(Fact) do
        const_set(:SCHEMA, {}.freeze)
      end
    )

    expect { NoStreamFact.strict(data: {}).stream_names }
      .to raise_error(NotImplementedError)
  end

  it "accepts any of the allowed types" do
    fact = TestFact.strict(data: { id: 1, note: "hello" })

    expect(fact.data[:note]).to eq("hello")
    end

    it "rejects data that is not a Hash" do
    expect { TestFact.strict(data: nil) }
        .to raise_error(Fact::SchemaError, /data must be a Hash/)
    end

    it "requires subclasses to define SCHEMA" do
    stub_const("NoSchemaFact", Class.new(Fact))

    expect { NoSchemaFact.strict(data: {}) }
        .to raise_error(NotImplementedError, /must define SCHEMA/)
    end
end

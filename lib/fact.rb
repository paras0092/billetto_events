# frozen_string_literal: true

# Fact is the base class for domain events. Each subclass declares a SCHEMA
# (key => class, or array of classes for optional values) and #stream_names.
# Build facts with .strict so bad data fails when the fact is created, not
# later in a projection or handler.
#
#   class OrderPlaced < Fact
#     SCHEMA = { order_id: Integer, note: [String, NilClass] }.freeze
#     def stream_names = ["Order$#{data.fetch(:order_id)}"]
#   end
#
#   OrderPlaced.strict(data: { order_id: 1, note: nil })
class Fact < RubyEventStore::Event
  class SchemaError < ArgumentError; end

  class << self
    def strict(data:, metadata: {})
      validate_schema!(data)
      new(data: data, metadata: metadata)
    end

    private

    def validate_schema!(data)
      raise SchemaError, "#{name}: data must be a Hash" unless data.is_a?(Hash)

      schema = fetch_schema

      missing = schema.keys - data.keys
      raise SchemaError, "#{name}: missing keys #{missing.inspect}" if missing.any?

      unknown = data.keys - schema.keys
      raise SchemaError, "#{name}: unknown keys #{unknown.inspect}" if unknown.any?

      schema.each do |key, types|
        allowed = Array(types)
        value = data[key]
        next if allowed.any? { |type| value.is_a?(type) }

        raise SchemaError,
              "#{name}: #{key} must be #{allowed.map(&:name).join(' or ')}, got #{value.class.name}"
      end
    end

    def fetch_schema
        raise NotImplementedError, "#{name} must define SCHEMA" unless const_defined?(:SCHEMA)

        const_get(:SCHEMA)
    end
  end

  def stream_names
    raise NotImplementedError, "#{self.class.name} must define #stream_names"
  end
end

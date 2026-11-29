# frozen_string_literal: true

# Commands are requests to change something, in two styles:
# - Executable: the command runs itself. Use for simple work with few dependencies.
# - Command + Handler: the command only carries data and a service object does
#   the work. Use when the work needs injected dependencies or shared code.
#
#   class Voting::Upvote                       # Executable
#     include Command::Executable
#     attribute :event_id, :integer
#     def call = ...
#   end
#
#   class Catalog::Service                     # Handler
#     include Command::Handler
#     handles Catalog::ImportEvents, :import_events
#   end
module Command
  # Raised by the bus's Validation step. Keeps the command so callers can read
  # error.command.errors.
  class Invalid < StandardError
    attr_reader :command

    def initialize(command)
      @command = command
      super("#{command.class.name} is invalid: #{command.errors.full_messages.to_sentence}")
    end
  end

  # Typed attributes, validations and a keyword constructor via ActiveModel.
  module Attributes
    extend ActiveSupport::Concern

    included do
      include ActiveModel::Model
      include ActiveModel::Attributes
    end
  end

  # A command that runs itself. The Dispatcher calls #call directly.
  module Executable
    extend ActiveSupport::Concern

    included do
      include Command::Attributes
    end

    def call
      raise NotImplementedError, "#{self.class.name} must implement #call"
    end
  end

  # A service object that handles one or more commands with private methods.
  module Handler
    extend ActiveSupport::Concern

    included do
      class_attribute :command_handlers, instance_writer: false, default: {}
    end

    class_methods do
      # merge builds a new hash, so each class gets its own registry instead of
      # mutating the shared default.
      def handles(command_class, method_name)
        self.command_handlers = command_handlers.merge(command_class => method_name)
      end

      def handled_commands
        command_handlers.keys
      end
    end

    def handle(command)
      method_name = command_handlers.fetch(command.class) do
        raise ArgumentError, "#{self.class.name} does not handle #{command.class.name}"
      end

      send(method_name, command)
    end
  end
end

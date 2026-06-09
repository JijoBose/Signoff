# frozen_string_literal: true

module Signoff
  # Base class for every error raised by the gem. Rescue this to catch any
  # approval-workflow specific failure.
  class Error < StandardError; end

  # Raised while building a workflow definition with the DSL when the
  # definition is invalid (duplicate states, unknown transition targets,
  # missing initial state, ...).
  class DefinitionError < Error; end

  # Raised at runtime when a transition is not permitted by the workflow
  # definition (no edge from the current state, ambiguous target, rejecting a
  # finalized record, ...).
  class InvalidTransitionError < Error; end

  # Raised when an authorization guard declared via +allow_transition+ rejects
  # the acting user (or when a user is required but none was supplied).
  class UnauthorizedError < Error; end

  # Raised when a model has +include Signoff+ but never declared an
  # +signoff do ... end+ block.
  class NotConfiguredError < Error; end

  # Raised when the workflowable table is missing the state column the workflow
  # expects (run +rails g signoff:model NAME+ or add it yourself).
  class MissingColumnError < Error; end
end

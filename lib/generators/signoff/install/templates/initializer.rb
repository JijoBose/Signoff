# frozen_string_literal: true

Signoff.configure do |config|
  # The model that represents the acting user (referenced by Event#user).
  config.user_class = "User"

  # Persist the request IP address on each event. Populate
  # Signoff::Current.ip_address (e.g. by including
  # Signoff::Controller in ApplicationController) for this to take
  # effect.
  config.track_ip_addresses = false

  # Persist the request User-Agent on each event.
  config.store_user_agent = false

  # Default column used to store the current state on workflowable models.
  # Override per-model with `signoff(column: :workflow_state)`.
  config.default_state_column = :approval_state

  # Validate the whole record before writing the state column on a transition.
  # Leave false so unrelated validation errors never block a transition.
  config.validate_on_transition = false

  # :dependent strategy for the events association. Audit rows are immutable by
  # default, so use :delete_all or :nullify (not :destroy).
  config.dependent = :delete_all

  # Set to false to allow events to be updated/destroyed through ActiveRecord.
  # config.immutable_events = true
end

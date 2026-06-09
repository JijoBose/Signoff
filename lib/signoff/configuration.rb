# frozen_string_literal: true

module Signoff
  # Global, mutable configuration for the gem. Access via
  # +Signoff.configuration+ or set it inside an initializer:
  #
  #   Signoff.configure do |config|
  #     config.user_class          = "User"
  #     config.track_ip_addresses  = true
  #     config.store_user_agent    = true
  #   end
  class Configuration
    # String name of the model that represents the acting user. Resolved
    # lazily so the constant does not have to be loaded at boot.
    attr_accessor :user_class

    # When true, the +ip_address+ captured in Signoff::Current (or
    # passed explicitly) is persisted on every event.
    attr_accessor :track_ip_addresses

    # When true, the +user_agent+ captured in Signoff::Current (or
    # passed explicitly) is persisted on every event.
    attr_accessor :store_user_agent

    # Default column used to store the current state on workflowable models.
    # Overridable per-model via +signoff(column: :foo)+.
    attr_accessor :default_state_column

    # Physical table name backing Signoff::Event.
    attr_accessor :event_table_name

    # When true the workflowable record is fully validated before its state
    # column is written. When false (the default) only the state column is
    # updated, so unrelated validation errors never block a transition.
    attr_accessor :validate_on_transition

    # +:dependent+ strategy for the events association. Because audit rows are
    # immutable by default, use an SQL-level strategy (+:delete_all+ or
    # +:nullify+) rather than +:destroy+, which instantiates and would be
    # blocked by the read-only guard.
    attr_accessor :dependent

    # When true (the default) persisted events are read-only: they cannot be
    # updated or destroyed through ActiveRecord, guaranteeing an immutable
    # audit trail. Set to false to allow +:destroy+ as a dependent strategy.
    attr_accessor :immutable_events

    def initialize
      @user_class            = "User"
      @track_ip_addresses    = false
      @store_user_agent      = false
      @default_state_column  = :approval_state
      @event_table_name      = "signoff_events"
      @validate_on_transition = false
      @dependent             = :delete_all
      @immutable_events      = true
    end

    # Resolve the configured user class constant. Returns nil when the constant
    # cannot be loaded (e.g. in a library context with no User model).
    def user_model
      return nil if user_class.nil?

      user_class.to_s.constantize
    rescue NameError
      nil
    end
  end
end

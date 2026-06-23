# frozen_string_literal: true

require "active_support/concern"

module Signoff
  # The behaviour mixed into ActiveRecord models via +include Signoff+.
  # It provides the +signoff+ class macro, the transition methods
  # (+submit!+, +approve!+, +reject!+), state predicates, query scopes and the
  # audit-trail helpers.
  module Model
    extend ActiveSupport::Concern

    included do
      class_attribute :signoff_definition,
                      instance_accessor: false,
                      default: nil

      after_initialize :_set_initial_approval_state, if: :new_record?
    end

    class_methods do
      # Declare the workflow for this model.
      #
      #   signoff do
      #     state :draft
      #     state :approved
      #     transition :draft, to: :approved
      #   end
      #
      # +column+ overrides the state column for this model (defaults to
      # +Signoff.configuration.default_state_column+).
      def signoff(column: nil, &block)
        raise DefinitionError, "signoff requires a block" unless block

        definition = Signoff::Definition.new(
          state_column: column || Signoff.configuration.default_state_column
        )
        Signoff::DSL.new(definition).instance_eval(&block)
        definition.validate!
        self.signoff_definition = definition

        has_many :signoff_events,
                 -> { order(created_at: :asc, id: :asc) },
                 as: :workflowable,
                 class_name: "Signoff::Event",
                 inverse_of: :workflowable,
                 dependent: Signoff.configuration.dependent

        _define_signoff_predicates(definition)
        _define_signoff_actions(definition)
        definition
      end

      # The definition, raising a friendly error if the macro was never called.
      def signoff_definition!
        signoff_definition ||
          raise(NotConfiguredError,
                "#{name} includes Signoff but never declared an " \
                "`signoff do ... end` block")
      end

      def signoff_column
        signoff_definition!.state_column
      end

      def signoff_states
        signoff_definition!.states
      end

      # --- query scopes --------------------------------------------------

      # Records currently in any of the given states.
      def in_state(*names)
        where(signoff_column => names.flatten.map(&:to_s))
      end

      # Records that reached a successful terminal state.
      def approved
        in_state(*signoff_definition!.approval_terminal_states)
      end

      # Records in the reject state.
      def rejected
        reject_state = signoff_definition!.reject_state
        reject_state ? in_state(reject_state) : none
      end

      # Records that are neither approved nor rejected (still in flight). A
      # custom-action off-ramp that loops back (e.g. +changes_requested+) counts
      # as in flight; one that terminates (e.g. +cancelled+) counts as finalized.
      def pending
        finalized = signoff_definition!.finalized_states.map(&:to_s)
        finalized.empty? ? all : where.not(signoff_column => finalized)
      end

      def _define_signoff_predicates(definition)
        reserved = %i[approved rejected pending]
        definition.states.each do |state|
          next if reserved.include?(state)

          predicate = "#{state}?"
          next if method_defined?(predicate) || private_method_defined?(predicate)

          define_method(predicate) { current_state == state }
        end
      end

      # For each declared custom action, generate a +name!+ transition method
      # and a +can_name?+ predicate, mirroring the built-in approve!/can_approve?.
      def _define_signoff_actions(definition)
        definition.action_names.each do |name|
          bang = "#{name}!"
          unless method_defined?(bang) || private_method_defined?(bang)
            define_method(bang) do |user: nil, comment: nil, metadata: {},
                                    ip_address: nil, user_agent: nil|
              _perform_action!(name, user: user, comment: comment, metadata: metadata,
                                     ip_address: ip_address, user_agent: user_agent)
            end
          end

          predicate = "can_#{name}?"
          next if method_defined?(predicate) || private_method_defined?(predicate)

          define_method(predicate) { |user = nil| _can_perform_action?(name, user) }
        end
      end
    end

    # --- state -----------------------------------------------------------

    # The current workflow state as a Symbol.
    def current_state
      definition = self.class.signoff_definition!
      _ensure_state_column!(definition)
      value = self[definition.state_column]
      (value.presence || definition.initial_state).to_sym
    end

    def approved?
      self.class.signoff_definition!
          .approval_terminal_states.include?(current_state)
    end

    def rejected?
      current_state == self.class.signoff_definition!.reject_state
    end

    def pending?
      !self.class.signoff_definition!.finalized_states.include?(current_state)
    end

    # --- transitions -----------------------------------------------------

    # Advance the record forward and record a "submit" event. Conventionally
    # used for the initial submission out of the draft state.
    def submit!(user: nil, comment: nil, metadata: {}, to: nil,
                ip_address: nil, user_agent: nil)
      _advance!(action: "submit", to: to, user: user, comment: comment,
                metadata: metadata, ip_address: ip_address, user_agent: user_agent)
    end

    # Advance the record forward and record an "approve" event.
    def approve!(user: nil, comment: nil, metadata: {}, to: nil,
                 ip_address: nil, user_agent: nil)
      _advance!(action: "approve", to: to, user: user, comment: comment,
                metadata: metadata, ip_address: ip_address, user_agent: user_agent)
    end

    # Move the record to the configured reject state and record a "reject"
    # event.
    def reject!(user: nil, comment: nil, metadata: {},
                ip_address: nil, user_agent: nil)
      definition = self.class.signoff_definition!
      unless definition.reject_state
        raise InvalidTransitionError,
              "no reject state configured for #{self.class.name}"
      end

      from = current_state
      raise InvalidTransitionError, "record is already rejected" if from == definition.reject_state
      if definition.approval_terminal_states.include?(from)
        raise InvalidTransitionError,
              "cannot reject a finalized record (state: #{from})"
      end

      _perform_transition!(action: "reject", from: from,
                           to: definition.reject_state, user: user,
                           comment: comment, metadata: metadata,
                           ip_address: ip_address, user_agent: user_agent)
    end

    # --- authorization predicates ---------------------------------------

    def can_approve?(user = nil)
      definition = self.class.signoff_definition!
      from = current_state
      # A no-argument approve! only proceeds when exactly one forward
      # transition exists (zero => terminal, many => ambiguous).
      return false unless definition.forward_targets(from).size == 1

      _guard_satisfied?(from, user || Signoff::Current.user)
    end

    def can_reject?(user = nil)
      definition = self.class.signoff_definition!
      return false unless definition.reject_state

      from = current_state
      return false if from == definition.reject_state ||
                      definition.approval_terminal_states.include?(from)

      _guard_satisfied?(from, user || Signoff::Current.user)
    end

    # --- audit helpers ---------------------------------------------------

    # The full, chronologically ordered event history (preloadable via
    # +includes(:signoff_events)+ to avoid N+1 queries).
    def workflow_history
      signoff_events
    end

    def last_approval
      _latest_event(conditions: { action: "approve" }) { |e| e.action == "approve" }
    end

    def last_rejection
      _latest_event(conditions: { action: "reject" }) { |e| e.action == "reject" }
    end

    # The user that moved the record into a successful terminal state.
    def approved_by
      states = self.class.signoff_definition!
                   .approval_terminal_states.map(&:to_s)
      return nil if states.empty?

      _latest_event(conditions: { to_state: states }) do |e|
        states.include?(e.to_state)
      end&.user
    end

    private

    def _set_initial_approval_state
      definition = self.class.signoff_definition
      return unless definition

      column = definition.state_column
      return unless self.class.table_exists?
      return unless self.class.column_names.include?(column.to_s)
      return if self[column].present?

      self[column] = definition.initial_state.to_s
    end

    def _advance!(action:, to:, user:, comment:, metadata:, ip_address:, user_agent:)
      definition = self.class.signoff_definition!
      from = current_state
      target = definition.next_state(from, to: to)
      _perform_transition!(action: action, from: from, to: target, user: user,
                           comment: comment, metadata: metadata,
                           ip_address: ip_address, user_agent: user_agent)
    end

    # Drive a declared custom action: validate the current state is a permitted
    # source, then record an event whose action is the verb name verbatim.
    def _perform_action!(name, user:, comment:, metadata:, ip_address:, user_agent:)
      definition = self.class.signoff_definition!
      spec = definition.action_for(name)
      unless spec
        raise InvalidTransitionError, "no action #{name.inspect} declared for #{self.class.name}"
      end

      from = current_state
      allowed = definition.action_allowed_from(name)
      unless allowed.include?(from)
        raise InvalidTransitionError,
              "cannot #{name} from #{from.inspect} " \
              "(allowed from: #{allowed.inspect})"
      end

      _perform_transition!(action: name.to_s, from: from, to: spec[:to], user: user,
                           comment: comment, metadata: metadata,
                           ip_address: ip_address, user_agent: user_agent)
    end

    def _can_perform_action?(name, user)
      definition = self.class.signoff_definition!
      return false unless definition.action_for(name)
      return false unless definition.action_allowed_from(name).include?(current_state)

      _guard_satisfied?(current_state, user || Signoff::Current.user)
    end

    def _perform_transition!(action:, from:, to:, user:, comment:, metadata:,
                             ip_address:, user_agent:)
      if new_record?
        raise InvalidTransitionError,
              "persist #{self.class.name} before transitioning it"
      end

      definition = self.class.signoff_definition!
      column = definition.state_column
      user ||= Signoff::Current.user
      _authorize_transition!(from: from, user: user)

      event = nil
      wrote = false
      begin
        self.class.transaction do
          # Serialize concurrent transitions on this row with SELECT ... FOR
          # UPDATE on just the state column, then re-assert the precondition
          # against the locked value (the column is the single source of truth)
          # so two racing approvals cannot both win. This locks without reloading
          # the record, preserving in-memory/association state.
          locked = self.class.where(self.class.primary_key => id).lock(true).pick(column)
          actual = locked.presence&.to_s || definition.initial_state.to_s
          unless actual == from.to_s
            raise InvalidTransitionError,
                  "#{self.class.name} state changed concurrently " \
                  "(expected #{from}, was #{actual})"
          end

          _run_before_callbacks(definition, from, to)
          _write_state!(definition, to)
          wrote = true
          event = _build_event(action: action, from: from, to: to, user: user,
                               comment: comment, metadata: metadata,
                               ip_address: ip_address, user_agent: user_agent)
          event.save!
        end
      rescue StandardError
        # Undo the optimistic in-memory state write if the transaction rolled
        # back after we had already changed it.
        self[column] = from.to_s if wrote
        raise
      end

      _track_persisted_event(event)
      _run_after_callbacks(definition, event)
      event
    end

    def _write_state!(definition, to)
      column = definition.state_column
      if Signoff.configuration.validate_on_transition
        self[column] = to.to_s
        save!
      else
        updates = { column => to.to_s }
        updates[:updated_at] = Time.current if self.class.column_names.include?("updated_at")
        update_columns(updates)
      end
    end

    def _authorize_transition!(from:, user:)
      guard = self.class.signoff_definition!.guard_for(from)
      return true unless guard

      if user.nil?
        raise UnauthorizedError,
              "a user is required to perform a transition from #{from}"
      end

      unless _call_guard(guard, user)
        raise UnauthorizedError,
              "user is not authorized to transition from #{from}"
      end

      true
    end

    def _guard_satisfied?(from, user)
      guard = self.class.signoff_definition!.guard_for(from)
      return true unless guard
      return false if user.nil?

      !!_call_guard(guard, user)
    rescue StandardError
      false
    end

    def _call_guard(guard, user)
      arity = guard.arity
      if arity == 2 || arity <= -2
        guard.call(user, self)
      else
        guard.call(user)
      end
    end

    def _build_event(action:, from:, to:, user:, comment:, metadata:,
                     ip_address:, user_agent:)
      configuration = Signoff.configuration
      attributes = {
        action: action.to_s,
        from_state: from&.to_s,
        to_state: to.to_s,
        comment: comment,
        metadata: metadata || {}
      }
      attributes[:user_id] = _user_identifier(user) unless user.nil?

      if configuration.track_ip_addresses
        ip = ip_address || Signoff::Current.ip_address
        attributes[:ip_address] = ip unless ip.nil?
      end

      if configuration.store_user_agent
        agent = user_agent || Signoff::Current.user_agent
        attributes[:user_agent] = agent unless agent.nil?
      end

      # Built standalone (not via the association) so a rolled-back transaction
      # never leaves a phantom event in a loaded association cache.
      Signoff::Event.new(attributes.merge(workflowable: self))
    end

    def _user_identifier(user)
      user.respond_to?(:id) ? user.id : user
    end

    # Keep a loaded association cache consistent after a successful commit so
    # read-after-write on a preloaded record stays correct.
    def _track_persisted_event(event)
      association = self.association(:signoff_events)
      association.add_to_target(event) if association.loaded?
    end

    # Return the most recent matching event. Uses the in-memory collection when
    # the association is already loaded (so +includes(:signoff_events)+
    # eliminates N+1 queries), otherwise issues a targeted query.
    def _latest_event(conditions:, &predicate)
      association = self.association(:signoff_events)
      if association.loaded?
        association.target.select(&predicate).max_by { |e| [e.created_at, e.id] }
      else
        signoff_events
          .where(conditions)
          .reorder(created_at: :desc, id: :desc)
          .first
      end
    end

    def _run_before_callbacks(definition, from, to)
      definition.before_callbacks.each do |callback|
        _invoke_callback(callback, [self, from, to])
      end
    end

    def _run_after_callbacks(definition, event)
      definition.after_callbacks.each do |callback|
        _invoke_callback(callback, [self, event])
      end
    end

    def _invoke_callback(callback, args)
      if callback.arity.negative?
        callback.call(*args)
      else
        callback.call(*args.first(callback.arity))
      end
    end

    def _ensure_state_column!(definition)
      column = definition.state_column.to_s
      return if self.class.column_names.include?(column)

      raise MissingColumnError,
            "#{self.class.name} is missing the #{column.inspect} state column. " \
            "Run `rails g signoff:model #{self.class.name}` or add a " \
            "string column named #{column.inspect}."
    end
  end
end

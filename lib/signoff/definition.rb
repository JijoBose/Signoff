# frozen_string_literal: true

module Signoff
  # Immutable-once-validated description of a model's workflow: its states, the
  # allowed forward transitions, the reject state, authorization guards and
  # lifecycle callbacks. Built by Signoff::DSL and stored on the model
  # class as +signoff_definition+.
  class Definition
    attr_reader :states, :transitions, :authorizations,
                :before_callbacks, :after_callbacks, :state_column
    attr_writer :initial_state

    def initialize(state_column: :approval_state)
      @states           = []
      @transitions      = {} # from(Symbol) => [to(Symbol), ...]
      @authorizations   = {} # from(Symbol) => callable guard
      @before_callbacks = []
      @after_callbacks  = []
      @initial_state    = nil
      @reject_state     = nil
      @state_column     = state_column.to_sym
    end

    # --- builders (called by the DSL) ------------------------------------

    def add_state(name)
      name = name.to_sym
      raise DefinitionError, "duplicate state #{name.inspect}" if @states.include?(name)

      @states << name
    end

    def add_transition(from, to)
      from = from.to_sym
      Array(to).each do |target|
        target = target.to_sym
        @transitions[from] ||= []
        @transitions[from] << target unless @transitions[from].include?(target)
      end
    end

    def add_authorization(from, guard)
      @authorizations[from.to_sym] = guard
    end

    def reject_state=(name)
      @reject_state = name&.to_sym
    end

    attr_reader :reject_state

    # --- queries ---------------------------------------------------------

    def initial_state
      @initial_state || @states.first
    end

    # Targets reachable from +state+ via a declared forward transition.
    def forward_targets(state)
      @transitions[state.to_sym] || []
    end

    # States with no outgoing forward transition.
    def terminal_states
      @states.reject { |s| forward_targets(s).any? }
    end

    # Terminal states that represent successful completion (everything that is
    # terminal except the reject state).
    def approval_terminal_states
      terminal_states - [reject_state].compact
    end

    def guard_for(state)
      @authorizations[state.to_sym]
    end

    # Resolve the next state when advancing forward from +from+. +to+ may be
    # supplied to disambiguate when several forward transitions exist.
    def next_state(from, to: nil)
      from = from.to_sym
      targets = forward_targets(from)

      if to
        to = to.to_sym
        return to if targets.include?(to)

        raise InvalidTransitionError,
              "no transition declared from #{from.inspect} to #{to.inspect}"
      end

      case targets.size
      when 0
        raise InvalidTransitionError,
              "no forward transition declared from #{from.inspect}"
      when 1
        targets.first
      else
        raise InvalidTransitionError,
              "ambiguous transition from #{from.inspect}; pass to: " \
              "(one of #{targets.inspect})"
      end
    end

    # --- validation ------------------------------------------------------

    def validate!
      raise DefinitionError, "no states have been defined" if @states.empty?

      validate_initial_state!
      validate_transitions!
      validate_reject_state!
      validate_authorizations!
      self
    end

    private

    def validate_initial_state!
      raise DefinitionError, "an initial state is required" if initial_state.nil?
      return if @states.include?(initial_state)

      raise DefinitionError,
            "initial state #{initial_state.inspect} is not a declared state"
    end

    def validate_transitions!
      @transitions.each do |from, targets|
        unless @states.include?(from)
          raise DefinitionError,
                "transition from undeclared state #{from.inspect}"
        end

        targets.each do |target|
          next if @states.include?(target)

          raise DefinitionError,
                "transition to undeclared state #{target.inspect}"
        end
      end
    end

    def validate_reject_state!
      return if reject_state.nil? || @states.include?(reject_state)

      raise DefinitionError,
            "reject state #{reject_state.inspect} is not a declared state"
    end

    def validate_authorizations!
      @authorizations.each_key do |state|
        next if @states.include?(state)

        raise DefinitionError,
              "allow_transition references undeclared state #{state.inspect}"
      end
    end
  end
end

# frozen_string_literal: true

module Signoff
  # Immutable-once-validated description of a model's workflow: its states, the
  # allowed forward transitions, the reject state, authorization guards and
  # lifecycle callbacks. Built by Signoff::DSL and stored on the model
  # class as +signoff_definition+.
  class Definition
    # Built-in verbs that own their own transition methods on the model; a
    # custom +action+ may not reuse these names.
    RESERVED_ACTIONS = %i[submit approve reject].freeze

    attr_reader :states, :transitions, :authorizations,
                :before_callbacks, :after_callbacks, :state_column, :actions
    attr_writer :initial_state

    def initialize(state_column: :approval_state)
      @states           = []
      @transitions      = {} # from(Symbol) => [to(Symbol), ...]
      @authorizations   = {} # from(Symbol) => callable guard
      @actions          = {} # name(Symbol) => { to: Symbol, from: [Symbol]|nil }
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
      Array(from).each do |source|
        source = source.to_sym
        Array(to).each do |target|
          target = target.to_sym
          @transitions[source] ||= []
          @transitions[source] << target unless @transitions[source].include?(target)
        end
      end
    end

    def add_authorization(from, guard)
      @authorizations[from.to_sym] = guard
    end

    # Register a named custom action: a guarded "side transition" that moves a
    # record to +to+ and records an event whose +action+ is the name verbatim.
    # Like +reject+, the target is NOT a forward transition, so it never makes
    # +approve!+ ambiguous. +from+ limits the source states (defaults to every
    # non-finalized state except the target itself).
    def add_action(name, to:, from: nil)
      name = name.to_sym
      raise DefinitionError, "duplicate action #{name.inspect}" if @actions.key?(name)
      raise DefinitionError, "action #{name.inspect} requires a :to state" if to.nil?

      @actions[name] = {
        to: to.to_sym,
        from: from.nil? ? nil : Array(from).map(&:to_sym)
      }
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

    # Terminal states that represent successful completion: terminal via the
    # forward flow and not reachable only as an off-ramp (reject or a custom
    # action target). This keeps +approved?+ true for genuine end states only.
    def approval_terminal_states
      terminal_states - [reject_state].compact - action_target_states
    end

    # Every state that ends the workflow: successful terminals, the reject
    # state, and any custom-action target that has no forward transition out
    # (e.g. a +cancel+ action's +cancelled+ state). Off-ramp targets that loop
    # back (e.g. +changes_requested+ -> re-submit) stay in flight, not finalized.
    def finalized_states
      terminal_action_targets = action_target_states.select { |s| forward_targets(s).empty? }
      (approval_terminal_states + [reject_state].compact + terminal_action_targets).uniq
    end

    # The distinct set of states reachable via custom actions.
    def action_target_states
      @actions.values.map { |spec| spec[:to] }.uniq
    end

    def action_names
      @actions.keys
    end

    def action_for(name)
      @actions[name.to_sym]
    end

    # States a custom action may be invoked from. An explicit +from:+ wins;
    # otherwise any non-finalized state except the action's own target.
    def action_allowed_from(name)
      spec = @actions.fetch(name.to_sym)
      return spec[:from] if spec[:from]

      states - finalized_states - [spec[:to]]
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
      validate_actions!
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

    def validate_actions!
      @actions.each do |name, spec|
        if RESERVED_ACTIONS.include?(name)
          raise DefinitionError,
                "action #{name.inspect} is reserved; #{name}! is a built-in verb"
        end

        unless @states.include?(spec[:to])
          raise DefinitionError,
                "action #{name.inspect} targets undeclared state #{spec[:to].inspect}"
        end

        next unless spec[:from]

        spec[:from].each do |from|
          next if @states.include?(from)

          raise DefinitionError,
                "action #{name.inspect} references undeclared from-state #{from.inspect}"
        end
      end
    end
  end
end

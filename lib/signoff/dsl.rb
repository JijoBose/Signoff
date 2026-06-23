# frozen_string_literal: true

module Signoff
  # The receiver for the +signoff do ... end+ block. Every method
  # here mutates the Signoff::Definition it was built with.
  #
  #   signoff do
  #     state :draft
  #     state :manager_review
  #     state :approved
  #     state :rejected
  #
  #     initial_state :draft
  #
  #     transition :draft,           to: :manager_review
  #     transition :manager_review,  to: :approved
  #
  #     reject_to :rejected
  #
  #     allow_transition :manager_review do |user|
  #       user.manager?
  #     end
  #
  #     after_transition do |record, event|
  #       WorkflowNotificationJob.perform_later(record.id, event.id)
  #     end
  #   end
  class DSL
    def initialize(definition)
      @definition = definition
    end

    # Declare a state. Pass +initial: true+ to mark it as the starting state
    # (equivalent to a separate +initial_state+ call).
    def state(name, initial: false)
      @definition.add_state(name)
      @definition.initial_state = name if initial
    end

    # Declare several states at once: +states :draft, :review, :approved+.
    def states(*names)
      names.flatten.each { |name| state(name) }
    end

    # Explicitly set the starting state. Defaults to the first declared state.
    def initial_state(name)
      @definition.initial_state = name
    end

    # Declare a forward transition. Both +from+ and +to+ accept a single state
    # or an array, so several source states can share one forward edge
    # (e.g. +transition [:draft, :rejected], to: :review+).
    def transition(from, to:)
      @definition.add_transition(from, to)
    end

    # The state a record moves to when +reject!+ is called.
    def reject_to(state)
      @definition.reject_state = state
    end

    # Declare a named custom action. It generates a +name!+ transition method
    # and a +can_name?+ predicate on the model, records an event whose +action+
    # is the name verbatim, and is authorized by the same +allow_transition+
    # guard as the source state. Like +reject+, the target is a side-transition
    # (never a forward edge), so +approve!+ stays unambiguous. This is the
    # extension point for modelling any workflow verb beyond submit/approve/reject.
    #
    #   action :request_changes, from: :pending_review, to: :changes_requested
    #   action :cancel,          to: :cancelled            # from any in-flight state
    #
    # +from+ is optional and may be a single state or an array; when omitted the
    # action is allowed from every non-finalized state except its own target.
    def action(name, to:, from: nil)
      @definition.add_action(name, to: to, from: from)
    end

    # Authorize transitions out of +from_state+. The block receives the acting
    # user (and optionally the record) and must return a truthy value to allow
    # the transition.
    #
    #   allow_transition :finance_review do |user, record|
    #     user.finance_team? && record.amount <= user.approval_limit
    #   end
    def allow_transition(from_state, &block)
      raise DefinitionError, "allow_transition requires a block" unless block

      @definition.add_authorization(from_state, block)
    end

    # Run +block+ inside the transition's transaction, before the state column
    # is written. Receives +(record, from_state, to_state)+.
    def before_transition(&block)
      raise DefinitionError, "before_transition requires a block" unless block

      @definition.before_callbacks << block
    end

    # Run +block+ after the transition's transaction commits. Receives
    # +(record, event)+. The created event is already persisted, so this is the
    # right place to enqueue jobs or send mail.
    def after_transition(&block)
      raise DefinitionError, "after_transition requires a block" unless block

      @definition.after_callbacks << block
    end
  end
end

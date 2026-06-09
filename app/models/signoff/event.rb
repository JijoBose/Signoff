# frozen_string_literal: true

module Signoff
  # The immutable audit record written for every workflow transition.
  #
  # Columns: workflowable (polymorphic), user_id, action, from_state, to_state,
  # comment, metadata (jsonb), ip_address, user_agent, created_at.
  class Event < ActiveRecord::Base
    self.table_name = Signoff.configuration.event_table_name

    # Explicitly required (independent of the host's
    # +belongs_to_required_by_default+ setting) so every audit row is anchored
    # to its subject.
    belongs_to :workflowable, polymorphic: true,
                              inverse_of: :signoff_events,
                              optional: false
    belongs_to :user,
               class_name: (Signoff.configuration.user_class || "User").to_s,
               optional: true

    validates :action, presence: true
    validates :to_state, presence: true

    scope :chronological, -> { order(created_at: :asc, id: :asc) }
    scope :recent,        -> { order(created_at: :desc, id: :desc) }
    scope :with_action,   ->(action) { where(action: action.to_s) }
    scope :approvals,     -> { with_action("approve") }
    scope :rejections,    -> { with_action("reject") }

    # Audit rows are append-only. Once persisted they cannot be modified or
    # destroyed through ActiveRecord unless +config.immutable_events+ is false.
    def readonly?
      return super unless Signoff.configuration.immutable_events

      persisted? || super
    end
  end
end

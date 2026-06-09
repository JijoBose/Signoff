# frozen_string_literal: true

# An expense report that flows through a three-stage approval workflow:
#
#   draft -> manager_review -> finance_review -> approved
#                       \__________ reject_to ________/-> rejected
#
# The current state lives in the `approval_state` column (the source of truth
# for the `.approved` / `.pending` / `.rejected` scopes); every transition also
# appends an immutable Signoff::Event to the audit log.
class ExpenseReport < ApplicationRecord
  include Signoff

  signoff do
    state :draft
    state :manager_review
    state :finance_review
    state :approved
    state :rejected

    initial_state :draft

    transition :draft,          to: :manager_review
    transition :manager_review, to: :finance_review
    transition :finance_review, to: :approved

    reject_to :rejected

    # Guards are keyed by the FROM state (the state the record is in when the
    # action is taken). Only a manager can move a report out of manager_review.
    allow_transition :manager_review do |user|
      user.manager?
    end

    # Only a member of the finance team can move a report out of finance_review.
    allow_transition :finance_review do |user|
      user.finance_team?
    end

    # Runs after the transition commits, with the persisted event. The right
    # place to enqueue notifications / mail.
    after_transition do |record, event|
      WorkflowNotificationJob.perform_later(record.id, event.id)
    end
  end
end

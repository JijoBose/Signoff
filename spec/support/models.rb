# frozen_string_literal: true

class User < ActiveRecord::Base
  def manager?
    manager
  end

  def finance_team?
    finance_team
  end
end

# Canonical linear workflow with authorization and lifecycle callbacks.
class ExpenseReport < ActiveRecord::Base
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

    allow_transition :manager_review do |user|
      user.manager?
    end

    allow_transition :finance_review do |user|
      user.finance_team?
    end

    before_transition do |record, from, to|
      BeforeTransitionSpy.record(record, from, to)
    end

    after_transition do |record, event|
      AfterTransitionSpy.record(record, event)
    end
  end
end

# Custom state column, no authorization.
class LeaveRequest < ActiveRecord::Base
  include Signoff

  signoff(column: :workflow_state) do
    state :pending
    state :approved
    state :rejected

    transition :pending, to: :approved

    reject_to :rejected
  end
end

# Branching workflow + a guard that receives the record (arity 2).
class Document < ActiveRecord::Base
  include Signoff

  signoff do
    state :draft
    state :review_a
    state :review_b
    state :published
    state :rejected

    transition :draft, to: %i[review_a review_b]
    transition :review_a, to: :published
    transition :review_b, to: :published

    reject_to :rejected

    allow_transition :review_a do |user, record|
      user.manager? && !record.title.to_s.empty?
    end
  end
end

# Custom actions: a three-way decision (approve / reject / request_changes)
# whose off-ramp loops back via re-submission, plus a terminal off-ramp
# (cancel) to exercise finalized-state classification and the implicit
# (no +from:+) allowed-source default.
class Article < ActiveRecord::Base
  include Signoff

  signoff do
    states :draft, :in_review, :approved, :rejected, :changes_requested, :cancelled

    transition %i[draft rejected changes_requested], to: :in_review
    transition :in_review, to: :approved

    reject_to :rejected

    action :request_changes, from: :in_review, to: :changes_requested
    action :cancel, to: :cancelled

    allow_transition :in_review do |user|
      user.manager?
    end
  end
end

# Has a validation; used to exercise validate_on_transition and rollback.
class StrictReport < ActiveRecord::Base
  include Signoff

  validates :title, presence: true

  signoff do
    state :draft
    state :approved
    transition :draft, to: :approved
  end
end

# Callbacks with arity 0 / splat.
class CallbackDoc < ActiveRecord::Base
  include Signoff

  signoff do
    state :draft
    state :done
    transition :draft, to: :done

    before_transition do |*|
      CallbackCounter.bump_before
    end

    after_transition do
      CallbackCounter.bump_after
    end
  end
end

# Includes the concern but never declares a workflow.
class Widget < ActiveRecord::Base
  include Signoff
end

# Declares a workflow but the table lacks the state column.
class NoColumn < ActiveRecord::Base
  self.table_name = "no_columns"

  include Signoff

  signoff do
    state :draft
    state :approved
    transition :draft, to: :approved
  end
end

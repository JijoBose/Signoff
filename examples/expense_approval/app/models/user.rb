# frozen_string_literal: true

# The acting user referenced by Signoff::Event (config.user_class).
#
# Authorization in the workflow is driven by the boolean `manager` and
# `finance_team` columns, surfaced through the `manager?` / `finance_team?`
# helpers that the `allow_transition` guards call.
class User < ApplicationRecord
  has_many :signoff_events,
           class_name: "Signoff::Event",
           dependent: :nullify

  def manager?
    manager
  end

  def finance_team?
    finance_team
  end
end

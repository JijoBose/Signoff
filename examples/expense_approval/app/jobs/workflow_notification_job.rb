# frozen_string_literal: true

# Enqueued by ExpenseReport's `after_transition` callback for every transition.
#
# It is intentionally passed the record id and the event id (not the objects)
# so it serializes cleanly onto any ActiveJob backend. In a real app this is
# where you would deliver ActionMailer mail, push to Slack, etc. Here it just
# logs a human-readable line describing what happened.
class WorkflowNotificationJob < ApplicationJob
  queue_as :default

  def perform(record_id, event_id)
    event = Signoff::Event.find_by(id: event_id)
    return unless event

    actor = event.user&.name || "system"
    subject = "#{event.workflowable_type}##{record_id}"
    transition = [event.from_state, event.to_state].compact.join(" -> ")
    comment = event.comment.present? ? %( ("#{event.comment}")) : ""

    Rails.logger.info(
      "[WorkflowNotificationJob] #{subject}: #{actor} performed " \
      "#{event.action} (#{transition})#{comment}"
    )
  end
end

# frozen_string_literal: true

# End-to-end demonstration of the signoff gem.
#
# Run it with:
#
#   bin/rails runner script/demo.rb
#
# It (1) walks a fresh expense report all the way from draft to approved using
# the correctly-authorized users at each stage, printing the current state and
# the audit history, then (2) shows an unauthorized attempt and a rejection.

def line(char = "-")
  puts char * 72
end

def show_history(report)
  puts "  current_state: #{report.current_state.inspect} " \
       "(approved?=#{report.approved?} pending?=#{report.pending?} rejected?=#{report.rejected?})"
  puts "  workflow_history:"
  report.workflow_history.each do |event|
    actor = event.user&.name || "system"
    from = event.from_state || "(initial)"
    comment = event.comment.present? ? %( -> "#{event.comment}") : ""
    puts "    #{event.created_at.strftime('%H:%M:%S')}  #{actor.ljust(16)} " \
         "#{event.action.ljust(8)} #{from} => #{event.to_state}#{comment}"
  end
end

# --- look up the seeded actors ---------------------------------------------
employee = User.find_by!(name: "Erin Employee")
manager  = User.find_by!(name: "Marvin Manager")
finance  = User.find_by!(name: "Fiona Finance")

line("=")
puts "APPROVAL WORKFLOW DEMO 1: a full draft -> approved happy path"
line("=")

report = ExpenseReport.create!(title: "Team Offsite Lunch", amount: 480)
puts "Created ##{report.id} #{report.title.inspect} ($#{report.amount})"
show_history(report)

# draft -> manager_review. The guard is on the FROM state, and `draft` has no
# guard, so anyone (here the submitting employee) may submit.
line
puts "employee submits the report (draft -> manager_review)"
report.submit!(user: employee, comment: "Please review my offsite lunch expense.")
show_history(report)

# manager_review -> finance_review. Guard requires user.manager?.
line
puts "manager approves (manager_review -> finance_review)"
report.approve!(user: manager, comment: "Looks reasonable, sending to finance.")
show_history(report)

# finance_review -> approved. Guard requires user.finance_team?.
line
puts "finance approves (finance_review -> approved)"
report.approve!(user: finance, comment: "Within budget. Approved.")
show_history(report)

line
puts "last_approval by: #{report.last_approval&.user&.name.inspect}"
puts "approved_by:      #{report.approved_by&.name.inspect}"
puts "ExpenseReport.approved count: #{ExpenseReport.approved.count}"
puts "ExpenseReport.pending  count: #{ExpenseReport.pending.count}"

line("=")
puts "APPROVAL WORKFLOW DEMO 2: authorization + rejection"
line("=")

report2 = ExpenseReport.create!(title: "First-Class Flight Upgrade", amount: 4_200)
report2.submit!(user: employee, comment: "Requesting an upgrade.")
puts "Created ##{report2.id} #{report2.title.inspect}, now in #{report2.current_state.inspect}"

# The employee is NOT a manager, so they cannot advance manager_review.
line
puts "employee (not a manager) tries to approve manager_review..."
puts "  can_approve?(employee) = #{report2.can_approve?(employee)}"
begin
  report2.approve!(user: employee)
rescue Signoff::UnauthorizedError => e
  puts "  raised Signoff::UnauthorizedError: #{e.message}"
end

# A manager rejects it instead.
line
puts "manager rejects the report (manager_review -> rejected)"
puts "  can_reject?(manager) = #{report2.can_reject?(manager)}"
report2.reject!(user: manager, comment: "Upgrade not approved under current policy.")
show_history(report2)

line
puts "last_rejection comment: #{report2.last_rejection&.comment.inspect}"
puts "ExpenseReport.rejected count: #{ExpenseReport.rejected.count}"
puts "ExpenseReport.in_state(:rejected) ids: #{ExpenseReport.in_state(:rejected).pluck(:id).inspect}"

line("=")
puts "Done. Every transition above also enqueued WorkflowNotificationJob"
puts "(run inline), whose log lines appear interleaved with this output."
line("=")

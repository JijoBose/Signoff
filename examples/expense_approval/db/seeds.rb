# frozen_string_literal: true

# Idempotent seed data: one employee, one manager, one finance reviewer, and a
# sample expense report sitting in its initial `draft` state.
employee = User.find_or_create_by!(name: "Erin Employee") do |u|
  u.manager = false
  u.finance_team = false
end

manager = User.find_or_create_by!(name: "Marvin Manager") do |u|
  u.manager = true
  u.finance_team = false
end

finance = User.find_or_create_by!(name: "Fiona Finance") do |u|
  u.manager = false
  u.finance_team = true
end

report = ExpenseReport.find_or_create_by!(title: "Q2 Conference Travel") do |r|
  r.amount = 1_250
end

puts "Seeded:"
puts "  Employee: #{employee.name} (manager=#{employee.manager?}, finance_team=#{employee.finance_team?})"
puts "  Manager:  #{manager.name} (manager=#{manager.manager?})"
puts "  Finance:  #{finance.name} (finance_team=#{finance.finance_team?})"
puts "  Report:   #{report.title} ($#{report.amount}) - state: #{report.current_state}"

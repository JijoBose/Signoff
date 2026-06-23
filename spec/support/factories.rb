# frozen_string_literal: true

FactoryBot.define do
  factory :user do
    sequence(:name) { |n| "User #{n}" }
    role { "employee" }

    factory :manager do
      role { "manager" }
      manager { true }
    end

    factory :finance_user do
      role { "finance" }
      finance_team { true }
    end
  end

  factory :expense_report do
    sequence(:title) { |n| "Expense Report ##{n}" }
    amount { 100 }
  end

  factory :leave_request do
    reason { "Vacation" }
  end

  factory :document do
    sequence(:title) { |n| "Document ##{n}" }
  end

  factory :article do
    sequence(:title) { |n| "Article ##{n}" }
  end
end

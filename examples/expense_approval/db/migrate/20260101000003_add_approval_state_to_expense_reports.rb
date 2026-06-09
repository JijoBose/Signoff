# frozen_string_literal: true

# Generated in a real app by `rails g signoff:model ExpenseReport`.
# Adds the indexed state column that backs the workflow's current state.
class AddApprovalStateToExpenseReports < ActiveRecord::Migration[8.0]
  def change
    add_column :expense_reports, :approval_state, :string,
               null: false, default: "draft"
    add_index :expense_reports, :approval_state
  end
end

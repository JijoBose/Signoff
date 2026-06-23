# frozen_string_literal: true

ActiveRecord::Schema.verbose = false

ActiveRecord::Schema.define do
  create_table :users, force: true do |t|
    t.string  :name
    t.string  :role
    t.boolean :manager, null: false, default: false
    t.boolean :finance_team, null: false, default: false
    t.timestamps
  end

  create_table :expense_reports, force: true do |t|
    t.string  :title
    t.integer :amount
    t.string  :approval_state
    t.timestamps
  end

  create_table :leave_requests, force: true do |t|
    t.string :reason
    t.string :workflow_state
    t.timestamps
  end

  create_table :documents, force: true do |t|
    t.string :title
    t.string :approval_state
    t.timestamps
  end

  create_table :articles, force: true do |t|
    t.string :title
    t.string :approval_state
    t.timestamps
  end

  create_table :strict_reports, force: true do |t|
    t.string :title
    t.string :approval_state
    t.timestamps
  end

  create_table :callback_docs, force: true do |t|
    t.string :approval_state
    t.timestamps
  end

  # Includes Signoff but never declares a workflow.
  create_table :widgets, force: true do |t|
    t.string :name
    t.timestamps
  end

  # Declares a workflow but the table is missing the state column.
  create_table :no_columns, force: true do |t|
    t.string :title
    t.timestamps
  end

  create_table :signoff_events, force: true do |t|
    t.string   :workflowable_type, null: false
    t.bigint   :workflowable_id,   null: false
    t.bigint   :user_id
    t.string   :action, null: false
    t.string   :from_state
    t.string   :to_state, null: false
    t.text     :comment
    t.jsonb    :metadata, null: false, default: {}
    t.string   :ip_address
    t.string   :user_agent
    t.datetime :created_at, null: false
  end

  add_index :signoff_events, :workflowable_type
  add_index :signoff_events, :workflowable_id
  add_index :signoff_events, :created_at
  add_index :signoff_events,
            %i[workflowable_type workflowable_id created_at],
            name: "idx_signoff_events_on_workflowable_and_created_at"
  add_index :signoff_events,
            %i[workflowable_type workflowable_id action created_at],
            name: "idx_signoff_events_on_workflowable_and_action"
  add_index :signoff_events, :user_id
  add_index :signoff_events, :metadata, using: :gin,
                                        name: "idx_signoff_events_on_metadata"
end

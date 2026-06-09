# frozen_string_literal: true

# Generated in a real app by `rails g signoff:install`. Columns and
# indexes match the gem's install migration template exactly.
class CreateSignoffEvents < ActiveRecord::Migration[8.0]
  def change
    create_table :signoff_events do |t|
      t.string   :workflowable_type, null: false
      t.bigint   :workflowable_id,   null: false
      t.bigint   :user_id
      t.string   :action,            null: false
      t.string   :from_state
      t.string   :to_state,          null: false
      t.text     :comment
      t.jsonb    :metadata,          null: false, default: {}
      t.string   :ip_address
      t.string   :user_agent
      t.datetime :created_at,        null: false
    end

    add_index :signoff_events, :workflowable_type
    add_index :signoff_events, :workflowable_id
    add_index :signoff_events, :created_at
    add_index :signoff_events, %i[workflowable_type workflowable_id created_at],
              name: "idx_signoff_events_on_workflowable_and_created_at"
    add_index :signoff_events, :user_id
    add_index :signoff_events, :action
    add_index :signoff_events, :metadata, using: :gin,
              name: "idx_signoff_events_on_metadata"
  end
end

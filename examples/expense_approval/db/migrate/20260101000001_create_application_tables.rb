# frozen_string_literal: true

class CreateApplicationTables < ActiveRecord::Migration[8.0]
  def change
    create_table :users do |t|
      t.string  :name, null: false
      t.boolean :manager,      null: false, default: false
      t.boolean :finance_team, null: false, default: false

      t.timestamps
    end

    create_table :expense_reports do |t|
      t.string  :title,  null: false
      t.integer :amount, null: false, default: 0

      t.timestamps
    end
  end
end

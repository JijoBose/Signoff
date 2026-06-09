# frozen_string_literal: true

require "rails/generators/named_base"
require "rails/generators/active_record"

module Signoff
  module Generators
    # Adds the workflow state column to a model's table.
    #
    #   rails generate signoff:model ExpenseReport
    #   rails generate signoff:model Invoice --column=workflow_state --initial=pending
    class ModelGenerator < Rails::Generators::NamedBase
      include ActiveRecord::Generators::Migration

      source_root File.expand_path("templates", __dir__)

      desc "Adds the signoff state column to a model's table."

      class_option :column, type: :string, default: "approval_state",
                            desc: "Name of the state column to add"
      class_option :initial, type: :string, default: "draft",
                             desc: "Default value for the state column"

      def create_migration_file
        migration_template(
          "migration.rb.tt",
          File.join(db_migrate_path, "add_#{column_name}_to_#{table_name}.rb")
        )
      end

      private

      def column_name
        options[:column]
      end

      def initial_state
        options[:initial]
      end

      def migration_class_name
        "Add#{column_name.camelize}To#{table_name.camelize}"
      end

      def migration_version
        "[#{ActiveRecord::VERSION::MAJOR}.#{ActiveRecord::VERSION::MINOR}]"
      end
    end
  end
end

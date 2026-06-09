# frozen_string_literal: true

require "rails/generators/base"
require "rails/generators/active_record"

module Signoff
  module Generators
    # Generates the events table migration and the configuration initializer.
    #
    #   rails generate signoff:install
    class InstallGenerator < Rails::Generators::Base
      include ActiveRecord::Generators::Migration

      source_root File.expand_path("templates", __dir__)

      desc "Creates the signoff events migration and initializer."

      class_option :table_name, type: :string,
                                default: "signoff_events",
                                desc: "Name of the events table"
      class_option :skip_metadata_index, type: :boolean, default: false,
                                         desc: "Skip the GIN index on the metadata column"

      def create_initializer
        template "initializer.rb", "config/initializers/signoff.rb"
      end

      def create_migration_file
        migration_template(
          "migration.rb.tt",
          File.join(db_migrate_path, "create_signoff_events.rb")
        )
      end

      def display_post_install_message
        say ""
        say "signoff installed!", :green
        say "  1. Review config/initializers/signoff.rb"
        say "  2. Run: rails db:migrate"
        say "  3. Add a state column to each workflow model, e.g.:"
        say "       rails g signoff:model ExpenseReport"
        say ""
      end

      private

      def table_name
        options[:table_name]
      end

      def migration_version
        "[#{ActiveRecord::VERSION::MAJOR}.#{ActiveRecord::VERSION::MINOR}]"
      end
    end
  end
end

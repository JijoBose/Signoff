# frozen_string_literal: true

require "simplecov"
SimpleCov.start do
  enable_coverage :branch
  add_filter "/spec/"
  # The Rails engine is only loaded inside a host Rails app, not the unit suite.
  add_filter "/lib/signoff/engine.rb"
  minimum_coverage line: 90
end

require "signoff"
require "factory_bot"
require "database_cleaner/active_record"

require_relative "support/database"
require_relative "support/spies"
require_relative "support/models"
require_relative "support/factories"

RSpec.configure do |config|
  config.include FactoryBot::Syntax::Methods

  config.expect_with(:rspec) { |c| c.syntax = :expect }
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed

  config.before(:suite) do
    DatabaseCleaner.allow_remote_database_url = true
    DatabaseCleaner.clean_with(:truncation)
  end

  config.around do |example|
    DatabaseCleaner.strategy = :transaction
    DatabaseCleaner.cleaning { example.run }
  end

  config.before do
    Signoff.reset_configuration!
    Signoff.configure { |c| c.user_class = "User" }
    Signoff::Current.reset
    Spies.reset!
  end
end

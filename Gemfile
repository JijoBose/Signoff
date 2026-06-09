# frozen_string_literal: true

source "https://rubygems.org"

# Specify the gem's runtime dependencies in signoff.gemspec
gemspec

# Test against a specific Rails line by exporting RAILS_VERSION (e.g. "7.1",
# "7.2", "8.0"). Defaults to the latest supported line.
rails_version = ENV.fetch("RAILS_VERSION", "8.0")
gem "activerecord", "~> #{rails_version}.0"
gem "activesupport", "~> #{rails_version}.0"
gem "railties", "~> #{rails_version}.0"

gem "rake", "~> 13.0"

group :development, :test do
  gem "rubocop", ">= 1.72", require: false
  gem "rubocop-rspec", "~> 3.0", require: false
end

group :test do
  gem "database_cleaner-active_record", "~> 2.0"
  gem "factory_bot", "~> 6.4"
  gem "rspec", "~> 3.13"
  gem "simplecov", "~> 0.22", require: false
end

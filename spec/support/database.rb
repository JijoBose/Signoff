# frozen_string_literal: true

require "active_record"

ActiveRecord::Base.establish_connection(
  adapter: "postgresql",
  host: ENV.fetch("SIGNOFF_PGHOST", ENV.fetch("PGHOST", "localhost")),
  port: ENV.fetch("SIGNOFF_PGPORT", ENV.fetch("PGPORT", "5432")).to_i,
  username: ENV.fetch("SIGNOFF_PGUSER", ENV["PGUSER"] || ENV.fetch("USER", nil)),
  password: ENV["SIGNOFF_PGPASSWORD"] || ENV.fetch("PGPASSWORD", nil),
  database: ENV.fetch("SIGNOFF_PGDATABASE", "signoff_test")
)

# Configure before loading the Event model so the belongs_to :user association
# binds to the configured user class.
Signoff.configure do |config|
  config.user_class = "User"
end

require_relative "../../app/models/signoff/event"
require_relative "schema"

# frozen_string_literal: true

# Minimal Puma config. The demo runs via `bin/rails runner`, but this keeps
# `bin/rails server` usable if you extend the example with controllers.
threads_count = ENV.fetch("RAILS_MAX_THREADS", 5).to_i
threads threads_count, threads_count

port ENV.fetch("PORT", 3000)
environment ENV.fetch("RAILS_ENV", "development")

plugin :tmp_restart

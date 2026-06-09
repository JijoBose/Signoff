# frozen_string_literal: true

Rails.application.configure do
  # In the development environment your application's code is reloaded on every
  # request. This slows down response time but is perfect for development.
  config.enable_reloading = true
  config.eager_load = false

  # Show full error reports.
  config.consider_all_requests_local = true

  # Print deprecation notices to the Rails logger.
  config.active_support.deprecation = :log

  # Raise an error on page load if there are pending migrations.
  config.active_record.migration_error = :page_load

  # Highlight code that enqueued background job in logs.
  config.active_job.verbose_enqueue_logs = true

  # Log to STDOUT so the demo output is easy to read.
  config.logger = ActiveSupport::Logger.new($stdout)
  config.log_level = :info

  # Raise on unpermitted parameters / missing translations to catch mistakes.
  config.action_controller.raise_on_missing_callback_actions = false
end

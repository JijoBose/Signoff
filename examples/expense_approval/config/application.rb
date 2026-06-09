# frozen_string_literal: true

require_relative "boot"

# A deliberately minimal slice of Rails: just Active Record (and the railties
# that back generators / the runner). The example has no views, assets or JS,
# so we avoid requiring the full "rails/all" stack.
require "rails"
require "active_model/railtie"
require "active_record/railtie"
require "active_job/railtie"
require "action_controller/railtie"

Bundler.require(*Rails.groups)

module ExpenseApproval
  class Application < Rails::Application
    config.load_defaults 8.0

    # This is an API-light example: no cookies, sessions or asset pipeline.
    config.api_only = true

    # Run jobs inline so the demo can observe WorkflowNotificationJob output
    # without a background worker. Swap to :sidekiq / :async in a real app.
    config.active_job.queue_adapter = :inline

    # Keep eager loading on in any environment we boot for the demo; it surfaces
    # autoloading problems early.
    config.eager_load = false
  end
end

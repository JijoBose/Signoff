# frozen_string_literal: true

require "active_support"
require "active_support/concern"
require "active_record"

require_relative "signoff/version"
require_relative "signoff/errors"
require_relative "signoff/configuration"
require_relative "signoff/definition"
require_relative "signoff/dsl"
require_relative "signoff/current"
require_relative "signoff/model"
require_relative "signoff/controller"
require_relative "signoff/engine" if defined?(::Rails::Engine)

# Signoff adds concurrency-safe approval workflows with an immutable audit
# trail to ActiveRecord models.
#
#   class ExpenseReport < ApplicationRecord
#     include Signoff
#
#     signoff do
#       state :draft
#       state :manager_review
#       state :approved
#       state :rejected
#
#       transition :draft,          to: :manager_review
#       transition :manager_review, to: :approved
#
#       reject_to :rejected
#     end
#   end
#
# Including the module mixes in Signoff::Model (the +signoff+
# macro, transition methods, scopes and audit helpers). The same namespace also
# holds the configuration, the audit Event model and the supporting classes.
module Signoff
  extend ActiveSupport::Concern
  include Signoff::Model

  class << self
    # The current global configuration.
    def configuration
      @configuration ||= Configuration.new
    end
    alias_method :config, :configuration

    # Configure the gem, typically from an initializer:
    #
    #   Signoff.configure do |config|
    #     config.user_class         = "User"
    #     config.track_ip_addresses = true
    #   end
    def configure
      yield(configuration)
    end

    # Reset configuration to defaults (primarily useful in tests).
    def reset_configuration!
      @configuration = Configuration.new
    end
  end
end

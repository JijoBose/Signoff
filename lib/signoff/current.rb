# frozen_string_literal: true

require "active_support/current_attributes"

module Signoff
  # Request-scoped context used to attribute transitions when the acting user,
  # IP address or user agent are not passed explicitly to a transition method.
  #
  # Populate it from a controller (see Signoff::Controller) or
  # manually:
  #
  #   Signoff::Current.set(user: current_user, ip_address: request.remote_ip) do
  #     report.approve!
  #   end
  class Current < ActiveSupport::CurrentAttributes
    attribute :user, :ip_address, :user_agent
  end
end

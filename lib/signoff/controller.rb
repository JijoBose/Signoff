# frozen_string_literal: true

module Signoff
  # Optional controller mix-in that populates Signoff::Current from the
  # request so transitions are attributed automatically:
  #
  #   class ApplicationController < ActionController::Base
  #     include Signoff::Controller
  #   end
  #
  # It relies on a +current_user+ helper if one is available and respects the
  # +track_ip_addresses+ / +store_user_agent+ configuration flags.
  module Controller
    extend ActiveSupport::Concern

    included do
      before_action :set_signoff_context
    end

    private

    def set_signoff_context
      configuration = Signoff.configuration

      Signoff::Current.user = current_user if respond_to?(:current_user, true)

      return unless respond_to?(:request) && request

      Signoff::Current.ip_address = request.remote_ip if configuration.track_ip_addresses
      return unless configuration.store_user_agent

      Signoff::Current.user_agent = request.user_agent
    end
  end
end

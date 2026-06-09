# frozen_string_literal: true

require "rails/engine"

module Signoff
  # Minimal Rails engine. Its sole job is to expose +app/models+ (so
  # +Signoff::Event+ autoloads in the host application) and the
  # generators under +lib/generators+.
  class Engine < ::Rails::Engine
    # Register the Engine itself (a Rails::Engine responds to +eager_load!+);
    # pushing the bare Signoff module here would crash host boot under
    # eager loading (the production default) with NoMethodError: eager_load!.
    config.eager_load_namespaces << Signoff::Engine

    config.app_generators do |generator|
      generator.orm :active_record
    end
  end
end

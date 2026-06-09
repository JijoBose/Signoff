# frozen_string_literal: true

require "rails"
require "rails/engine"
require "signoff/engine"

RSpec.describe Signoff::Engine do
  it "is a Rails::Engine subclass that can be eager loaded" do
    expect(described_class.ancestors).to include(Rails::Engine)
    expect(described_class).to respond_to(:eager_load!)
  end

  # Regression guard: pushing the bare Signoff module into
  # eager_load_namespaces crashes host app boot under eager loading (the
  # production default) with `NoMethodError: undefined method 'eager_load!'`.
  it "registers the Engine — not the bare module — for eager loading" do
    namespaces = described_class.config.eager_load_namespaces

    expect(namespaces).to include(described_class)
    expect(namespaces).not_to include(Signoff)
  end

  it "never registers a namespace that cannot be eager loaded" do
    expect(Signoff).not_to respond_to(:eager_load!)
    expect(described_class.config.eager_load_namespaces)
      .to all(respond_to(:eager_load!))
  end
end

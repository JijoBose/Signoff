# frozen_string_literal: true

RSpec.describe Signoff::Configuration do
  it "has sensible defaults" do
    config = described_class.new

    expect(config.user_class).to eq("User")
    expect(config.track_ip_addresses).to be(false)
    expect(config.store_user_agent).to be(false)
    expect(config.default_state_column).to eq(:approval_state)
    expect(config.event_table_name).to eq("signoff_events")
    expect(config.validate_on_transition).to be(false)
    expect(config.dependent).to eq(:delete_all)
    expect(config.immutable_events).to be(true)
  end

  describe "#user_model" do
    it "constantizes the configured class" do
      config = described_class.new
      expect(config.user_model).to eq(User)
    end

    it "returns nil for an unknown class" do
      config = described_class.new
      config.user_class = "NoSuchModel"
      expect(config.user_model).to be_nil
    end

    it "returns nil when user_class is nil" do
      config = described_class.new
      config.user_class = nil
      expect(config.user_model).to be_nil
    end
  end
end

RSpec.describe Signoff, "configuration entrypoints" do
  it "yields the configuration to .configure" do
    described_class.configure { |c| c.track_ip_addresses = true }
    expect(described_class.configuration.track_ip_addresses).to be(true)
  end

  it "aliases .config to .configuration" do
    expect(described_class.config).to be(described_class.configuration)
  end

  it "resets configuration to defaults" do
    described_class.configure { |c| c.store_user_agent = true }
    described_class.reset_configuration!
    expect(described_class.configuration.store_user_agent).to be(false)
  end
end

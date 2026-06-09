# frozen_string_literal: true

RSpec.describe Signoff::Current do
  let(:manager) { create(:manager) }

  it "defaults attributes to nil" do
    expect(described_class.user).to be_nil
    expect(described_class.ip_address).to be_nil
    expect(described_class.user_agent).to be_nil
  end

  it "attributes a transition to the current user when none is passed" do
    described_class.user = manager
    report = create(:expense_report)
    report.submit!
    event = report.approve!
    expect(event.user_id).to eq(manager.id)
  end
end

RSpec.describe Signoff::Controller do
  let(:request_double) do
    Struct.new(:remote_ip, :user_agent).new("192.0.2.10", "Test-UA")
  end

  let(:controller_class) do
    Class.new do
      def self.before_action(*); end

      include Signoff::Controller

      attr_accessor :current_user, :request

      def run_filter
        set_signoff_context
      end
    end
  end

  it "populates Current.user from current_user" do
    user = create(:user)
    controller = controller_class.new
    controller.current_user = user
    controller.request = request_double
    controller.run_filter

    expect(Signoff::Current.user).to eq(user)
  end

  it "stores ip and user agent only when enabled" do
    Signoff.configure do |c|
      c.track_ip_addresses = true
      c.store_user_agent = true
    end

    controller = controller_class.new
    controller.current_user = nil
    controller.request = request_double
    controller.run_filter

    expect(Signoff::Current.ip_address).to eq("192.0.2.10")
    expect(Signoff::Current.user_agent).to eq("Test-UA")
  end

  it "leaves request metadata blank when disabled" do
    controller = controller_class.new
    controller.request = request_double
    controller.run_filter

    expect(Signoff::Current.ip_address).to be_nil
    expect(Signoff::Current.user_agent).to be_nil
  end
end

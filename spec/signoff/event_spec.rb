# frozen_string_literal: true

RSpec.describe Signoff::Event do
  let(:report) { create(:expense_report) }

  describe "validations" do
    it "requires an action" do
      event = described_class.new(workflowable: report, to_state: "draft")
      expect(event).not_to be_valid
      expect(event.errors[:action]).to be_present
    end

    it "requires a to_state" do
      event = described_class.new(workflowable: report, action: "submit")
      expect(event).not_to be_valid
      expect(event.errors[:to_state]).to be_present
    end

    it "requires a workflowable" do
      event = described_class.new(action: "submit", to_state: "draft")
      expect(event).not_to be_valid
    end
  end

  describe "defaults" do
    it "defaults metadata to an empty hash" do
      expect(described_class.new.metadata).to eq({})
    end

    it "uses the configured table name" do
      expect(described_class.table_name).to eq("signoff_events")
    end
  end

  describe "scopes" do
    let(:manager) { create(:manager) }
    let!(:submit_event)  { report.submit! }
    let!(:approve_event) { report.approve!(user: manager) }

    it ".chronological orders ascending by id" do
      ids = described_class.chronological.pluck(:id)
      expect(ids).to eq(ids.sort)
    end

    it ".recent orders descending by id" do
      ids = described_class.recent.pluck(:id)
      expect(ids).to eq(ids.sort.reverse)
    end

    it ".with_action filters by action" do
      expect(described_class.with_action("approve")).to contain_exactly(approve_event)
    end

    it ".approvals and .rejections" do
      expect(described_class.approvals).to contain_exactly(approve_event)
      expect(described_class.rejections).to be_empty
    end
  end

  describe "immutability" do
    it "is writable while new" do
      expect(described_class.new).not_to be_readonly
    end

    it "is read-only once persisted" do
      event = report.submit!
      expect(described_class.find(event.id)).to be_readonly
    end

    it "is writable when immutability is disabled" do
      Signoff.configure { |c| c.immutable_events = false }
      event = report.submit!
      expect(described_class.find(event.id)).not_to be_readonly
    end
  end
end

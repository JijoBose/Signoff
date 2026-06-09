# frozen_string_literal: true

RSpec.describe "Audit trail", type: :model do
  let(:manager) { create(:manager) }
  let(:finance) { create(:finance_user) }

  def fully_approve(report)
    report.submit!
    report.approve!(user: manager, comment: "ok")
    report.approve!(user: finance, comment: "done")
  end

  describe "event creation" do
    it "creates one immutable event per transition" do
      report = create(:expense_report)
      expect { report.submit! }
        .to change { Signoff::Event.count }.by(1)
    end

    it "captures the action, states and user" do
      report = create(:expense_report)
      report.submit!
      event = report.approve!(user: manager, comment: "Looks good")

      expect(event.action).to eq("approve")
      expect(event.from_state).to eq("manager_review")
      expect(event.to_state).to eq("finance_review")
      expect(event.user_id).to eq(manager.id)
      expect(event.comment).to eq("Looks good")
      expect(event.workflowable).to eq(report)
    end

    it "links the user association" do
      report = create(:expense_report)
      report.submit!
      event = report.approve!(user: manager)
      expect(event.user).to eq(manager)
    end
  end

  describe "#workflow_history" do
    it "returns events in chronological order" do
      report = create(:expense_report)
      fully_approve(report)

      actions = report.reload.workflow_history.map(&:action)
      expect(actions).to eq(%w[submit approve approve])
    end

    it "is preloadable to avoid N+1 queries" do
      report = create(:expense_report)
      fully_approve(report)

      loaded = ExpenseReport.includes(:signoff_events).find(report.id)
      expect(loaded.association(:signoff_events)).to be_loaded
      expect(loaded.workflow_history.size).to eq(3)
    end

    it "resolves last_approval/approved_by from a preloaded association without extra queries" do
      report = create(:expense_report)
      fully_approve(report)

      loaded = ExpenseReport.includes(signoff_events: :user).find(report.id)

      queries = 0
      counter = lambda do |*, payload|
        next if payload[:name] == "SCHEMA" || payload[:cached]

        queries += 1
      end

      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
        expect(loaded.last_approval.user).to eq(finance)
        expect(loaded.last_rejection).to be_nil
        expect(loaded.approved_by).to eq(finance)
      end

      expect(queries).to eq(0)
    end

    it "keeps a preloaded history consistent after a transition" do
      report = create(:expense_report)
      report.submit!

      loaded = ExpenseReport.includes(:signoff_events).find(report.id)
      expect(loaded.workflow_history.size).to eq(1)

      loaded.approve!(user: manager)
      expect(loaded.workflow_history.size).to eq(2)
    end
  end

  describe "#last_approval / #last_rejection / #approved_by" do
    it "returns the most recent approval" do
      report = create(:expense_report)
      fully_approve(report)
      expect(report.last_approval.user).to eq(finance)
    end

    it "returns the most recent rejection" do
      report = create(:expense_report)
      report.submit!
      report.reject!(user: manager, comment: "Missing receipts")
      expect(report.last_rejection.comment).to eq("Missing receipts")
    end

    it "returns the approver that finalized the record" do
      report = create(:expense_report)
      fully_approve(report)
      expect(report.approved_by).to eq(finance)
    end

    it "returns nil when not yet approved" do
      report = create(:expense_report)
      report.submit!
      expect(report.approved_by).to be_nil
    end
  end

  describe "request metadata" do
    it "stores ip and user agent when enabled" do
      Signoff.configure do |c|
        c.track_ip_addresses = true
        c.store_user_agent = true
      end
      Signoff::Current.ip_address = "203.0.113.5"
      Signoff::Current.user_agent = "RSpec/1.0"

      report = create(:expense_report)
      event = report.submit!

      expect(event.ip_address).to eq("203.0.113.5")
      expect(event.user_agent).to eq("RSpec/1.0")
    end

    it "prefers explicit keyword arguments over Current" do
      Signoff.configure { |c| c.track_ip_addresses = true }
      Signoff::Current.ip_address = "203.0.113.5"

      report = create(:expense_report)
      event = report.submit!(ip_address: "198.51.100.9")
      expect(event.ip_address).to eq("198.51.100.9")
    end

    it "does not store ip when tracking is disabled" do
      Signoff::Current.ip_address = "203.0.113.5"
      report = create(:expense_report)
      event = report.submit!
      expect(event.ip_address).to be_nil
    end
  end

  describe "immutability" do
    it "prevents updating a persisted event by default" do
      report = create(:expense_report)
      event = report.submit!
      expect { event.update!(comment: "tampered") }
        .to raise_error(ActiveRecord::ReadOnlyRecord)
    end

    it "prevents destroying a persisted event by default" do
      report = create(:expense_report)
      event = report.submit!
      expect { event.destroy }.to raise_error(ActiveRecord::ReadOnlyRecord)
    end

    it "allows mutation when immutability is disabled" do
      Signoff.configure { |c| c.immutable_events = false }
      report = create(:expense_report)
      event = report.submit!
      expect { event.update!(comment: "edited") }.not_to raise_error
    end
  end

  describe "dependent deletion" do
    it "removes events when the workflowable is destroyed" do
      report = create(:expense_report)
      report.submit!
      expect { report.destroy }
        .to change { Signoff::Event.count }.by(-1)
    end
  end
end

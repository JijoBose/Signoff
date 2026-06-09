# frozen_string_literal: true

RSpec.describe Signoff::Model do
  let(:manager) { create(:manager) }
  let(:finance) { create(:finance_user) }

  describe "current state" do
    it "defaults to the initial state on a new record" do
      expect(ExpenseReport.new.current_state).to eq(:draft)
    end

    it "persists the initial state on create" do
      report = ExpenseReport.create!(title: "Lunch", amount: 20)
      expect(report.reload.current_state).to eq(:draft)
      expect(report.read_attribute(:approval_state)).to eq("draft")
    end

    it "does not overwrite an explicitly assigned state" do
      report = ExpenseReport.new(approval_state: "manager_review")
      expect(report.current_state).to eq(:manager_review)
    end

    it "exposes the configured state column" do
      expect(ExpenseReport.signoff_column).to eq(:approval_state)
      expect(LeaveRequest.signoff_column).to eq(:workflow_state)
    end

    it "exposes the declared states" do
      expect(ExpenseReport.signoff_states)
        .to eq(%i[draft manager_review finance_review approved rejected])
    end
  end

  describe "per-state predicate methods" do
    it "defines predicates for non-reserved states" do
      report = create(:expense_report)
      expect(report).to be_draft
      expect(report).not_to be_manager_review
      report.submit!
      expect(report).to be_manager_review
    end

    it "does not redefine reserved predicates" do
      report = create(:expense_report)
      expect(report).to be_pending
      expect(report).not_to be_approved
      expect(report).not_to be_rejected
    end
  end

  describe "#submit!" do
    it "advances forward and records a submit event" do
      report = create(:expense_report)
      event = report.submit!

      expect(report.current_state).to eq(:manager_review)
      expect(event.action).to eq("submit")
      expect(event.from_state).to eq("draft")
      expect(event.to_state).to eq("manager_review")
    end
  end

  describe "#approve!" do
    it "advances to the next state" do
      report = create(:expense_report)
      report.submit!
      report.approve!(user: manager)
      expect(report.current_state).to eq(:finance_review)
    end

    it "raises when there is no forward transition" do
      report = create(:expense_report, approval_state: "approved")
      expect { report.approve!(user: finance) }
        .to raise_error(Signoff::InvalidTransitionError, /no forward transition/)
    end

    it "raises when the record is not persisted" do
      expect { ExpenseReport.new.submit! }
        .to raise_error(Signoff::InvalidTransitionError, /persist/)
    end

    it "stores comment and metadata on the event" do
      report = create(:expense_report)
      event = report.submit!(comment: "please review", metadata: { source: "web" })
      expect(event.comment).to eq("please review")
      expect(event.metadata).to eq("source" => "web")
    end

    it "bumps updated_at on transition without running validations" do
      report = create(:expense_report)
      report.update_column(:updated_at, 1.year.ago)

      report.submit!

      expect(report.reload.updated_at).to be > 1.hour.ago
    end
  end

  describe "branching workflows" do
    it "raises on an ambiguous forward transition" do
      doc = Document.create!(title: "Spec")
      expect { doc.approve! }
        .to raise_error(Signoff::InvalidTransitionError, /ambiguous/)
    end

    it "follows the requested branch" do
      doc = Document.create!(title: "Spec")
      doc.approve!(to: :review_b)
      expect(doc.current_state).to eq(:review_b)
    end
  end

  describe "#reject!" do
    it "moves the record to the reject state" do
      report = create(:expense_report)
      report.submit!
      event = report.reject!(user: manager, comment: "Missing receipts")

      expect(report.current_state).to eq(:rejected)
      expect(report).to be_rejected
      expect(event.action).to eq("reject")
      expect(event.to_state).to eq("rejected")
    end

    it "raises when already rejected" do
      report = create(:expense_report, approval_state: "rejected")
      expect { report.reject!(user: manager) }
        .to raise_error(Signoff::InvalidTransitionError, /already rejected/)
    end

    it "raises when the record is finalized as approved" do
      report = create(:expense_report, approval_state: "approved")
      expect { report.reject!(user: manager) }
        .to raise_error(Signoff::InvalidTransitionError, /finalized/)
    end

    it "raises when no reject state is configured" do
      doc = CallbackDoc.create!
      expect { doc.reject! }
        .to raise_error(Signoff::InvalidTransitionError, /no reject state/)
    end
  end

  describe "custom state column" do
    it "reads and writes the configured column" do
      request = LeaveRequest.create!(reason: "PTO")
      expect(request.current_state).to eq(:pending)

      request.submit!
      expect(request.read_attribute(:workflow_state)).to eq("approved")
      expect(request.current_state).to eq(:approved)
    end

    it "accepts a bare identifier as the acting user" do
      request = LeaveRequest.create!(reason: "PTO")
      event = request.submit!(user: 99)
      expect(event.user_id).to eq(99)
    end
  end

  describe "predicates" do
    it "tracks pending / approved / rejected" do
      report = create(:expense_report)
      expect(report).to be_pending

      report.submit!
      report.approve!(user: manager)
      report.approve!(user: finance)

      expect(report).to be_approved
      expect(report).not_to be_pending
    end
  end

  describe "guard clauses" do
    it "raises NotConfiguredError when no workflow is declared" do
      expect { Widget.new.current_state }
        .to raise_error(Signoff::NotConfiguredError, /never declared/)
    end

    it "raises NotConfiguredError from scopes when no workflow is declared" do
      expect { Widget.approved }
        .to raise_error(Signoff::NotConfiguredError)
    end

    it "raises MissingColumnError when the state column is absent" do
      record = NoColumn.create!(title: "x")
      expect { record.current_state }
        .to raise_error(Signoff::MissingColumnError, /state column/)
    end

    it "requires a block for the macro" do
      klass = Class.new(ActiveRecord::Base) do
        self.table_name = "widgets"
        include Signoff
      end
      expect { klass.signoff }
        .to raise_error(Signoff::DefinitionError, /requires a block/)
    end
  end

  describe "validate_on_transition" do
    before { Signoff.configure { |c| c.validate_on_transition = true } }

    it "validates the record and rolls back on failure" do
      report = StrictReport.create!(title: "ok")
      report.title = ""

      expect { report.approve! }.to raise_error(ActiveRecord::RecordInvalid)
      expect(report.reload.current_state).to eq(:draft)
      expect(Signoff::Event.count).to eq(0)
    end

    it "transitions when the record is valid" do
      report = StrictReport.create!(title: "ok")
      report.approve!
      expect(report.reload.current_state).to eq(:approved)
    end
  end
end

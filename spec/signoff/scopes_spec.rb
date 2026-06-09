# frozen_string_literal: true

RSpec.describe "Query scopes", type: :model do
  let!(:draft)          { create(:expense_report, approval_state: "draft") }
  let!(:manager_review) { create(:expense_report, approval_state: "manager_review") }
  let!(:finance_review) { create(:expense_report, approval_state: "finance_review") }
  let!(:approved)       { create(:expense_report, approval_state: "approved") }
  let!(:rejected)       { create(:expense_report, approval_state: "rejected") }

  describe ".approved" do
    it "returns only records in the approval terminal state" do
      expect(ExpenseReport.approved).to contain_exactly(approved)
    end
  end

  describe ".rejected" do
    it "returns only rejected records" do
      expect(ExpenseReport.rejected).to contain_exactly(rejected)
    end
  end

  describe ".pending" do
    it "returns everything that is neither approved nor rejected" do
      expect(ExpenseReport.pending)
        .to contain_exactly(draft, manager_review, finance_review)
    end
  end

  describe ".in_state" do
    it "filters by a single state" do
      expect(ExpenseReport.in_state(:finance_review)).to contain_exactly(finance_review)
    end

    it "filters by multiple states" do
      expect(ExpenseReport.in_state(:draft, :approved))
        .to contain_exactly(draft, approved)
    end
  end

  describe "chainability" do
    it "composes with other relations" do
      expect(ExpenseReport.where.not(id: draft.id).pending)
        .to contain_exactly(manager_review, finance_review)
    end
  end

  describe "custom state column" do
    it "scopes by the configured column" do
      pending_req  = LeaveRequest.create!(reason: "a")
      approved_req = LeaveRequest.create!(reason: "b", workflow_state: "approved")

      expect(LeaveRequest.pending).to contain_exactly(pending_req)
      expect(LeaveRequest.approved).to contain_exactly(approved_req)
    end
  end
end

# frozen_string_literal: true

RSpec.describe "ExpenseReport approval flow", type: :integration do
  let(:employee) { create(:user) }
  let(:manager)  { create(:manager) }
  let(:finance)  { create(:finance_user) }

  it "walks a report from draft to approved with a full audit trail" do
    report = ExpenseReport.create!(title: "Conference travel", amount: 1200)
    expect(report.current_state).to eq(:draft)
    expect(report).to be_pending

    report.submit!
    expect(report.current_state).to eq(:manager_review)

    report.approve!(user: manager, comment: "Looks good")
    expect(report.current_state).to eq(:finance_review)

    report.approve!(user: finance, comment: "Budget approved")
    expect(report.current_state).to eq(:approved)
    expect(report).to be_approved

    history = report.reload.workflow_history
    expect(history.map(&:action)).to eq(%w[submit approve approve])
    expect(history.map(&:to_state))
      .to eq(%w[manager_review finance_review approved])

    expect(report.approved_by).to eq(finance)
    expect(report.last_approval.comment).to eq("Budget approved")
    expect(ExpenseReport.approved).to include(report)
  end

  it "rejects a report and records who rejected it and why" do
    report = ExpenseReport.create!(title: "Sketchy lunch", amount: 999)
    report.submit!

    report.reject!(user: manager, comment: "Missing receipts")

    expect(report.current_state).to eq(:rejected)
    expect(report).to be_rejected
    expect(report.last_rejection.user).to eq(manager)
    expect(report.last_rejection.comment).to eq("Missing receipts")
    expect(ExpenseReport.rejected).to include(report)
  end

  it "blocks an employee from approving past the manager gate" do
    report = ExpenseReport.create!(title: "Team dinner", amount: 300)
    report.submit!

    expect { report.approve!(user: employee) }
      .to raise_error(Signoff::UnauthorizedError)
    expect(report.reload.current_state).to eq(:manager_review)
    expect(report.workflow_history.where(action: "approve")).to be_empty
  end
end

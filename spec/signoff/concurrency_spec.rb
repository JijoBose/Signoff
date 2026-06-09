# frozen_string_literal: true

RSpec.describe "Concurrent transitions", type: :model do
  let(:manager) { create(:manager) }

  it "locks the row and re-checks state, refusing a stale transition" do
    report = create(:expense_report)
    report.submit! # draft -> manager_review

    # Simulate another process advancing the same row out from under us,
    # bypassing this in-memory instance entirely.
    ExpenseReport.where(id: report.id).update_all(approval_state: "finance_review")

    expect { report.approve!(user: manager) }
      .to raise_error(Signoff::InvalidTransitionError, /concurrently/)

    # No duplicate "approve from manager_review" event was written, and the DB
    # keeps the concurrent value.
    expect(report.reload.current_state).to eq(:finance_review)
    duplicate = Signoff::Event.where(
      workflowable: report, action: "approve", from_state: "manager_review"
    )
    expect(duplicate).to be_empty
  end

  it "still transitions normally when no concurrent change happened" do
    report = create(:expense_report)
    report.submit!
    expect { report.approve!(user: manager) }.not_to raise_error
    expect(report.current_state).to eq(:finance_review)
  end
end

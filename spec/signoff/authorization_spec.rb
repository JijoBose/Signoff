# frozen_string_literal: true

RSpec.describe "Authorization", type: :model do
  let(:manager)  { create(:manager) }
  let(:finance)  { create(:finance_user) }
  let(:employee) { create(:user) }

  describe "guarded transitions" do
    it "allows a manager to approve from manager_review" do
      report = create(:expense_report)
      report.submit!
      expect { report.approve!(user: manager) }.not_to raise_error
      expect(report.current_state).to eq(:finance_review)
    end

    it "rejects an unauthorized user with a descriptive error" do
      report = create(:expense_report)
      report.submit!
      expect { report.approve!(user: employee) }
        .to raise_error(Signoff::UnauthorizedError, /not authorized/)
      expect(report.reload.current_state).to eq(:manager_review)
    end

    it "raises when a user is required but none is given" do
      report = create(:expense_report)
      report.submit!
      expect { report.approve! }
        .to raise_error(Signoff::UnauthorizedError, /user is required/)
    end

    it "enforces the finance guard at the finance step" do
      report = create(:expense_report)
      report.submit!
      report.approve!(user: manager)
      expect { report.approve!(user: manager) }
        .to raise_error(Signoff::UnauthorizedError)
      report.approve!(user: finance)
      expect(report.current_state).to eq(:approved)
    end

    it "does not require a user when no guard is declared" do
      request = LeaveRequest.create!(reason: "PTO")
      expect { request.submit! }.not_to raise_error
    end

    it "passes the record to guards declared with two arguments" do
      doc = Document.create!(title: "Has title")
      doc.approve!(to: :review_a)
      expect { doc.approve!(user: manager) }.not_to raise_error
      expect(doc.current_state).to eq(:published)
    end

    it "evaluates the record in two-argument guards" do
      doc = Document.create!(title: "")
      doc.approve!(to: :review_a)
      expect { doc.approve!(user: manager) }
        .to raise_error(Signoff::UnauthorizedError)
    end
  end

  describe "#can_approve?" do
    it "is true for an authorized user" do
      report = create(:expense_report)
      report.submit!
      expect(report.can_approve?(manager)).to be(true)
    end

    it "is false for an unauthorized user" do
      report = create(:expense_report)
      report.submit!
      expect(report.can_approve?(employee)).to be(false)
    end

    it "is false when there is no forward transition" do
      report = create(:expense_report, approval_state: "approved")
      expect(report.can_approve?(finance)).to be(false)
    end

    it "is false for a branching state where a no-arg approve! would be ambiguous" do
      doc = Document.create!(title: "Has title") # draft -> [review_a, review_b]
      expect(doc.can_approve?(manager)).to be(false)
    end

    it "is false (never raises) when the guard itself errors" do
      report = create(:expense_report)
      report.submit!
      expect(report.can_approve?(Object.new)).to be(false)
    end

    it "is true for an unguarded transition even without a user" do
      request = LeaveRequest.create!(reason: "PTO")
      expect(request.can_approve?).to be(true)
    end

    it "falls back to Signoff::Current.user" do
      report = create(:expense_report)
      report.submit!
      Signoff::Current.user = manager
      expect(report.can_approve?).to be(true)
    end
  end

  describe "#can_reject?" do
    it "is true for a reviewable record" do
      report = create(:expense_report)
      report.submit!
      expect(report.can_reject?(manager)).to be(true)
    end

    it "is false once approved" do
      report = create(:expense_report, approval_state: "approved")
      expect(report.can_reject?(manager)).to be(false)
    end

    it "is false once rejected" do
      report = create(:expense_report, approval_state: "rejected")
      expect(report.can_reject?(manager)).to be(false)
    end

    it "is false when no reject state is configured" do
      doc = CallbackDoc.create!
      expect(doc.can_reject?).to be(false)
    end
  end
end

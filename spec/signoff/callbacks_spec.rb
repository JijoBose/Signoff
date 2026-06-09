# frozen_string_literal: true

RSpec.describe "Transition callbacks", type: :model do
  let(:manager) { create(:manager) }

  describe "before_transition" do
    it "runs with (record, from, to) before the state is written" do
      report = create(:expense_report)
      report.submit!

      call = BeforeTransitionSpy.calls.last
      expect(call[:record]).to eq(report)
      expect(call[:from]).to eq(:draft)
      expect(call[:to]).to eq(:manager_review)
    end
  end

  describe "after_transition" do
    it "runs with (record, event) after the transaction commits" do
      report = create(:expense_report)
      event = report.submit!

      call = AfterTransitionSpy.calls.last
      expect(call[:record]).to eq(report)
      expect(call[:event]).to eq(event)
      expect(call[:event]).to be_persisted
    end

    it "runs once per transition" do
      report = create(:expense_report)
      expect { report.submit! }
        .to change { AfterTransitionSpy.calls.size }.by(1)
    end

    it "does not run when the transition is unauthorized" do
      report = create(:expense_report)
      report.submit!
      AfterTransitionSpy.reset!

      expect { report.approve!(user: create(:user)) }
        .to raise_error(Signoff::UnauthorizedError)
      expect(AfterTransitionSpy.calls).to be_empty
    end
  end

  describe "callback arity" do
    it "supports zero-arity and splat callbacks" do
      doc = CallbackDoc.create!
      doc.submit!

      expect(CallbackCounter.before_count).to eq(1)
      expect(CallbackCounter.after_count).to eq(1)
    end
  end
end

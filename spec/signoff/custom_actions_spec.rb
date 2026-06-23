# frozen_string_literal: true

RSpec.describe "custom actions" do
  let(:manager)  { create(:manager) }
  let(:employee) { create(:user) }

  def in_review_article
    article = create(:article)
    article.submit! # draft -> in_review (no guard on draft)
    article
  end

  describe "definition validation" do
    def build(&block)
      definition = Signoff::Definition.new
      Signoff::DSL.new(definition).instance_eval(&block)
      definition.validate!
    end

    it "rejects a reserved action name" do
      expect do
        build do
          state :a
          state :b
          action :approve, to: :b
        end
      end.to raise_error(Signoff::DefinitionError, /reserved/)
    end

    it "rejects an action targeting an undeclared state" do
      expect do
        build do
          state :a
          action :archive, to: :nowhere
        end
      end.to raise_error(Signoff::DefinitionError, /undeclared state :nowhere/)
    end

    it "rejects an action with an undeclared from-state" do
      expect do
        build do
          state :a
          state :b
          action :archive, from: :ghost, to: :b
        end
      end.to raise_error(Signoff::DefinitionError, /undeclared from-state :ghost/)
    end

    it "rejects a duplicate action" do
      expect do
        build do
          state :a
          state :b
          action :archive, to: :b
          action :archive, to: :b
        end
      end.to raise_error(Signoff::DefinitionError, /duplicate action :archive/)
    end

    it "rejects an action with no target state" do
      definition = Signoff::Definition.new
      expect { definition.add_action(:archive, to: nil) }
        .to raise_error(Signoff::DefinitionError, /requires a :to state/)
    end
  end

  describe "generated transition method" do
    it "moves to the target and records the verb verbatim as the action" do
      article = in_review_article
      event = article.request_changes!(user: manager, comment: "tighten the intro")

      expect(article.current_state).to eq(:changes_requested)
      expect(article).to be_changes_requested
      expect(event.action).to eq("request_changes")
      expect(event.from_state).to eq("in_review")
      expect(event.to_state).to eq("changes_requested")
      expect(event.comment).to eq("tighten the intro")
    end

    it "stores metadata on the event" do
      article = in_review_article
      event = article.request_changes!(user: manager, metadata: { round: 2 })
      expect(event.metadata).to eq("round" => 2)
    end

    it "does not make a single forward transition ambiguous" do
      # in_review has one forward edge (-> approved); request_changes/cancel are
      # side transitions, so approve! must still work without an explicit to:.
      article = in_review_article
      expect { article.approve!(user: manager) }.not_to raise_error
      expect(article.current_state).to eq(:approved)
    end

    it "loops back into the workflow via re-submission" do
      article = in_review_article
      article.request_changes!(user: manager)
      event = article.submit! # changes_requested -> in_review again

      expect(article.current_state).to eq(:in_review)
      expect(event.action).to eq("submit")
      expect(event.from_state).to eq("changes_requested")
    end

    it "raises InvalidTransitionError from a disallowed source state" do
      article = create(:article) # draft; request_changes is from: :in_review only
      expect { article.request_changes!(user: manager) }
        .to raise_error(Signoff::InvalidTransitionError, /cannot request_changes from :draft/)
    end

    it "is governed by the source state's allow_transition guard" do
      article = in_review_article
      expect { article.request_changes!(user: employee) }
        .to raise_error(Signoff::UnauthorizedError)
      expect(article.reload.current_state).to eq(:in_review)
    end

    it "requires a user when the source state is guarded" do
      article = in_review_article
      expect { article.request_changes! }
        .to raise_error(Signoff::UnauthorizedError, /user is required/)
    end

    it "guards against the internal driver being called with an unknown action" do
      expect do
        create(:article).send(:_perform_action!, :nope, user: nil, comment: nil,
                                                        metadata: {}, ip_address: nil,
                                                        user_agent: nil)
      end.to raise_error(Signoff::InvalidTransitionError, /no action :nope declared/)
    end
  end

  describe "generated can_<action>? predicate" do
    it "is true from an allowed, authorized state" do
      expect(in_review_article.can_request_changes?(manager)).to be(true)
    end

    it "is false when the guard rejects the user" do
      expect(in_review_article.can_request_changes?(employee)).to be(false)
    end

    it "is false from a disallowed source state" do
      expect(create(:article).can_request_changes?(manager)).to be(false)
    end

    it "never raises" do
      expect { create(:article).can_request_changes?(nil) }.not_to raise_error
    end
  end

  describe "implicit allowed-from (no :from given)" do
    it "permits the action from any non-finalized state" do
      article = create(:article) # draft -> no guard for cancel from draft
      event = article.cancel!
      expect(article.current_state).to eq(:cancelled)
      expect(event.action).to eq("cancel")
    end

    it "inherits the source state's guard when one exists" do
      article = in_review_article # cancel from in_review is guarded
      expect { article.cancel!(user: employee) }
        .to raise_error(Signoff::UnauthorizedError)
      expect(article.cancel!(user: manager).action).to eq("cancel")
    end

    it "refuses to act on a finalized record" do
      article = in_review_article
      article.approve!(user: manager) # -> approved (finalized)
      expect { article.cancel!(user: manager) }
        .to raise_error(Signoff::InvalidTransitionError, /cannot cancel from :approved/)
    end
  end

  describe "state classification" do
    it "treats a looping off-ramp target as in-flight, not approved/rejected" do
      article = in_review_article
      article.request_changes!(user: manager)

      expect(article).to be_pending
      expect(article).not_to be_approved
      expect(article).not_to be_rejected
    end

    it "treats a terminal off-ramp target as finalized, not approved/pending" do
      article = create(:article)
      article.cancel!

      expect(article).not_to be_pending
      expect(article).not_to be_approved
      expect(article).not_to be_rejected
    end

    it "excludes custom-action targets from the approved scope" do
      approved = in_review_article.tap { |a| a.approve!(user: manager) }
      cancelled = create(:article).tap(&:cancel!)
      changes   = in_review_article.tap { |a| a.request_changes!(user: manager) }

      expect(Article.approved).to contain_exactly(approved)
      expect(Article.approved).not_to include(cancelled, changes)
    end

    it "keeps looping off-ramps in the pending scope but excludes terminal ones" do
      changes   = in_review_article.tap { |a| a.request_changes!(user: manager) }
      cancelled = create(:article).tap(&:cancel!)

      expect(Article.pending).to include(changes)
      expect(Article.pending).not_to include(cancelled)
    end
  end
end

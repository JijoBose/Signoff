# frozen_string_literal: true

RSpec.describe Signoff::Definition do
  def build(&block)
    definition = described_class.new
    Signoff::DSL.new(definition).instance_eval(&block)
    definition
  end

  describe "building" do
    it "records states in declaration order" do
      definition = build do
        state :a
        state :b
        state :c
      end
      expect(definition.states).to eq(%i[a b c])
    end

    it "supports declaring several states at once" do
      definition = build { states :a, :b, :c }
      expect(definition.states).to eq(%i[a b c])
    end

    it "defaults the initial state to the first declared state" do
      definition = build do
        state :a
        state :b
      end
      expect(definition.initial_state).to eq(:a)
    end

    it "honours an explicit initial_state" do
      definition = build do
        state :a
        state :b
        initial_state :b
      end
      expect(definition.initial_state).to eq(:b)
    end

    it "honours `state :x, initial: true`" do
      definition = build do
        state :a
        state :b, initial: true
      end
      expect(definition.initial_state).to eq(:b)
    end

    it "accepts an array of transition targets" do
      definition = build do
        states :draft, :a, :b
        transition :draft, to: %i[a b]
      end
      expect(definition.forward_targets(:draft)).to eq(%i[a b])
    end

    it "deduplicates repeated transition targets" do
      definition = build do
        states :draft, :a
        transition :draft, to: :a
        transition :draft, to: :a
      end
      expect(definition.forward_targets(:draft)).to eq(%i[a])
    end
  end

  describe "validation" do
    it "rejects duplicate states" do
      expect do
        build do
          state :a
          state :a
        end
      end.to raise_error(Signoff::DefinitionError, /duplicate state :a/)
    end

    it "rejects an empty definition" do
      expect { build {}.validate! } # rubocop:disable Lint/EmptyBlock
        .to raise_error(Signoff::DefinitionError, /no states/)
    end

    it "rejects an initial state that was never declared" do
      expect do
        build do
          state :a
          initial_state :z
        end.validate!
      end.to raise_error(Signoff::DefinitionError, /initial state :z/)
    end

    it "rejects transitions from an undeclared state" do
      expect do
        build do
          state :a
          transition :z, to: :a
        end.validate!
      end.to raise_error(Signoff::DefinitionError, /from undeclared state :z/)
    end

    it "rejects transitions to an undeclared state" do
      expect do
        build do
          state :a
          transition :a, to: :z
        end.validate!
      end.to raise_error(Signoff::DefinitionError, /to undeclared state :z/)
    end

    it "rejects an undeclared reject state" do
      expect do
        build do
          state :a
          reject_to :z
        end.validate!
      end.to raise_error(Signoff::DefinitionError, /reject state :z/)
    end

    it "rejects authorizations for undeclared states" do
      expect do
        build do
          state :a
          allow_transition(:z) { true }
        end.validate!
      end.to raise_error(Signoff::DefinitionError, /undeclared state :z/)
    end

    it "requires a block for allow_transition" do
      expect { build { allow_transition(:a) } }
        .to raise_error(Signoff::DefinitionError, /requires a block/)
    end

    it "requires a block for before_transition" do
      expect { build { before_transition } }
        .to raise_error(Signoff::DefinitionError, /requires a block/)
    end

    it "requires a block for after_transition" do
      expect { build { after_transition } }
        .to raise_error(Signoff::DefinitionError, /requires a block/)
    end
  end

  describe "queries" do
    subject(:definition) do
      build do
        states :draft, :review, :approved, :rejected
        transition :draft, to: :review
        transition :review, to: :approved
        reject_to :rejected
      end
    end

    it "computes terminal states" do
      expect(definition.terminal_states).to contain_exactly(:approved, :rejected)
    end

    it "excludes the reject state from approval terminals" do
      expect(definition.approval_terminal_states).to eq(%i[approved])
    end

    it "resolves the single forward transition" do
      expect(definition.next_state(:draft)).to eq(:review)
    end

    it "raises when there is no forward transition" do
      expect { definition.next_state(:approved) }
        .to raise_error(Signoff::InvalidTransitionError, /no forward transition/)
    end

    it "raises when a requested target is not allowed" do
      expect { definition.next_state(:draft, to: :approved) }
        .to raise_error(Signoff::InvalidTransitionError, /no transition declared/)
    end
  end

  describe "ambiguous transitions" do
    subject(:definition) do
      build do
        states :draft, :a, :b
        transition :draft, to: %i[a b]
      end
    end

    it "raises without an explicit target" do
      expect { definition.next_state(:draft) }
        .to raise_error(Signoff::InvalidTransitionError, /ambiguous/)
    end

    it "resolves with an explicit target" do
      expect(definition.next_state(:draft, to: :b)).to eq(:b)
    end
  end
end

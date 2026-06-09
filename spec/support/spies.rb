# frozen_string_literal: true

# Test doubles used by the dummy models' transition callbacks.

module AfterTransitionSpy
  class << self
    def calls
      @calls ||= []
    end

    def record(record, event)
      calls << { record: record, event: event }
    end

    def reset!
      @calls = []
    end
  end
end

module BeforeTransitionSpy
  class << self
    def calls
      @calls ||= []
    end

    def record(record, from, to)
      calls << { record: record, from: from, to: to }
    end

    def reset!
      @calls = []
    end
  end
end

# Counts callbacks invoked with arity 0 / splat to exercise those branches.
module CallbackCounter
  class << self
    attr_reader :after_count, :before_count

    def bump_after
      @after_count = (@after_count || 0) + 1
    end

    def bump_before
      @before_count = (@before_count || 0) + 1
    end

    def reset!
      @after_count = 0
      @before_count = 0
    end
  end
end

module Spies
  def self.reset!
    AfterTransitionSpy.reset!
    BeforeTransitionSpy.reset!
    CallbackCounter.reset!
  end
end

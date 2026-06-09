# frozen_string_literal: true

require_relative "lib/signoff/version"

Gem::Specification.new do |spec|
  spec.name    = "signoff"
  spec.version = Signoff::VERSION
  spec.authors = ["Jijo Bose"]
  spec.email   = ["bosejijo@gmail.com"]

  spec.summary     = "Concurrency-safe approval workflows for ActiveRecord; immutable audit trail."
  spec.description = <<~DESC
    Signoff adds convention-over-configuration approval workflows to
    ActiveRecord models. Declare states and transitions with a simple DSL, get
    submit!/approve!/reject! methods, authorization hooks, query scopes and an
    immutable PostgreSQL JSONB audit trail - no external services required.
  DESC

  spec.homepage = "https://github.com/JijoBose/Signoff"
  spec.license  = "MIT"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["source_code_uri"]   = spec.homepage
  spec.metadata["changelog_uri"]     = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"]   = "#{spec.homepage}/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir.chdir(__dir__) do
    Dir[
      "lib/**/*",
      "app/**/*",
      "config/**/*",
      "README.md",
      "CHANGELOG.md",
      "LICENSE.txt"
    ].select { |path| File.file?(path) }
  end
  spec.require_paths = ["lib"]

  spec.add_dependency "activerecord", ">= 7.1", "< 9.1"
  spec.add_dependency "activesupport", ">= 7.1", "< 9.1"
  spec.add_dependency "pg", ">= 1.1"
  spec.add_dependency "railties", ">= 7.1", "< 9.1"
end

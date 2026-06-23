# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.0] - 2026-06-23

### Added

- **Custom action verbs.** Declare a named action inside the `signoff` block —
  `action(name, to:, from: nil)` — to model any workflow verb beyond the built-in
  `submit`/`approve`/`reject`. Each declared action generates a `name!` transition
  method (accepting the usual `user:`, `comment:`, `metadata:`, `ip_address:`,
  `user_agent:` keywords) and a non-raising `can_name?(user = nil)` predicate, and
  records a `Signoff::Event` whose `action` is the verb name verbatim — so the
  audit trail stays semantically truthful (e.g. `request_changes`, `cancel`,
  `escalate`). Like `reject`, a custom action is a guarded *side transition*: its
  target is never a forward edge, so it cannot make `approve!` ambiguous. `from:`
  limits the permitted source states (single state or array) and defaults to every
  non-finalized state except the action's own target. Custom actions reuse the
  source state's `allow_transition` guard.
- **Multi-source forward transitions.** `transition` now accepts an array for
  `from` as well as `to`, so several states can share one forward edge —
  `transition [:draft, :rejected, :changes_requested], to: :review`.

### Changed

- `approved?` / the `.approved` scope now exclude custom-action target states, and
  `pending?` / the `.pending` scope treat a *terminal* custom-action target (e.g.
  `cancelled`) as finalized while a *looping* target (e.g. `changes_requested`,
  which re-submits) stays in flight. Workflows without custom actions are
  unaffected — the finalized set remains exactly the approval terminals plus the
  reject state.

## [0.1.0] - 2026-06-05

Initial public release. `signoff` adds concurrency-safe approval workflows
with a complete, immutable audit trail to ActiveRecord models on Rails 7.x
and 8.x, backed by PostgreSQL — no external services required.

### Added

- **Declarative workflow DSL.** `include Signoff` then declare states and
  transitions inside a `signoff do ... end` block. DSL methods:
  `state(name, initial: false)`, `states(*names)`, `initial_state(name)`,
  `transition(from, to:)` (where `to:` accepts a single state or an array),
  `reject_to(state)`, `allow_transition(from_state) { |user[, record]| }`,
  `before_transition { |record, from, to| }`, and
  `after_transition { |record, event| }`. The macro accepts a per-model state
  column override via `signoff(column: :workflow_state) do ... end`.
- **Transition methods.** `submit!`, `approve!`, and `reject!`, each accepting
  `user:`, `comment:`, `metadata:`, `ip_address:`, and `user_agent:` keyword
  arguments (`submit!`/`approve!` also accept `to:` for branching transitions).
  `submit!` and `approve!` advance the single forward transition and differ only
  in the recorded action label; `reject!` moves the record to the configured
  `reject_to` state. Transitions run inside a transaction and roll the in-memory
  state back if anything raises.
- **From-state authorization guards.** `allow_transition` guards are keyed by the
  state the record is currently in. Unauthorized attempts — including the case
  where a guard exists but no user is supplied — raise
  `Signoff::UnauthorizedError`. The non-raising predicates
  `can_approve?(user = nil)` and `can_reject?(user = nil)` report whether a
  transition is currently permitted without raising.
- **Before/after transition callbacks.** `before_transition` runs inside the
  transaction before the state column is written; `after_transition` runs after
  the transaction commits with the persisted event, making it the right place to
  enqueue ActiveJob jobs or send ActionMailer notifications.
- **Immutable PostgreSQL JSONB audit trail.** Every transition writes a
  `Signoff::Event` record (polymorphic `workflowable`, `user`, `action`,
  `from_state`, `to_state`, `comment`, JSONB `metadata`, optional `ip_address`
  and `user_agent`, `created_at`). Persisted events are read-only by default
  (`config.immutable_events`), guaranteeing an append-only history.
- **Audit-trail helpers.** `workflow_history` (the preloadable, chronologically
  ordered events relation), `last_approval`, `last_rejection`, and `approved_by`
  (the user who moved the record into a successful terminal state).
- **State introspection.** `current_state` (returns a `Symbol`), the
  `approved?` / `rejected?` / `pending?` predicates, and auto-generated
  per-state predicates such as `draft?` and `manager_review?`.
- **Query scopes.** `.approved`, `.pending`, `.rejected`, and `.in_state(*states)`,
  all reading from the state column (the source of truth), plus the
  `.signoff_column` and `.signoff_states` introspection
  helpers.
- **Rails generators.** `rails g signoff:install` creates the
  `create_signoff_events` migration (JSONB `metadata` with supporting
  indexes) and a `config/initializers/signoff.rb` initializer.
  `rails g signoff:model ExpenseReport [--column=approval_state]
  [--initial=draft]` adds an indexed state column to the target model's table.
- **Configuration** via `Signoff.configure { |config| ... }`:
  `user_class` (`"User"`), `track_ip_addresses` (`false`), `store_user_agent`
  (`false`), `default_state_column` (`:approval_state`), `event_table_name`
  (`"signoff_events"`), `validate_on_transition` (`false`), `dependent`
  (`:delete_all`), and `immutable_events` (`true`).
- **Request-context capture.** `Signoff::Current` (an
  `ActiveSupport::CurrentAttributes` holding `user`, `ip_address`, and
  `user_agent`) supplies actor and request details to transitions automatically.
  Include `Signoff::Controller` in `ApplicationController` to populate it
  from `current_user` and the incoming request.
- **Typed error hierarchy** under `Signoff::Error`: `DefinitionError`,
  `InvalidTransitionError`, `UnauthorizedError`, `NotConfiguredError`, and
  `MissingColumnError`.
- **Rails 7.x and 8.x support** on Ruby >= 3.2 with PostgreSQL.

[Unreleased]: https://github.com/JijoBose/Signoff/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/JijoBose/Signoff/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/JijoBose/Signoff/releases/tag/v0.1.0

# Expense Approval — `signoff` example app

A minimal, **runnable** Rails 8.0 + PostgreSQL application that demonstrates the
[`signoff`](https://github.com/JijoBose/Signoff) gem end to
end. It models expense reports flowing through a three-stage approval pipeline
with role-based authorization and an immutable audit trail.

```
draft ──▶ manager_review ──▶ finance_review ──▶ approved
            │                    │
            └──────── reject! ───┴──────────────▶ rejected
```

This app depends on the gem **via a path reference** (`gem "signoff",
path: "../.."`), so it always builds against the source in the parent
repository — no published gem required.

## What it demonstrates

- `include Signoff` + a `signoff do ... end` definition
  (`app/models/expense_report.rb`).
- The state stored in the indexed `approval_state` column (source of truth for
  the `.approved` / `.pending` / `.rejected` scopes) plus the immutable
  `signoff_events` audit log.
- `submit!` / `approve!` / `reject!` with `user:` and `comment:`.
- `allow_transition` authorization guards keyed by the **from** state:
  - leaving `manager_review` requires `user.manager?`
  - leaving `finance_review` requires `user.finance_team?`
- `can_approve?` / `can_reject?` predicates (which never raise) and the
  `Signoff::UnauthorizedError` raised by the bang methods.
- An `after_transition` callback that enqueues `WorkflowNotificationJob`
  (`app/jobs/workflow_notification_job.rb`).
- Audit helpers: `current_state`, `workflow_history`, `last_approval`,
  `last_rejection`, `approved_by`.

## Requirements

- Ruby >= 3.1
- PostgreSQL (the gem uses JSONB metadata and a GIN index)
- Bundler

## Setup

From this directory (`examples/expense_approval/`):

```bash
# 1. Install dependencies (resolves the parent gem via the path reference)
bundle install

# 2. Create and migrate the database, then load seed data
bin/rails db:create
bin/rails db:migrate
bin/rails db:seed
```

Database connection details are read from the standard `PG*` environment
variables (`PGHOST`, `PGPORT`, `PGUSER`, `PGPASSWORD`) when present, otherwise
they fall back to a local PostgreSQL on the default host/port. The development
database is `expense_approval_development` (see `config/database.yml`).

If you prefer the raw PostgreSQL tooling, `createdb expense_approval_development`
also works in place of `bin/rails db:create`.

## Run the demo

```bash
bin/rails runner script/demo.rb
```

### What to observe

The demo prints two scenarios:

1. **Happy path** — a fresh report is walked `draft → manager_review →
   finance_review → approved` using the correctly-authorized user at each stage.
   After every step it prints `current_state` and the full `workflow_history`
   (the chronological audit log), then `last_approval`, `approved_by`, and the
   `.approved` / `.pending` scope counts.

2. **Authorization + rejection** — an employee who is *not* a manager attempts
   to approve a report in `manager_review`; `can_approve?` returns `false` and
   the bang method raises `Signoff::UnauthorizedError`. A manager then
   rejects the report (`manager_review → rejected`), and the demo prints
   `last_rejection` and the `.rejected` / `.in_state(:rejected)` results.

Because the app runs ActiveJob with the `:inline` adapter
(`config/application.rb`), each transition's `WorkflowNotificationJob` runs
immediately, and its `[WorkflowNotificationJob] ...` log lines appear
interleaved with the demo output — showing how you would hook notifications or
mailers into `after_transition`.

## Project layout

```
app/
  models/
    application_record.rb      # abstract base
    user.rb                    # manager? / finance_team? helpers
    expense_report.rb          # the workflow definition
  jobs/
    application_job.rb
    workflow_notification_job.rb
config/
  initializers/
    signoff.rb       # Signoff.configure { ... }
  application.rb               # minimal Rails 8.0 app (api_only, inline jobs)
  database.yml                 # PostgreSQL, expense_approval_development
db/
  migrate/                     # app tables, events table, approval_state column
  seeds.rb
script/
  demo.rb                      # bin/rails runner script/demo.rb
```

## Notes

- `db/migrate/20260101000002_create_signoff_events.rb` mirrors what
  `rails g signoff:install` generates; the `approval_state` column
  migration mirrors `rails g signoff:model ExpenseReport`. In a real
  app you would run those generators instead of hand-writing the migrations.
- The configuration in `config/initializers/signoff.rb` uses the gem
  defaults (`user_class = "User"`, immutable events, `:delete_all` dependent
  strategy).

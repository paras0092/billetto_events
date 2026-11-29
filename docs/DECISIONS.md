# Decisions

Each decision: what I chose, what I rejected, and why.

## Setup

| Topic              | Chose                                    | Over                 | Why                                                                                                                                                                                                                |
| ------------------ | ---------------------------------------- | -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Database           | PostgreSQL 15                            | MySQL, SQLite        | jsonb for facts and raw API data, migrations that run inside a transaction, and full upsert support (`unique_by:`). Billetto runs MySQL in production; on MySQL only column types and upsert details would change. |
| Fact storage       | jsonb columns                            | YAML, binary         | Facts stay readable in SQL and in the RES Browser.                                                                                                                                                                 |
| Rails Event Store  | 3.2 (latest)                             | A plain votes table  | Required by the brief and used in Billetto's production. Tables generated with `ruby_event_store:active_record:migration --data-type=jsonb` (the generator was renamed in RES 3).                                  |
| App generation     | `-T --skip-solid --skip-kamal`           | Rails defaults       | RSpec instead of Minitest, Sidekiq as the only job system, no deploy tooling.                                                                                                                                      |
| Background jobs    | Sidekiq + Redis                          | Solid Queue, GoodJob | Matches Billetto's guide; mature retries and a dashboard. Solid Queue would remove Redis and is a fair alternative.                                                                                                |
| Job queues         | critical, default, low                   | One queue            | Slow work cannot block urgent work; read models run on "low" as in the guide.                                                                                                                                      |
| Jobs in tests      | ActiveJob `:test` adapter                | Sidekiq in tests     | Tests run jobs on purpose with `perform_enqueued_jobs`; CI needs no Redis.                                                                                                                                         |
| Secrets            | `.env` + `.env.example`                  | Rails credentials    | A reviewer can run the app with their own keys; credentials would need my master.key.                                                                                                                              |
| Reading config     | `ENV.fetch`                              | `ENV[]`              | Fails at boot when a key is missing, instead of failing later somewhere confusing.                                                                                                                                 |
| Clerk key in tests | Placeholder only in the test environment | Optional key         | Clerk's middleware runs on every request and needs a key; tests never call Clerk.                                                                                                                                  |
| ostruct gem        | Added explicitly                         | Ignoring the warning | clerk-sdk-ruby 9 uses it, and Ruby is moving it out of the standard library.                                                                                                                                       |
| Time zone          | Copenhagen                               | UTC everywhere       | Billetto is Danish, so event times display in Danish time; the database still stores UTC.                                                                                                                          |

## Ruby version

| Topic           | Chose                      | Over            | Why                                                                                                                           |
| --------------- | -------------------------- | --------------- | ----------------------------------------------------------------------------------------------------------------------------- |
| Ruby            | 3.4.13                     | 3.4.7           | Brakeman flagged a critical remote code execution CVE (CVE-2026-132825) in 3.4.7. I upgraded instead of ignoring the warning. |
| Version manager | rbenv with `.ruby-version` | Homebrew's ruby | rbenv pins the exact version for my machine, CI and reviewers; Homebrew always moves to the latest Ruby.                      |

## Testing and CI

| Topic          | Chose                                                                                                 | Over                            | Why                                                                                                                             |
| -------------- | ----------------------------------------------------------------------------------------------------- | ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| Test framework | RSpec                                                                                                 | Minitest                        | Rails Event Store ships RSpec matchers; readable specs.                                                                         |
| Test data      | FactoryBot                                                                                            | YAML fixtures                   | Flexible per test; fixtures get hard to manage.                                                                                 |
| HTTP in tests  | WebMock blocks all real requests                                                                      | Allowing real calls             | A test can never call the real Billetto API by accident.                                                                        |
| Spec types     | `type: :request` set on each spec                                                                     | Inferring the type from folders | Explicit; the generated `rails_helper.rb` doesn't turn on type inference, so URL helpers were missing until I set the type.     |
| CI             | GitHub Actions and `bin/ci`, both running RuboCop, bundler-audit, importmap audit, Brakeman and RSpec | CI without tests                | The pipeline must run the same test tool the tests are written in. Rails generated no test job because of `-T`, so I added one. |

## Working practice

| Topic           | Chose                               | Over          | Why                                                                |
| --------------- | ----------------------------------- | ------------- | ------------------------------------------------------------------ |
| Commit messages | `type(story): description`          | Free text     | Each commit points to a story; the history reads like a changelog. |
| Workflow        | Change, test, commit for every step | Large commits | Every commit leaves the app working and easy to review.            |

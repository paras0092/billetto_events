# Billetto Events

A Rails app that imports public events from the Billetto API, lists them, and
lets signed-in users like or dislike them. Votes are stored as domain events
in Rails Event Store, and the counts on the page are built from those events.
Sign-up, login and logout use Clerk.

**Status:** the import, the events page, Clerk sign-in and voting are done. The
browser test and final checks are next; see [docs/PLANNING.md](docs/PLANNING.md).

## Requirements

- Ruby 3.4.13 (see `.ruby-version`; I use rbenv)
- Rails 8.1.4
- PostgreSQL 15+
- Redis 7+ (Sidekiq job queue)
- A Clerk development application: `CLERK_PUBLISHABLE_KEY`, `CLERK_SECRET_KEY`
  and `CLERK_FRONTEND_API_URL` (Clerk Dashboard → Configure → API keys). The
  app refuses to boot without the secret key, so it's needed for every Rails
  command, including migrations.
- A Billetto API key pair (optional in development: without keys the app
  uses saved fixture data)

## Setup

```bash
bundle install
cp .env.example .env          # then fill in the Clerk and Billetto values
bin/rails db:prepare          # creates and migrates the database
bin/rails billetto:import     # imports the events once
```

## Running

```bash
bin/dev                                      # web server and Sidekiq (Procfile.dev)
```

Or as two separate processes:

```bash
bin/rails server                             # http://localhost:3000
bundle exec sidekiq -C config/sidekiq.yml    # background jobs
```

Tasks:

```bash
bin/rails billetto:import            # import events now (inline)
bin/rails billetto:enqueue_import    # import events on Sidekiq
bin/rails voting:rebuild_counts      # rebuild vote counts from the event store
bin/rails billetto:fixtures          # manual: refresh the saved Billetto responses (needs keys)
```

## Signing in locally

1. Start the app with `bin/dev` (or `bin/rails server`) and open http://localhost:3000.
2. Click **Sign up** and use a Clerk test email, for example `you+clerk_test@example.com`.
   No real email is sent; the verification code is always `424242`.
3. After signing up, the page reloads once and shows your user menu. Sign out from that menu.

## Tests and checks

```bash
bundle exec rspec    # tests
bin/ci               # RuboCop, bundler-audit, importmap audit, Brakeman and RSpec
```

GitHub Actions runs the same checks on every push to `main`, including RSpec
against PostgreSQL 15.

## Architecture

The app follows Billetto's Developer's Guide: every change goes through a
command bus as a command, and commands publish facts (domain events) to Rails
Event Store. Handlers react to those facts: async handlers run in Sidekiq after
the database transaction commits, and the vote counts are updated in the same
transaction as the vote.

| Folder              | Holds                                                                                        |
| ------------------- | -------------------------------------------------------------------------------------------- |
| `app/domain/`       | Business modules: `Catalog` (imported events) and `Voting` (votes and the counts read model) |
| `app/integrations/` | The Billetto API layer (anti-corruption layer)                                               |
| `lib/`              | Infrastructure: facts, event store wrapper, command bus, handlers                            |

Details: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Vote integrity

Every guarantee below is enforced in code and proven by a test.

| Guarantee                                                                             | How                                                                                                                                                                             | Proven by                                                                                                                           |
| ------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| Only signed-in users can vote                                                         | `require_authentication!` on `VotesController`; the user ID comes only from the verified Clerk session, never from params                                                       | `spec/requests/votes_spec.rb`: a guest gets 303 (HTML) or 401 (JSON); a `user_id` param is ignored                                  |
| One vote per user per event; changing it is allowed; the same vote again does nothing | `Voting::VotePolicy` decides from the user's own vote stream (`Voting$Vote$<event>$<user>`)                                                                                     | `spec/domain/voting/vote_policy_spec.rb` (all 6 cases), `spec/domain/voting/service_spec.rb`                                        |
| Double-clicks and two tabs never count twice                                          | Optimistic concurrency: `expected_version` on the per-(event, user) stream, inside a savepoint, re-read and retry up to 3 times                                                 | `service_spec.rb` "retries a real conflict and records nothing twice" (a real PostgreSQL conflict) and "gives up after 3 conflicts" |
| Only real events can be voted on                                                      | Command validation (`Catalog::Event.exists?`) plus a foreign key from the counts to `catalog_events`                                                                            | `service_spec.rb`, `spec/domain/voting/event_vote_count_spec.rb`                                                                    |
| Counts always match the votes                                                         | A sync projection in the same transaction as the vote; atomic `update_counters`; check constraints `likes >= 0` and `dislikes >= 0`; if counting fails, the vote rolls back too | `spec/domain/voting/count_votes_spec.rb` "rolls the vote back when counting fails"                                                  |
| Counts can be rebuilt from history                                                    | `bin/rails voting:rebuild_counts` locks the counts table and replays every vote fact through the same projection                                                                | `count_votes_spec.rb` "rebuilds the same counts from the facts" and "repairs wrong counts on rebuild"                               |
| No vote spam                                                                          | Rails 8 `rate_limit`: 30 votes per minute per user                                                                                                                              | `votes_spec.rb` "limits how fast one user can vote" and "rate limits each user separately"                                          |

**Limits:** one person with several Clerk accounts can vote once per account.
Withdrawing a vote is out of scope.

## Decisions

See [docs/DECISIONS.md](docs/DECISIONS.md).

## What I'd do next

- Schedule the import (for example with sidekiq-cron) instead of running it by hand.
- Prevent overlapping imports with a PostgreSQL advisory lock (today the unique
  index stops duplicates, and the job retries).
- Withdraw a vote: a `VoteWithdrawn` fact; the policy and the count deltas extend naturally.
- Show the user's own vote on the buttons (`aria-pressed`), using a small per-user read model.
- An async counts projection if counting gets expensive. It would need an
  applied-facts table for idempotency and tolerance for out-of-order processing.
- Rebuild the counts into a new table and swap it in, so votes never wait
  during a rebuild of large data.
- Keyset paging on the events page, because large offsets get slow.

## Use of AI tools

I used an AI assistant (Claude) during this assignment for:

- **Setup guidance:** planning the setup steps and explaining the configuration
  and CI options, which I then applied and tested myself.
- **Debugging setup issues:** for example, upgrading Ruby from 3.4.7 to 3.4.13
  after Brakeman flagged a CVE, the renamed Rails Event Store generator, the
  Clerk secret key needed at boot, and the missing `ostruct` dependency.
- **Documentation:** drafting the wording of this README and the docs.

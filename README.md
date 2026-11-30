# Billetto Events

A Rails app that imports public events from the Billetto API, lists them, and
lets signed-in users like or dislike them. Votes are stored as domain events
in Rails Event Store, and the counts on the page are built from those events.
Sign-up, login and logout use Clerk.

**Status:** setup, foundation, the Billetto integration, the import and the events
page with Clerk sign-in are done. Voting is next; see [docs/PLANNING.md](docs/PLANNING.md).

## Requirements

- Ruby 3.4.13 (see `.ruby-version`; I use rbenv)
- Rails 8.1.4
- PostgreSQL 15+
- Redis 7+ (Sidekiq job queue)
- A Clerk development application. Its keys are needed for every Rails
  command, including migrations, because the app refuses to boot without them.
- A Billetto API key pair (optional in development: without keys the app
  uses saved fixture data)
- `CLERK_FRONTEND_API_URL`: Clerk Dashboard → Configure → API keys (a public value)

## Setup

```bash
bin/rails server                             # http://localhost:3000
bundle exec sidekiq -C config/sidekiq.yml    # background jobs
bin/rails billetto:import                    # import events now (inline)
bin/rails billetto:enqueue_import            # import events on Sidekiq
```

## Running

```bash
bin/rails server                             # http://localhost:3000
bundle exec sidekiq -C config/sidekiq.yml    # background jobs
```

The app runs as two processes, the web server and the Sidekiq worker. Both are
listed in `Procfile.dev`.

## Tests and checks

```bash
bundle exec rspec    # tests
bin/ci               # RuboCop, bundler-audit, importmap audit, Brakeman and RSpec
```

GitHub Actions runs the same checks on every push to `main`, including RSpec
against PostgreSQL 15.

## Architecture

The app follows Billetto's Developer's Guide: every change goes through a
command bus as a command, commands publish facts (domain events) to Rails Event
Store, and handlers react to those facts in Sidekiq after the database
transaction commits.

| Folder              | Holds                                                   |
| ------------------- | ------------------------------------------------------- |
| `app/domain/`       | Business modules (catalog of events, voting)            |
| `app/integrations/` | The Billetto API layer (anti-corruption layer)          |
| `app/read_models/`  | Tables built from facts, for display                    |
| `lib/`              | Infrastructure: facts, event store wrapper, command bus |

Details: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Vote integrity

To be completed with the voting story: one vote per user per event, changing a
vote, and two clicks arriving at the same time.

## Decisions

See [docs/DECISIONS.md](docs/DECISIONS.md).

## What I'd do next

- Schedule the import (for example with sidekiq-cron) instead of running it by hand.
- Prevent overlapping imports with a PostgreSQL advisory lock (today the unique
  index stops duplicates, and the job retries).

## Use of AI tools

I used an AI assistant (Claude) during this assignment for:

- **Setup guidance:** planning the setup steps and explaining the configuration
  and CI options, which I then applied and tested myself.
- **Debugging setup issues:** for example, upgrading Ruby from 3.4.7 to 3.4.13
  after Brakeman flagged a CVE, the renamed Rails Event Store generator, the
  Clerk secret key needed at boot, and the missing `ostruct` dependency.
- **Documentation:** drafting the wording of this README and the docs.

I wrote the implementation and the specs myself, ran every command and test,
and the decisions in `docs/DECISIONS.md` are my own.

## Signing in locally

1. Start the app with `bin/dev` (or `bin/rails server`) and open http://localhost:3000.
2. Click **Sign up** and use a Clerk test email, for example `you+clerk_test@example.com`.
   No real email is sent; the verification code is always `424242`.
3. After signing up, the page reloads once and shows your user menu. Sign out from that menu.

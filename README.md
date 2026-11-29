# Billetto Events

A Rails app that imports public events from the Billetto API, lists them, and
lets signed-in users like or dislike them. Votes are stored as domain events
in Rails Event Store, and the counts on the page are built from those events.
Sign-up, login and logout use Clerk.

**Status:** setup is done (Rails, PostgreSQL, Rails Event Store tables, Sidekiq,
RSpec, CI). The features are being built story by story; see
[docs/PLANNING.md](docs/PLANNING.md) for what is done and what is next.

## Requirements

- Ruby 3.4.13 (see `.ruby-version`; I use rbenv)
- Rails 8.1.4
- PostgreSQL 15+
- Redis 7+ (Sidekiq job queue)
- A Clerk development application. Its keys are needed for every Rails
  command, including migrations, because the app refuses to boot without them.
- A Billetto API key pair (needed from the import story onwards)

## Setup

```bash
git clone https://github.com/paras0092/billetto_events.git
cd billetto_events
bundle install
cp .env.example .env    # fill in your Clerk (and later Billetto) keys
bin/rails db:setup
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

More detail will go in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) as each
part is built.

## Vote integrity

To be completed with the voting story: one vote per user per event, changing a
vote, and two clicks arriving at the same time.

## Decisions

See [docs/DECISIONS.md](docs/DECISIONS.md).

## What I'd do next

To be completed at the end of the timebox.

## Use of AI tools

I used an AI assistant (Claude) during this assignment for:

- **Setup guidance:** planning the setup steps and explaining the configuration
  and CI options, which I then applied and tested myself.
- **Debugging setup issues:** for example, upgrading Ruby from 3.4.7 to 3.4.13
  after Brakeman flagged a CVE, the renamed Rails Event Store generator, the
  Clerk secret key needed at boot, and the missing `ostruct` dependency.
- **Documentation:** drafting the wording of this README and the docs.

I ran every command and test myself, and the decisions in
`docs/DECISIONS.md` are my own.

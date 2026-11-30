# Architecture

## Commands in, facts out

Every change in the app is a **command** (a request, such as "upvote this
event") sent through the **command bus**. A command checks its rules and
publishes **facts** (records of what happened, such as `EventUpvoted`) to Rails
Event Store. **Handlers** react to facts: async handlers run in Sidekiq after
the database transaction commits, and the vote counts projection runs
synchronously in the same transaction. Pages read from **read models**, tables
built from facts.

## Where each concept lives

| Developer's Guide concept                         | File                                                                                                 |
| ------------------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| Fact with `SCHEMA` and `stream_names`             | `lib/fact.rb`                                                                                        |
| `event_store.publish(fact)` without a stream name | `lib/event_store.rb`                                                                                 |
| `include EventStoreInjector`                      | `lib/event_store_injector.rb`                                                                        |
| Executable command, command handler               | `lib/command.rb`                                                                                     |
| Command bus                                       | `lib/command/bus.rb` and its steps in `lib/command/`                                                 |
| `include CommandBusInjector`                      | `lib/command_bus_injector.rb`                                                                        |
| `Handler.async(queue:)`, `subscribes_to`          | `lib/handler.rb`                                                                                     |
| `ApplicationSubscriptions`                        | `lib/application_subscriptions.rb`                                                                   |
| Event store client, RES Browser                   | `config/initializers/rails_event_store.rb`, `config/routes.rb`                                       |
| Authentication (`current_user_id`, guard)         | `app/controllers/application_controller.rb`                                                          |
| Sign-in UI (clerk-js, Stimulus)                   | `app/helpers/clerk_helper.rb`, `app/javascript/controllers/clerk_auth_controller.js`                 |
| Voting facts and stream names                     | `app/domain/voting.rb`                                                                               |
| Vote state, rules, commands, handler              | `app/domain/voting/`                                                                                 |
| Vote counts read model and rebuild                | `app/domain/voting/count_votes.rb`, `app/domain/voting/event_vote_count.rb`, `lib/tasks/voting.rake` |
| Vote endpoint                                     | `app/controllers/votes_controller.rb`                                                                |

## Command bus steps

| Step            | Job                                                                                   |
| --------------- | ------------------------------------------------------------------------------------- |
| Validation      | Rejects invalid commands before any transaction                                       |
| Instrumentation | Emits `command.billetto_events` around the whole command                              |
| Transaction     | All records and facts of a command commit or roll back together                       |
| Correlation     | Stamps every fact with `correlation_id` and, when triggered by a fact, `causation_id` |
| Dispatcher      | Runs executable commands, or sends plain commands to their handler                    |

## Handlers

Async handlers (`include Handler.async(queue: "low")`) run in Sidekiq only after
the transaction commits; nothing is queued if a command rolls back. Sync handlers
run inside the transaction and are not used for external side effects. The only
sync handler is `Voting::CountVotes`, so a vote and its count commit together.

## Billetto integration

`app/integrations/billetto` is an anti-corruption layer. Nothing outside it knows
Billetto's URLs, headers, field names or HTTP errors.

| Class                    | Job                                                                                         |
| ------------------------ | ------------------------------------------------------------------------------------------- |
| `Billetto::Adapter`      | `GET /api/v3/public/events` with `Api-Keypair`, timeouts, retries; returns `Billetto::Page` |
| `Billetto::Page`         | One page of raw events and the cursor for the next page                                     |
| `Billetto::EventMapper`  | Maps one raw event to our attributes; returns errors instead of raising                     |
| `Billetto::FakeAdapter`  | Same interface, serves the fixtures; used in tests                                          |
| `Billetto.build_adapter` | Picks the adapter for the environment                                                       |

Field mapping (from real responses):

| Our attribute           | Billetto field          | Notes                                    |
| ----------------------- | ----------------------- | ---------------------------------------- |
| `external_id`           | `id`                    | String                                   |
| `title`                 | `title`                 | Stripped                                 |
| `description`           | `description`           | Plain text, may be truncated by Billetto |
| `starts_at` / `ends_at` | `startdate` / `enddate` | ISO 8601 UTC                             |
| `image_url`             | `image_link`            |                                          |
| `url`                   | `url`                   |                                          |

Paging: `has_more` says whether another page exists; the cursor is the `after`
value in `next_url`. Requests always go to the configured base URL.

## Import flow

1. `ImportEventsJob` (Sidekiq, queue `default`) or `bin/rails billetto:import`
   runs `Catalog::SyncFromBilletto`.
2. The sync asks the Billetto adapter for one page. The HTTP call happens
   outside any database transaction.
3. It sends `Catalog::ImportEvents(events: page)` through the command bus:
   one short transaction per page.
4. `Catalog::Service` maps each event (`Billetto::EventMapper`), loads the
   existing rows in one query, and inserts, updates or leaves each event
   unchanged. Invalid events are logged and skipped.
5. It publishes `EventImported` or `EventUpdated` for real changes, and one
   `EventsBatchImported` per page.
6. The sync repeats until the last page (at most 100 pages; a repeated cursor
   raises).

Retries: the adapter retries each HTTP call; the job retries the whole sync for
`Unavailable` and `RateLimited`, and discards `Unauthorized` and
`InvalidResponse` with an error log.

## Events page

`EventsController#index` is a read-only query: no command, no bus.
It reads `Catalog::Event.upcoming` (events not yet finished, ordered by
`starts_at, id`), 20 per page, loading one extra row to know whether a next page
exists. The page number is clamped to `1..10_000`. Billetto text is always
escaped; external links use `rel="noopener noreferrer"`.

## Authentication

    Browser ── clerk-js (Clerk's forms) ──▶ Clerk
       │  sets the __session cookie (a JWT signed by Clerk)
       ▼
    Clerk Rack middleware ── verifies the signature
       ▼
    ApplicationController#current_user_id  (clerk.user_id, no API call)
       ▼
    require_authentication!  ── guest: 303 to home (HTML/Turbo) or 401 (other)

Sign-in flow:

1. The layout loads clerk-js (`@clerk/clerk-js@6` and `@clerk/ui@1`) when the
   Clerk public keys are set.
2. The `clerk-auth` Stimulus controller waits for it and calls `Clerk.load()`.
3. "Sign in" and "Sign up" open Clerk's modal forms.
4. Clerk signs the user in and sets the `__session` cookie.
5. The page was rendered for a guest, so the controller reloads it once
   (guarded by a `sessionStorage` flag, so it can never loop).
6. The server verifies the cookie, `signed_in?` is true, and the user menu shows.
7. "Sign out" in the menu clears the cookie and returns to the home page.

`current_user_id` is the only place that reads the user ID, so specs stub it
(`sign_in_as`) and a Clerk change stays in one method.

## Voting

Write path:

    👍 button (button_to: POST with CSRF token)
      → POST /events/:event_id/votes/:direction        (direction: up or down)
      → VotesController       require_authentication!, rate limit, user_id from the session only
      → command bus           Voting::Upvote / Voting::Downvote (validates that the event exists)
      → Voting::Service
          1. read Voting$Vote$<event>$<user>        → VoteState (vote, version)
          2. VotePolicy.decide                      → EventUpvoted / EventDownvoted, or nothing
          3. publish with expected_version: version, inside a savepoint
          4. on WrongExpectedEventVersion: re-read and decide again (max 3 attempts)
      → Voting::CountVotes (sync handler, same transaction)
          insert the counts row if missing, then update_counters with the deltas

Read path: `EventsController#index` loads a page of events, then the counts for
those events in one query (`where(event_id: ids).index_by`). A missing row means 0 / 0.

Deltas come from `previous_vote` alone:

| Fact      | previous_vote | likes | dislikes |
| --------- | ------------- | ----- | -------- |
| Upvoted   | nil           | +1    | 0        |
| Upvoted   | "down"        | +1    | −1       |
| Downvoted | nil           | 0     | +1       |
| Downvoted | "up"          | −1    | +1       |

Rebuild: `bin/rails voting:rebuild_counts` locks `voting_event_vote_counts` in
`EXCLUSIVE` mode, deletes it, reads every vote fact in order and applies the
same `CountVotes` logic.

## Streams

| Stream                                    | Holds                                                                     |
| ----------------------------------------- | ------------------------------------------------------------------------- |
| `Catalog$Event$<id>`                      | `EventImported` and `EventUpdated` for one catalog event                  |
| `Catalog$Imports`                         | `EventsBatchImported` for every page, and every `EventImported`           |
| `Voting$Vote$<event_id>$<user_id>` (main) | One user's vote history on one event; its version is the concurrency lock |
| `Voting$Event$<event_id>` (link)          | All votes on one event                                                    |
| `Voting$User$<user_id>` (link)            | Everything one user voted on                                              |

Stream names are built only in `Voting.vote_stream`, `Voting.event_stream` and
`Voting.user_stream`.

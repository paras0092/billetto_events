# Architecture

## Commands in, facts out

Every change in the app is a **command** (a request, such as "upvote this
event") sent through the **command bus**. A command checks its rules and
publishes **facts** (records of what happened, such as `EventUpvoted`) to Rails
Event Store. **Handlers** react to facts in Sidekiq, after the database
transaction commits. Pages read from **read models**, tables built from facts.

## Where each concept lives

| Developer's Guide concept                         | File                                                           |
| ------------------------------------------------- | -------------------------------------------------------------- |
| Fact with `SCHEMA` and `stream_names`             | `lib/fact.rb`                                                  |
| `event_store.publish(fact)` without a stream name | `lib/event_store.rb`                                           |
| `include EventStoreInjector`                      | `lib/event_store_injector.rb`                                  |
| Executable command, command handler               | `lib/command.rb`                                               |
| Command bus                                       | `lib/command/bus.rb` and its steps in `lib/command/`           |
| `include CommandBusInjector`                      | `lib/command_bus_injector.rb`                                  |
| `Handler.async(queue:)`, `subscribes_to`          | `lib/handler.rb`                                               |
| `ApplicationSubscriptions`                        | `lib/application_subscriptions.rb`                             |
| Event store client, RES Browser                   | `config/initializers/rails_event_store.rb`, `config/routes.rb` |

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
run inside the transaction and are not used for external side effects.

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

## Streams

To be added with the import (Part 4) and voting (Part 6).

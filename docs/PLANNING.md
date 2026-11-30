# Planning

## Goal

Show backend architecture, system design and side-effect handling, following
Billetto's Developer's Guide: import public events from the Billetto API, list
them, and let signed-in users vote, with votes stored in Rails Event Store.

## Timebox

3 days (29 Nov – 1 Dec). Anything not finished is listed under "Future work"
with its design.

## Stories

| ID   | Epic           | Story                                                            | Status                             |
| ---- | -------------- | ---------------------------------------------------------------- | ---------------------------------- |
| S1.1 | Foundation     | App setup (Rails, PostgreSQL, Sidekiq, configuration)            | Done                               |
| S1.2 | Foundation     | Event store base (tables, client, Fact, EventStore)              | Done                               |
| S1.3 | Foundation     | Command bus, handlers, subscriptions                             | Done                               |
| S2.1 | Billetto API   | API client (auth, paging, retries, own errors)                   | Planned                            |
| S2.2 | Billetto API   | Data validation (mapper), checked against a real sample response | Planned                            |
| S2.3 | Billetto API   | Fake adapter for tests                                           | Planned                            |
| S3.1 | Ingestion      | Event model and validations                                      | Planned                            |
| S3.2 | Ingestion      | Idempotent import, background job, rake task                     | Planned                            |
| S4.1 | Display        | Events page with title, date, image, description and vote counts | Planned                            |
| S5.1 | Clerk          | Sign up, sign in, sign out                                       | In progress: secret key configured |
| S5.2 | Clerk          | Only signed-in users can vote                                    | Planned                            |
| S5.3 | Clerk          | Votes store the Clerk user ID                                    | Planned                            |
| S6.1 | Voting         | Cast a vote (facts, streams, command)                            | Planned                            |
| S6.2 | Voting         | Vote rules (one per user, change vote, concurrent clicks)        | Planned                            |
| S6.3 | Voting         | Vote counts (read model, rebuild script)                         | Planned                            |
| S7.1 | Tests and docs | Test setup and CI running RSpec                                  | Done                               |
| S7.2 | Tests and docs | Browser test (sign up, log in, vote, log out)                    | Planned                            |
| S7.3 | Tests and docs | README and documentation                                         | In progress                        |

## Required test categories

| Category           | Planned spec                                                                             |
| ------------------ | ---------------------------------------------------------------------------------------- |
| Data model         | `spec/domain/catalog/event_spec.rb`: validations, unique index and date check constraint |
| Login and security | Guest is blocked from voting; signed-in user can vote                                    |
| Event tracking     | Votes publish the right facts with the user ID; counts are correct                       |
| Browser            | Sign up, log in, vote, log out                                                           |

## Assumptions

- One vote per user per event; a user can switch between like and dislike.
- Events are matched by Billetto's own ID.
- The import runs in the background, never on page load.
- The events page shows events that have not ended yet.
- Only events with `state: "published"` are imported; others are skipped and logged.

## Commit convention

`type(story): description`, for example `feat(S6.1): add voting facts`.
Types: feat, fix, test, chore, ci, docs, refactor, style.

## Future work

To be filled in at the end of the timebox.

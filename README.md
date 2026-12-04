# book_lib

A Rails 8 + PostgreSQL application for library staff. It manages books, readers and loans, and
emails readers a reminder 3 days before a loan's due date and on the due date. The JSON API is what
the brief asks for. A small staff interface under `/ui` uses the same services.

## Contents

- [Run it](#run-it)
- [Example requests](#example-requests)
- [How I read the brief](#how-i-read-the-brief)
- [Architecture](#architecture)
- [Database model](#database-model)
- [Technical decisions](#technical-decisions)
- [Beyond the brief, and why](#beyond-the-brief-and-why)
- [Limitations](#limitations)
- [What I would do next](#what-i-would-do-next)

## Run it

The only requirement is Docker with Compose v2. Every command runs inside the containers, so
no host Ruby or PostgreSQL is needed.

```sh
docker compose up
```

This starts three services: `db` (PostgreSQL), `web` (API and staff interface on port 3000) and
`worker` (Solid Queue with the hourly reminder sweep). On first start the database is created,
migrated and seeded, and no further commands are needed.

- JSON API: <http://localhost:3000/books>
- API documentation: <http://localhost:3000/api-docs>
- Staff interface: <http://localhost:3000/ui> (also reachable from `/`)

The seeds contain two copies of *Solaris* under one catalogue entry. Copy `000123` is on loan to
Anna Kowalska (card `100001`) and due in three days. Copy `000124` is on the shelf and has one
past loan. Seed dates are relative to the first start. On an old volume, run
`docker compose down -v` to reset them.

### API documentation

Open <http://localhost:3000/api-docs> while the stack is running. It is Swagger UI over the
OpenAPI file `swagger/v1/swagger.yaml`: every endpoint is listed with its request, responses and
error codes, and "Try it out" sends the request to the running application. The staff interface
links to the same page as "API docs" in its top bar.

### Tests and linters

Run every check in one go (setup, RuboCop, bundler-audit, importmap audit, Brakeman, tests, seeds):

```sh
docker compose run --rm web bin/ci
```

Or run them one at a time:

```sh
docker compose run --rm web bin/rails test       # Minitest, coverage gate at 90%
docker compose run --rm web bin/rubocop
docker compose run --rm web bin/brakeman
docker compose run --rm web bin/bundler-audit
```

CI (`.github/workflows/ci.yml`) runs the same checks and builds the image.

### Everyday commands

```sh
docker compose up -d --build --wait            # start in the background, rebuilt from current code
docker compose ps                              # service status
docker compose logs -f web worker              # follow logs
docker compose exec web bin/rails console      # Rails console
docker compose down                            # stop (data is kept)
docker compose down -v                         # stop and delete the database volume
```

### Where reminders show up

Email is simulated: nothing is sent.

- **Worker log.** The sweep runs once when the worker starts and then every hour. Each reminder
  writes one structured line. The seeded loan is due in three days, so right after
  `docker compose up` the log shows a pre-due reminder for Anna:

  ```sh
  docker compose logs worker | grep event=reminder
  # event=reminders.sweep pre_due=1 due_today=0
  # event=reminder.sent borrowing_id=1 kind=pre_due to=anna@example.com due_on=…
  ```

- **Manual sweep.** `docker compose exec worker bin/rails runner 'SendDueRemindersJob.perform_now'`.
  The sweep is idempotent, so running it again sends nothing new.
- **Mailer previews.** <http://localhost:3000/rails/mailers> renders both emails.

## Example requests

Every endpoint, response shape and error code is documented at
<http://localhost:3000/api-docs>. The same session with `curl`:

```sh
curl -s localhost:3000/books
curl -s -X POST localhost:3000/readers -H 'Content-Type: application/json' \
  -d '{"card_number":"100009","name":"Jan Nowak","email":"jan@example.com"}'
curl -s -X POST localhost:3000/books -H 'Content-Type: application/json' \
  -d '{"serial_number":"000999","title":"Lalka","author":"Bolesław Prus"}'
curl -s -X POST localhost:3000/books/000999/borrow -H 'Content-Type: application/json' \
  -d '{"card_number":"100009"}'
curl -s localhost:3000/books/000999
curl -s -X POST localhost:3000/books/000999/return
curl -s -X DELETE localhost:3000/books/000999 -o /dev/null -w '%{http_code}\n'   # 204
```

Errors always use the same envelope: `{ "error": { "code", "message", "details" } }`. The status
codes are `404` for a missing resource, `409` for a state conflict such as borrowing a copy that is
already on loan, and `422` for invalid data.

## How I read the brief

The brief fixes a small set of things: the fields of a book and a reader, five API operations, a
30-day loan, two reminder emails, Rails, PostgreSQL and `docker compose up`. It leaves the rest
open, so these are the readings I chose, and why.

- **A "book" is a physical copy.** The brief gives each book a unique serial number and its own
  loan state, which describes an object on a shelf, not a title. A library usually owns several
  copies of one title, so title and author live on a catalogue entry and each copy has its own
  serial number, availability and history. The `/books` endpoints address copies.
- **Staff supply the six-digit numbers.** Serial numbers are printed on the book and card numbers
  on the library card. The system records them; it does not invent them. They are stored as
  strings so that `000042` keeps its leading zeros.
- **Reminder days are calendar days.** "3 days before the due date" and "on the due date" mean
  dates for a reader in one place, not offsets of exactly 72 hours. They are evaluated in the
  library's time zone (`LIBRARY_TIME_ZONE`, default `UTC`).
- **Deleting a book must not delete history.** The brief asks for both "delete a book" and "the
  full history of its borrowings". A hard delete would destroy loan records that also belong to
  readers, so delete is a soft delete, and it is refused while the copy is on loan.
- **Readers have to come from somewhere.** The brief describes readers but gives no way to create
  them, and borrowing needs one. I added two reader endpoints rather than rely on seed data.
- **Left out on purpose:** authentication (the brief allows it), real email delivery (the brief
  allows it), overdue notices after the due date, fines, reservations, loan extensions, and
  editing of books or readers. None is asked for, and each would be a guess at requirements.

## Architecture

One Rails application, one database, two processes started from the same image.

```mermaid
flowchart LR
  staff["Library staff (browser)"]
  client["API client"]

  subgraph web["web: Rails, port 3000"]
    api["JSON API"]
    ui["Staff interface /ui"]
    docs["Swagger UI /api-docs"]
    core["Services and models"]
    api --> core
    ui --> core
  end

  subgraph worker["worker: Solid Queue"]
    scheduler["Hourly scheduler"]
    sweep["SendDueRemindersJob"]
    mail["ReminderMailer job"]
    scheduler --> sweep
    sweep --> mail
  end

  db[("PostgreSQL: library data and job tables")]
  log["Log: one line per reminder"]

  client --> api
  staff --> ui
  staff --> docs
  docs --> api
  core --> db
  sweep --> db
  mail --> log
```

- **`web`** serves the JSON API, the staff interface and the API documentation. On start it
  prepares the database and, the first time, seeds it.
- **`worker`** runs Solid Queue: the scheduler that enqueues the reminder sweep every hour, and
  the workers that run the sweep and the mail jobs. It also enqueues one sweep when it starts, so
  a reviewer does not wait up to an hour for the first one.
- **`db`** is PostgreSQL. It holds the library data and the job queue.

The web process keeps working when the worker is down; only reminders wait.

### Layers

| Layer | Location | Responsibility |
|---|---|---|
| Routes | `config/routes.rb` | JSON endpoints, the staff interface under `/ui`, the API docs at `/api-docs` |
| API controllers | `app/controllers` | Whitelist parameters, call a model or service, render JSON. No business rules |
| Interface controllers | `app/controllers/ui` | The same models and services, rendered as HTML |
| Services | `app/services` | `Books::Add`, `Books::Delete`, `Borrowings::Borrow`, `Borrowings::Return`. Each has one `.call` and raises a typed error when a rule is broken |
| Models | `app/models` | `CatalogEntry`, `Book`, `Reader`, `Borrowing`: associations, validations, scopes |
| Serializers | `app/serializers` | Plain Ruby classes that build the JSON shapes |
| Errors | `app/errors/library_error.rb` | One class per rule violation, carrying its code and HTTP status |
| Job | `app/jobs` | `SendDueRemindersJob`, the reminder sweep |
| Mailer | `app/mailers` | `ReminderMailer` with `pre_due` and `due_today` |

Every rule lives in a service or in the database, so the API and the staff interface cannot
disagree: both call the same code.

### Borrowing a book

```mermaid
sequenceDiagram
  participant S as Staff
  participant C as BooksController
  participant B as Borrowings Borrow
  participant D as PostgreSQL

  S->>C: POST /books/000124/borrow with card_number
  C->>B: call(serial_number, card_number)
  B->>D: BEGIN
  B->>D: lock the copy row (SELECT FOR UPDATE)
  B->>D: lock the reader row (SELECT FOR UPDATE)
  B->>D: does the copy have an open loan?
  B->>D: does the reader hold another copy of this title?
  B->>D: INSERT borrowing, due_at = now + 30 days
  B->>D: COMMIT
  B-->>C: borrowing
  C-->>S: 201 Created
```

If a check fails the service raises a typed error and the controller answers `404` or `409`.
Nothing is scheduled at this point; the reminder sweep finds the loan later by its due date.

### Sending a reminder

```mermaid
sequenceDiagram
  participant Q as Scheduler
  participant J as SendDueRemindersJob
  participant D as PostgreSQL
  participant M as ReminderMailer job
  participant L as Log

  Q->>J: every hour
  J->>D: open loans due in 1 to 3 days, not yet reminded
  J->>D: open loans due today or earlier, not yet reminded
  loop each loan
    J->>D: BEGIN
    J->>D: claim (set the sent-at column only if still NULL and the loan is open)
    J->>D: enqueue the mail job (a row in the same database)
    J->>D: COMMIT
  end
  D-->>M: mail job picked up by a worker
  M->>D: read the loan (skip if returned meanwhile)
  M->>L: event=reminder.sent with recipient and due date
```

## Database model

```mermaid
erDiagram
  CATALOG_ENTRIES ||--o{ BOOKS : "groups copies"
  BOOKS ||--o{ BORROWINGS : "is lent in"
  READERS ||--o{ BORROWINGS : "borrows in"
  CATALOG_ENTRIES ||--o{ BORROWINGS : "title of the loan"

  CATALOG_ENTRIES {
    bigint id PK
    uuid catalog_id UK "public ID, generated by the database"
    string title
    string author
    timestamptz created_at
    timestamptz updated_at
  }
  BOOKS {
    bigint id PK
    bigint catalog_entry_id FK
    string serial_number UK "six digits"
    timestamptz deleted_at "set on soft delete"
    timestamptz created_at
    timestamptz updated_at
  }
  READERS {
    bigint id PK
    string card_number UK "six digits"
    string name
    string email UK "stored lower-cased"
    timestamptz created_at
    timestamptz updated_at
  }
  BORROWINGS {
    bigint id PK
    bigint book_id FK
    bigint reader_id FK
    bigint catalog_entry_id FK "copied from the book"
    timestamptz borrowed_at
    timestamptz due_at "borrowed_at plus 30 days"
    timestamptz returned_at "NULL while the loan is open"
    timestamptz pre_due_reminder_sent_at
    timestamptz due_reminder_sent_at
    timestamptz created_at
    timestamptz updated_at
  }
```

Internal `id`s never leave the application. Copies are addressed by serial number, readers by card
number, catalogue entries by `catalog_id`. All timestamps are `timestamptz` in UTC. Solid Queue's
own tables live in the same database and are not shown.

Every rule that matters is enforced in the database as well as in the model, so the data stays
correct even if application code is bypassed:

| Rule | Enforced by |
|---|---|
| Serial and card numbers are exactly six digits | `CHECK` on `books.serial_number` and `readers.card_number` |
| Serial number is unique, also against deleted copies | Unique index on `books.serial_number` |
| Card number and email are unique | Unique indexes on `readers`; the model lower-cases the email first |
| Title, author and reader name are not blank | `NOT NULL` plus `CHECK` constraints |
| A copy has at most one open loan | Unique index on `borrowings (book_id) WHERE returned_at IS NULL` |
| A reader holds at most one copy of a title | Unique index on `borrowings (reader_id, catalog_entry_id) WHERE returned_at IS NULL` |
| A loan's `catalog_entry_id` is really its copy's | Composite foreign key `(book_id, catalog_entry_id)` to `books (id, catalog_entry_id)` |
| A loan is due after it starts and returned no earlier | `CHECK (due_at > borrowed_at)` and `CHECK (returned_at IS NULL OR returned_at >= borrowed_at)` |
| Copies, readers and entries with loans cannot vanish | Foreign keys with `ON DELETE RESTRICT` |
| The sweep reads only open loans, by due date | Index on `borrowings (due_at) WHERE returned_at IS NULL` |

### The life of a copy

```mermaid
stateDiagram-v2
  [*] --> Available: POST /books
  Available --> OnLoan: borrow
  OnLoan --> Available: return
  Available --> Withdrawn: DELETE /books (soft delete)
  OnLoan --> OnLoan: DELETE refused with 409
  Withdrawn --> [*]
```

None of these states is a column. A copy is on loan when it has a borrowing with
`returned_at IS NULL`, and withdrawn when `deleted_at` is set. A stored status flag would be a
second source of truth that can drift from the loan records.

## Technical decisions

Each entry says what I decided, why, and what I turned down.

**Identifiers are strings supplied by staff.** They are validated as exactly six digits in the
model and by a `CHECK`. I rejected integer columns, which lose leading zeros, and server-generated
numbers, which would need collision handling for a need the brief does not state.

**Catalogue entries group independently loanable copies.** An entry holds the title, author and a
public UUID; a `Book` row is one physical copy. `quantity` and `available_quantity` are counted
from the copies, never stored. Two entries may share a title and author, because text alone cannot
tell two editions apart; staff choose the entry when adding a copy.

**Concurrency is handled with row locks, and unique indexes behind them.** Borrow, return and
delete each run in a transaction that locks the copy's row, so "borrow while being deleted" and
"two borrows of one copy" cannot interleave. Borrow also locks the reader's row, always after the
copy's, because two staff lending two different copies of one title to the same reader would
otherwise lock different rows and both succeed. Only borrow takes two locks and always in the
same order, so no deadlock is possible. The partial unique indexes are the final guard, and a
violation is translated to the same `409`. I rejected an index alone (it cannot stop a delete
racing a borrow), an application check alone (a race), and optimistic locking (more code for the
same result). Tests race real threads on real connections for both cases.

**Delete is a soft delete, refused while the copy is on loan.** It sets `deleted_at`; the copy
disappears from every endpoint, its loans remain, and its serial number stays reserved. I rejected
a hard delete with cascade (it loses history) and refusing whenever history exists (most books
would become undeletable).

**Time is stored in UTC and compared in the library's zone.** `due_at` is stored on the loan as
`borrowed_at + 30 days`, so the sweep can filter on an indexed column. The 30-day term and the
3-day lead are constants in the code, because the brief fixes both. I rejected comparing raw
timestamps, which sends reminders at arbitrary hours and is off by a day near midnight.

**Reminders come from an hourly sweep, not from jobs scheduled at borrow time.** One recurring job
asks which open loans need a reminder and have not had it. A returned book simply stops matching,
so nothing has to be cancelled; a worker that was down needs no repair; and the reader's current
email is used. The sweep matches ranges, not exact days: the pre-due reminder goes to loans due in
1 to 3 days and the due-date reminder to loans due today or earlier. A run missed on the exact day
is therefore caught by the next one. Each reminder is claimed by a conditional update on its own
timestamp column, so running the sweep twice sends once. I rejected two delayed jobs per loan:
that is thousands of long-lived jobs whose correctness depends on never losing one, and each would
have to re-check the loan when it runs anyway.

**Solid Queue lives in the primary database.** That is what makes "claim the reminder and enqueue
its email" one transaction: the job row commits or rolls back together with the claim. A test
proves it against the real queue tables by failing right after the enqueue and finding neither the
claim nor the job. I rejected Sidekiq with Redis, which adds a service and cannot enqueue
transactionally.

**Email is simulated.** Action Mailer uses a non-delivering method. Each reminder writes one
structured log line (`event=reminder.sent` with the loan, kind, recipient and due date), and
mailer previews render both emails. If the copy is returned between the claim and the delivery,
the mail job sends nothing.

**One error envelope and a fixed status policy.** Every error is
`{ "error": { "code", "message", "details" } }`. `404` means something addressed by the request
does not exist, `409` means the request is valid but conflicts with the current state, `422` means
the data itself is invalid, `400` means the body is not JSON. Clients branch on the stable `code`.
Services raise typed errors and one `rescue_from` mapping turns them into responses, which keeps
controllers free of branching. I rejected Rails' default error bodies, whose shape differs by
error type.

**Thin controllers, service objects, plain serializers.** The JSON shapes are few and small, so
plain Ruby classes build them. I rejected a serialization gem and Jbuilder templates as more
machinery than the shapes need.

**The API documentation is a hand-written OpenAPI file.** `swagger/v1/swagger.yaml` is served
with Swagger UI at `/api-docs`. Because a hand-written file can drift, a test fails when an API
route is missing from it, when it names a route that does not exist, when a reference points at
nothing, or when it uses an error code the application does not define. I rejected generating the
file from request specs: the usual tool for that is tied to RSpec, and this project uses Minitest.

**The staff interface is server-rendered.** ERB views under `/ui`, Turbo for navigation and
forms, Tailwind CSS for styling, and no Node build. The only custom JavaScript is one small
Stimulus controller that submits the reader lookup while staff type; the lookup also works without
it. I rejected a single-page application: a second build and client-side state for a handful of
forms and tables.

**Quality tooling.** Minitest with fixtures (the Rails defaults, and the dataset is small), a
coverage gate at 90%, RuboCop, Brakeman, `bundler-audit` and an importmap audit. `bin/ci` runs all
of them, and the GitHub Actions workflow runs the same checks and builds the image.

**Compose runs the development environment.** Three services, a database that is prepared and
seeded on first start, and throwaway local credentials. A reviewer gets a populated system, mailer
previews and readable logs from one command and without managing secrets. It is not a production
configuration; see Limitations.

## Beyond the brief, and why

The brief invites extra logic if it is explained. These are the additions and the need behind
each.

- **Reader endpoints** (`POST /readers`, `GET /readers`). Without them the borrow endpoint is only
  usable with seed data or a console.
- **Catalogue entries and copies** (`GET /catalog_entries`, `GET /catalog_entries/:catalog_id`).
  Staff can answer "how many copies of this title do we own, and how many are in?" as well as
  "which copy did this reader borrow?", without a separate stock counter to keep in step.
- **One copy of a title per reader.** A reader cannot borrow a second copy of the same catalogue
  entry while holding one; the API answers `409 title_already_borrowed`. It protects scarce copies
  and catches the common desk mistake of scanning two copies for one person.
- **Staff interface** at `/ui`. A reviewer, or a librarian, can perform every operation without
  writing HTTP requests. It adds no rules of its own.
- **Reader lookup and reader page** in the interface. Staff often know a reader by name, not by
  card number, so the lend form can search by name or email. A reader's page lists the copies they
  hold, each with a Return button.
- **Browsable API documentation** at `/api-docs`, so the API can be read and tried from a browser.

Assumptions a reviewer may reasonably disagree with:

- "The same title" in the one-copy rule means the same catalogue entry. Two entries with identical
  title and author count as different books.
- A loan that is already overdue and was never reminded still gets one due-date reminder. After
  that, nothing further is sent.

## Limitations

- No authentication. Anyone who can reach the API or the staff interface can change data.
- Emails are logged, not sent. With real delivery, the mail job would need a delivery-level
  idempotency key to rule out a duplicate after a retry.
- Deleted books are not visible through the API or the interface; their history exists only in
  the database. A deleted book's serial number cannot be reused.
- Books and readers cannot be edited, and readers cannot be deleted.
- Staff choose the catalogue entry for each copy. Edition metadata, catalogue merging,
  reservations, extensions and fines are out of scope.
- No overdue notices after the due date.
- If the worker is down for the entire three-day pre-due window, that reminder is skipped.
- Lists are not paginated and have no search. The only search is the reader lookup when lending:
  at most 8 matches, and accents are significant.
- The reader page shows current loans only and has no reader-level warnings yet.
- "The same title" means the same catalogue entry. Two entries with identical title and author
  count as different books.
- The staff interface is English only, light theme only, and designed for desktop and tablet
  widths.
- The OpenAPI file is maintained by hand; the test does not check full response shapes.
- Compose runs a single instance in the development environment. It is not production-hardened.

## What I would do next

- **Authentication with staff roles.** Left out because the brief allows it; it is the first thing
  a real deployment needs.
- **Pagination and search on the lists.** The brief says "all books", and the query count is
  constant, so one library's catalogue is fine today.
- **Real mail delivery.** The mail job would then need a delivery-level idempotency key to rule
  out a duplicate after a retry.
- **Overdue notices** after the due date, and editing of books and readers.
- **Checking response bodies against the OpenAPI file** in the request tests, so the documentation
  cannot drift in shape, only in wording.
- **A production image** with precompiled assets and secrets management.

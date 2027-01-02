# Changelog

What changed in each version of Bloodline. To move an application to a newer version, follow [Upgrading](https://anything-that-has-blood.github.io/bloodline/upgrading).

Bloodline is at version 0.x, so a minor version can change the API. Changes that need work in your application are listed under "Changed" or "Removed".

## 0.24.1 - 2027-01-02

To move from 0.24.0, follow [From 0.24.0 to 0.24.1](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-24-0-to-0-24-1).

### Fixed

- With more clients than `connections` in `bl.server.Limits`, the server accepted and closed each further connection. Clients that connect again at once took up most of its time: with three times as many clients as connections, throughput fell to about an eighth. New connections now wait until another one closes. This applies to all servers. See [Connection Limit](https://anything-that-has-blood.github.io/bloodline/operations#connection-limit).

## 0.24.0 - 2027-01-02

To move from 0.23, follow [From 0.23 to 0.24](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-23-to-0-24).

### Added

- `bl.idempotency`: `once_in_tx` saves the changes of the handler, the key and the response in one transaction. A request does not take effect twice, even if the process terminates, and new requests are about three times as fast as with `once`. See [With or Without a Transaction](https://anything-that-has-blood.github.io/bloodline/idempotency#with-or-without-a-transaction).

### Changed

- `serve_workers_on` admits 1,000 requests at once instead of 256. Requests over the limit received a `503`, although most applications can serve them in time. `max_in_flight` of `bl.server.Workers` changes this. See [Load Shedding](https://anything-that-has-blood.github.io/bloodline/workers#load-shedding).

### Fixed

- `bl.idempotency`: on PostgreSQL, each repeated request waited for the disk, although it changed nothing.

## 0.23.0 - 2027-01-01

To move from 0.22, follow [From 0.22 to 0.23](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-22-to-0-23).

### Changed

- Bloodline needs Blood 0.0.30.

## 0.22.1 - 2027-01-01

### Fixed

- Requests can have 100 headers instead of 32. Behind a proxy that adds its own, such as Fly.io, requests of some browsers received a `431` before they reached the application. `bl.server.Limits` has the new field `headers` to change this. See [Configurable Limits](https://anything-that-has-blood.github.io/bloodline/operations#configurable-limits).

## 0.22.0 - 2026-12-31

To move from 0.21, follow [From 0.21 to 0.22](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-21-to-0-22).

### Added

- `bl.orm`: `among` filters by the rows of another query, in reads, updates and deletes. See [Filtering by Another Table](https://anything-that-has-blood.github.io/bloodline/orm-queries#filtering-by-another-table).
- `bl.orm`: `count_by`, `sum` and `sum_real` count and add rows in the database. See [Counts and Sums](https://anything-that-has-blood.github.io/bloodline/orm-queries#counts-and-sums).
- `bl.orm`: `set_some` changes a column only if there is a value, for `PATCH` requests. See [Partial Updates](https://anything-that-has-blood.github.io/bloodline/orm-writes#partial-updates).
- `bl.orm`: `upsert_only` and `upsert_all_only` replace only some columns of a row that exists. See [Replacing Only Some Columns](https://anything-that-has-blood.github.io/bloodline/orm-writes#replacing-only-some-columns).

### Changed

- Bloodline needs Blood 0.0.28.
- `bl.auth`, `bl.otel` and PostgreSQL need an implementation of TLS, and `bl.jwt` and PostgreSQL one of `crypto.Crypto`. The application provides both, and can choose AWS-LC. See [TLS and Cryptography](https://anything-that-has-blood.github.io/bloodline/database#tls-and-cryptography).

## 0.21.0 - 2026-12-31

### Added

- `bl.tsgen.Op` has the field `texts` for path parameters that are text, although they are named `id` or end in `_id`. See [Parameters](https://anything-that-has-blood.github.io/bloodline/typescript#parameters).

### Changed

- `bl.Sessions.save` with `Sessions.File` fails with `Unauthorized` if the session no longer exists. [Session stores](https://anything-that-has-blood.github.io/bloodline/sessions#session-stores) of your own should do the same.
- `bl.auth` stores email addresses in lower case. The migration of `bl_auth` converts those that are stored.
- `bl.server.typescript` takes the type of a path parameter from the service, and fails for operations with a required query parameter or a wildcard, whose hooks did not work.
- `bl.orm`: `add` only compiles for columns with numbers. For an optional column, write `add(c.visits.filled(), 1)`. Before, SQLite replaced texts and JSON with `0`.
- `bl.orm`: an update or delete whose conditions are true whatever a row contains, such as `not(c.id.one_of([]))`, fails with `Usage` without `everything()`. An update that changes a column twice also fails with `Usage`.
- `bl.orm`: an `Option` cannot be a primary key, and a generic struct cannot be a model. Both did not work, and no longer compile.
- `bl.orm`: `children` fails with `Usage` for rows whose id is not in the list. Before, it left them out.
- A database call that `bl.db.Guard` repeats counts once for the circuit breaker, and no longer once for each attempt.

### Fixed

- `serve_workers_on` counted the time to receive a body as time in the queue, so slow uploads were rejected with a `503`.
- `serve_workers_on` logs requests whose body cannot be read, and a response over `max_response` has the security headers.
- Logouts and `Sessions.destroy` report a failure of the store. Before, the response was a success although the session was still valid.
- A session that was destroyed while another request was using it could be created again by `Sessions.save`.
- `bl.server.processes` gives up after three crashes at startup, also if each of them took longer than a second.
- `bl.ratelimit` reads IPv6 addresses in brackets, with or without a port. Before, all of them shared one limit.
- `bl.orm`: a join with a sort, a limit and a negative or very large `skip` returned too few rows on SQLite.
- `bl.orm`: `upsert_by` for a model with hooks changed several rows if the columns had no unique constraint. It fails now, as without hooks.
- `bl.orm`: `one_of` on SQLite no longer returns a row twice for `0.0` and `-0.0` or for a column with `COLLATE NOCASE`, works with a column named `COLUMN1`, and is much faster next to other conditions.
- `bl.orm`: `each` is as fast for the last rows as for the first ones, also with a primary key of several columns.
- `bl.orm`: `add` fails if the field cannot hold the sum. Before, it was saved, and the row could no longer be read. A `Json` value that could not be read again, such as `NaN` in an `f64`, fails with `Usage` and is not saved.
- `bl.orm`: joins work with column names of 62 and 63 bytes on PostgreSQL.
- `bl.orm`: `is(.None)` works for optional JSON columns, `first` returns nothing after `limit(0)`, `any_of` takes more than 80 conditions on SQLite, and `insert_if_new` works for a model with only generated columns.
- `bl.orm`: `int` in JSON finds whole numbers of up to 18 digits on both databases, also if they are written as `3.0` or `1e3`. A number in JSON that is too large for an `f64` no longer makes queries with `real` fail on PostgreSQL. On SQLite, `real` compares whole numbers as an `f64`, as on PostgreSQL.
- `bl.orm`: joins with a sort and a limit are fast on SQLite, also with `skip`, with conditions on the second table, and if a row has no match.
- `bl.orm`: on PostgreSQL, writes with hooks and large batches use the isolation level that is set for the database or the user. Before, it was always `READ COMMITTED`.
- `bl.orm`: on PostgreSQL, `not` and conditions with booleans can use an index. Queries with a varying number of conditions no longer fill the memory of the connections.
- `bl.orm`: writes with hooks send the statements of the hooks together, and batches of different sizes no longer fill the memory of the database.
- `bl.jobs`: after a database error, the jobs of the batch that have not started are returned to the queue at once. A recurring job that is due is added when its expression has changed. A reason with a zero byte is stored on PostgreSQL.
- `bl.db.share`: `tx_idle_ms` applies while other requests wait to write. Before, each of them extended it.
- `bl.db.migrate`: a `CREATE RULE` with several statements in brackets works on PostgreSQL, and `-- no transaction` works after a byte order mark.
- `bl.otel` names the reason when spans cannot be sent, stops faster, and names statements and batches correctly.
- `bl.auth`: authorization addresses that already have a query work, and a zero byte in a token name or an id is no longer a `500`.
- Durations close to the largest number, such as `std.u64.MAX` for "no limit", no longer stop the process.
- A `HEAD` request to a live response has the headers of the `GET` response.
- `bl.serve_file` ignores ranges with a `+`, such as `bytes=+0-+3`.

## 0.20.0 - 2026-12-30

To move from 0.19, follow [From 0.19 to 0.20](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-19-to-0-20).

### Changed

- `bl.jobs.work` and `bl.jobs.work_until` need `bl.Log`, and the package `bl.jobs` needs the capabilities `.Fs` and `.Stdio` as well.
- `bl.Sessions.File` needs `bl.Log`.
- `bl.Sessions.load` can fail with `bl.Fail`. Session stores of your own have to declare it. A request with a session allocates once more than before, in our benchmark of the full stack 20 times instead of 19.

### Fixed

- Job workers log when they cannot use the database, and when it works again. Before, they tried again in silence, so a missing table or a wrong password looked like an empty queue. See [Workers](https://anything-that-has-blood.github.io/bloodline/jobs#workers).
- A session file that cannot be read is logged, and the response is a `500`. Before, the user looked logged out.

## 0.19.2 - 2026-12-30

### Added

- `bl.serve_file` knows more content types: `.mjs`, `.map`, `.avif`, `.xml`, `.csv`, `.md`, `.zip`, `.gz`, and the usual fonts, audio and video. Extensions are no longer case-sensitive. See [Content Types](https://anything-that-has-blood.github.io/bloodline/files#content-types).

### Fixed

- An annotated endpoint can respond with bytes that are not text, such as an image. Before, the response was a `500`.
- `serve_workers_on` logs an error when it replaces a response over `max_response` with a `500`. Before, nothing said why.

## 0.19.1 - 2026-12-30

### Changed

- `bl.jobs` counts an attempt when a job starts, and no longer when a worker leases it. Each job now costs one more write: in our measurement, workers ran about 15% fewer jobs per second on SQLite, and 30% fewer on PostgreSQL.
- Each job of a batch has the full `lease_ms`, because the lease is renewed when the job starts.

### Fixed

- A job that crashes its worker each time is marked as failed after `max_attempts`. Before, it was started again without end, and could stop every worker of its queue again and again. See [Retries](https://anything-that-has-blood.github.io/bloodline/jobs#retries).
- `bl.auth` sends the session cookie again when it extends a session. Before, the browser deleted the cookie `session_days` after the login, 30 days by default, even if the user was active every day. See [Sessions](https://anything-that-has-blood.github.io/bloodline/login#sessions).
- `bl.metrics.Queries` no longer traps on a statement that starts with certain characters outside of ASCII, such as a comment with an accent. The trap terminated the process.
- Documentation: which routes accept `return_to`, the content types and refused paths of `bl.serve_file`, the shutdown time of `serve_later_on`, text-only responses of annotated APIs, the speed of `bl.jobs`, and the list of test implementations.

## 0.19.0 - 2026-12-29

### Changed

- `bl.cache` no longer uses the scheduler. You can remove `.Scheduler` from its `caps` in your `package.blood`.
- Requires Blood 0.0.26. Applications with `bl.otel` need more entries in `grants`, and a function of its own around `bl.otel.run`. See [Upgrading](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-18-to-0-19).
- `bl.otel.open` refuses collector addresses with a user name, a query or a fragment, because Blood's `otel.http` does.

### Fixed

- `bl.db.DeadlineNet` works with the PostgreSQL client of Blood 0.0.26. Without this change, every query on a reused connection fails with `Timeout`.

## 0.18.0 - 2026-12-29

### Added

- Migrations as in Flyway: SQL files named `V1__create_notes.sql`, `U1__create_notes.sql` to undo and `R__notes_view.sql` for repeatable migrations, which run again each time the file changes. The earlier names keep working. See [Migrations](https://anything-that-has-blood.github.io/bloodline/migrations).
- `migrate info` shows when each migration was applied, by which user of the database, and how long it took.
- `migrate baseline` starts with a database whose tables exist already, and `migrate repair` accepts the current SQL of a changed migration. `migrate validate` fails unless everything is applied.
- A failed migration names the line of the statement that failed. SQL that cannot run, for example because a quote does not end, is refused before anything runs.
- The documentation shows how to run migrations as [a separate database user](https://anything-that-has-blood.github.io/bloodline/migrations#a-separate-database-user), so that the application cannot change its tables.

### Changed

- All migrations are recorded in one table, `bl_migrations`, instead of one table for each package. The existing history is copied, and nothing runs twice. See [Upgrading](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-17-to-0-18).
- The functions have the names of the commands: `bl.db.info` replaces `status`, `bl.db.validate` replaces `require`, and `bl.db.undo` replaces `rollback`.
- The commands `migrate status` and `migrate down` are now `migrate info` and `migrate undo`.
- `version` is an `Option<i64>` in `bl.db.MigrationInfo`, which was `MigrationStatus`, and in the errors `.Failed`, `.NoSql` and `.Pending`.

## 0.17.0 - 2026-12-29

### Added

- `bl.orm`, a new package that reads and writes tables through typed models. It returns the same results on PostgreSQL and SQLite. See [ORM](https://anything-that-has-blood.github.io/bloodline/orm).
- [Queries](https://anything-that-has-blood.github.io/bloodline/orm-queries) with `bl.orm`: conditions, sorting, joins, related rows, fields within JSON, and large tables in batches.
- [Writes](https://anything-that-has-blood.github.io/bloodline/orm-writes) with `bl.orm`: inserts, updates, deletes and upserts, for one row or many, with ways to handle conflicts, concurrent changes and repeated deliveries.
- [Hooks](https://anything-that-has-blood.github.io/bloodline/orm-hooks) of `bl.orm`: statements that run in the same transaction when a row is added, changed or removed, for example to send live updates.
- `bl.bus.sending` returns the statement that sends a message, for use in hooks.

### Changed

- `bl.auth` uses `bl.orm`, so an application with `bl.auth` has to add `bl.orm` to its `package.blood`. See [Upgrading](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-16-to-0-17). The tables and functions stay the same.
- Checking the token of a request with `bl.auth.require_scope` takes about 30% less time.

## 0.16.0 - 2026-12-28

### Changed

- `bl.serve_file` no longer reads the content of a file to answer with a `304`, and reads only the requested part for a range request. The `ETag` now comes from the metadata of the file instead of its content, so browsers download each file once more after the update.
- `bl.serve_file` sends `Cache-Control: no-cache`, so browsers keep a file and ask whether it has changed. `with_header` replaces it, and `with_default_header` no longer has an effect on these responses. See [Caching](https://anything-that-has-blood.github.io/bloodline/files#caching).

## 0.15.0 - 2026-12-28

### Added

- `bl.cache` keeps the results of slow queries and calls in memory. Values expire, the memory is limited, and a value that many requests need at once is loaded once. See [Caching](https://anything-that-has-blood.github.io/bloodline/cache).

## 0.14.0 - 2026-12-28

### Added

- `bl.bus` can use other transports than the database: implement `bl.bus.Transport`. `bl.bus.InMemory` is included for tests and single processes. See [Transports](https://anything-that-has-blood.github.io/bloodline/bus#transports).
- `bl.bus.deliver` reads messages once, for tests without a receiver thread.

### Changed

- `bl.bus.receive`, `send` and `Live` need a transport. Provide `bl.bus.Database` to keep using the database. See [Upgrading](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-13-to-0-14).
- `bl.bus.send` no longer follows your transaction. Use `bl.bus.send_on_commit` for that.
- `bl.bus.send` fails with `bl.bus.TransportError` instead of `sql.Error`, and refuses a message without a topic.

## 0.13.0 - 2026-12-28

### Added

- A migration can have different SQL for PostgreSQL and SQLite, or be for one of them only. See [SQL for each database](https://anything-that-has-blood.github.io/bloodline/migrations#sql-for-each-database).
- Migrations can be undone with `down` and `bl.db.rollback`. See [Undoing migrations](https://anything-that-has-blood.github.io/bloodline/migrations#undoing-migrations).
- Migrations can run without a transaction, for example for `CREATE INDEX CONCURRENTLY`. See [Migrations without a transaction](https://anything-that-has-blood.github.io/bloodline/migrations#migrations-without-a-transaction).
- `bl.migrate`, a new package, reads migrations from SQL files or compiles them into the program, and adds the commands `migrate`, `migrate status` and `migrate down` to an application. See [Migrations](https://anything-that-has-blood.github.io/bloodline/migrations#file-names).
- `bl.db.status` lists all migrations and their state. `bl.db.require` fails if one is missing.
- `bl.bus` says in the log when its table is missing.

### Changed

- Migrations are now a `bl.db.Migration` instead of a `sql.Migration`, and `bl.db.migrate` fails with a `bl.db.MigrationError`. The error names the package and the migration, and says what is wrong. Your code has to change, but your databases do not. See [Upgrading](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-12-to-0-13).
- `bl.db.migrate` refuses a new migration with a lower version than one that is applied, and versions that do not grow.

## 0.12.0 - 2026-12-28


### Added

- `bl.bus` sends messages to every process of an application, through PostgreSQL or SQLite. With `bl.bus.Live`, live updates reach the clients of all processes. See [Pub/sub](https://anything-that-has-blood.github.io/bloodline/bus).

## 0.11.0 - 2026-12-27


### Added

- `bl.idempotency` runs a request once, however often a client repeats it with the same `Idempotency-Key`. Repeated requests get the stored response of the first one. The responses are kept in PostgreSQL or SQLite. See [Idempotency keys](https://anything-that-has-blood.github.io/bloodline/idempotency).

## 0.10.0 - 2026-12-27

### Added

- `serve_workers_on` has request timeouts. With `Workers.timeout_ms`, a client gets a `503` when its request takes too long. The handler itself is not interrupted. See [Worker threads](https://anything-that-has-blood.github.io/bloodline/workers#request-timeouts).
- `Limits.routes` sets a body limit and a timeout for single paths, for example a larger body for uploads only. A body that is too large is refused before it is sent. See [Limits per route](https://anything-that-has-blood.github.io/bloodline/operations#limits-per-route).

## 0.9.0 - 2026-12-27

### Added

- `bl.Log.For(req.span())` gives every line of a request its trace id, including the warnings of `bl.db.Watch`, so `bl.otel` can link all of them to the trace. Before, only the access log had one. See [Logging](https://anything-that-has-blood.github.io/bloodline/logging#trace-ids).
- Log lines can have fields: `bl.Log.warn("payment refused", [.Uint("user", 42)])`. `bl.otel.Logs` sends them as attributes.
- `bl.Log.StderrAs` and `bl.Log.FileAs` write lines from a template of your own, such as `{time} {level} {message} {fields} trace={trace}`, or as JSON.

### Changed

- A layer of your own for `bl.Log` implements `write(level, text, fields, at)`. See [Upgrading](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-8-to-0-9).
- `bl.otel.Logs` links a line to the span that it was written with, and no longer reads `trace=` from its text. The text of the access log arrives without the id, which is a value of its own.
- `Span.record` writes the trace id at the end of the line, like all others.

## 0.8.0 - 2026-12-27

### Added

- `bl.Log` has levels: `bl.Log.debug`, `bl.Log.warn` and `bl.Log.error`, next to `bl.Log.line` for everything that is as expected. `bl.Log.AtLeast` drops the lines below a level, and `bl.Log.level` reads one from a setting. See [Logging](https://anything-that-has-blood.github.io/bloodline/logging).
- `bl.Log.Standard` passes on what is written to `std.Log`, such as the warnings about slow statements of `bl.db.Watch`.
- Worker threads can share one `bl.Log`, which is provided in `main`.

### Changed

- The access log writes `ERROR` in front of a response with status `500` or higher, and warnings of `bl.auth` and `bl.otel` start with `WARN`. All other lines are the same as before.
- `bl.otel.Logs` sends the level of each line. Before, all were `INFO`.
- A layer of your own for `bl.Log` implements `write(level, text)` instead of `line(text)`. See [Upgrading](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-7-to-0-8).

## 0.7.0 - 2026-12-27

### Added

- `bl.otel` sends traces, metrics and logs to any collector that supports OpenTelemetry. It is set up in one place, reads the standard variables, follows requests into the services that they call, and links log lines to their trace. See [OpenTelemetry](https://anything-that-has-blood.github.io/bloodline/tracing).

### Fixed

- The viewer of `bl.profile` shows the functions of Blood's packages for SQL, TLS, OpenTelemetry, JWT and MCP as packages. Before, "Only app code" did not hide them.

### Removed

- `bl.tracing`, which `bl.otel` replaces. See [Upgrading](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-6-to-0-7) for the new names.

## 0.6.0 - 2026-12-27

### Added

- `bl.profile` records a single request when it has a header with your key, and shows in a flame graph which functions took the time. The viewer is part of the package, and recordings also open in speedscope. See [Request profiling](https://anything-that-has-blood.github.io/bloodline/profiling).
- `bl.metrics` counts and times requests and queries, and exposes them with your own metrics on a page for Prometheus. See [Metrics](https://anything-that-has-blood.github.io/bloodline/metrics).
- `bl.tracing` records requests, their queries and their jobs as traces, and sends them to any collector that supports OpenTelemetry. See [Tracing](https://anything-that-has-blood.github.io/bloodline/tracing).
- `bl.cors` lets pages of other origins call the application from a browser. See [cors](https://anything-that-has-blood.github.io/bloodline/layers#cors).
- `bl.auth.create_token` and `bl.auth.require_scope` let programs call the application for a user, with tokens that expire, have scopes and can be revoked. See [API tokens](https://anything-that-has-blood.github.io/bloodline/tokens).
- `bl.jwt` accepts JSON Web Tokens of an identity provider or another service, signed with `EdDSA` or `HS256`, `HS384` and `HS512`. See [JSON Web Tokens](https://anything-that-has-blood.github.io/bloodline/jwt).
- `req.form()` reads HTML forms and their files, and `req.bytes()` a body of any kind. See [Forms and uploads](https://anything-that-has-blood.github.io/bloodline/uploads).
- `max_response` in `bl.server.Workers` sets the largest response of the worker threads.
- `bl.Router.pattern` returns the pattern of the route for a request, such as `/tasks/{id}`, for metrics and logs.

### Changed

- Requires Blood 0.0.25. No application code has to change for it.
- `bl.auth.migrations()` has a second version, with a table for API tokens. Applications with `bl.auth` have to run their migrations before the new version starts, because `bl.auth.delete_user` uses the table.
- A request body that is not valid UTF-8 now reaches the application in `req.data`, unless its content type indicates text. Before, every such request was a `400`.

### Fixed

- With `serve_workers_on`, a response of more than 16 MiB closed the connection without an answer. It is now a `500`, and the limit can be raised.

## 0.5.2 - 2026-12-27

### Added

- `bl.db.PerThread` gives each worker thread a value of its own, such as a connection pool. See [A pool for each thread](https://anything-that-has-blood.github.io/bloodline/database#a-pool-for-each-thread).

### Fixed

- Memory no longer grows with worker threads and PostgreSQL, if you give each thread its own pool. The cause is a bug in Blood, [#8824](https://github.com/anomalyco/blood/issues/8824), and an application that shares one pool between its threads still has it.

## 0.5.1 - 2026-12-27

### Added

- `bl.jobs.with_workers` runs job workers on threads [next to the web server](https://anything-that-has-blood.github.io/bloodline/jobs#inside-the-web-server). On shutdown they finish the job that is running and return the others to the queue.
- `bl.server.graceful` keeps shutdown graceful for applications that [start threads before the server](https://anything-that-has-blood.github.io/bloodline/operations#threads-of-your-own).

### Fixed

- On Linux, an application that serves from `bl.db.share` could end immediately on `SIGTERM` and lose requests in flight. This affects 0.4.0 and 0.5.0. Wrap `bl.db.share` in `bl.server.graceful`: the update alone does not change it.

### Known Issues

- With worker threads and PostgreSQL, memory grows slowly when queries return about 50 rows. Restarting the process frees it. The cause is a bug in Blood, [#8824](https://github.com/anomalyco/blood/issues/8824).

## 0.5.0 - 2026-12-26

### Added

- Login without accounts in `bl.auth`: `begin`, `login_url` and `identify` only do the login at the provider, for applications that have [accounts and sessions of their own](https://anything-that-has-blood.github.io/bloodline/login#without-accounts).
- `bl.auth.Person` can be encoded as JSON.

## 0.4.0 - 2026-12-26

### Added

- `bl.auth`: login with Google, GitHub and OpenID Connect, with accounts and sessions in your own database.
- `bl.db`: deadlines, a circuit breaker, safe retries, migrations, warnings for slow statements, and `bl.db.share` for SQLite on worker threads.
- `bl.jobs`: background jobs in your own database, with retries, priorities, delays, unique keys and recurring jobs.
- `bl.ratelimit`: limits on how often a visitor can do something.
- `bl.mcp`: tools, prompts and resources for AI agents.
- `bl.Later` and `bl.server.serve_later_on` answer a request when a job is done.
- `bl.server.Workers.inline` keeps exact paths on the event loop.
- The `QUERY` method in the router, the guards and the TypeScript client.
- `bl.escape_html` for values that go into a page.

### Changed

- Every live response starts with an event named `bl-open`, and has the header `content-encoding: identity` unless you set another one.
- `bl.server.Workers` is no longer `Copy`.

## 0.3.0 - 2026-12-26

### Added

- `bl.settings`: typed settings from the environment and `.env` files.
- `bl.server.processes` runs and supervises several server processes on one port.
- `bl.server.serve_workers_on` runs handlers on worker threads.
- Live updates: responses that stay open and stream events.
- `bl.server.Readiness` tells load balancers that a shutdown has started.

### Changed

- Requires Blood 0.0.23.
- The packages moved to `packages/core` and `packages/server`.
- `bl.server` needs the `.Env` capability.
- Names generated for annotated APIs moved to `Http`, for example `TasksApi.Http.App`.
- Routing uses a tree. Matching among 100 routes takes about 0.15 µs, down from 1.5 µs.

### Removed

- `req.headers`. Use `req.header(name)`, `with_header` or `req.raw_headers`.

### Fixed

- Installing `bl.server` no longer makes `blood check` fail in the application.
- Files that are not text, such as images and fonts, are served unchanged.

## 0.2.0 - 2026-12-25

### Changed

- New API: handlers return a `Resp` and can `fail`, and every name is in the `bl` namespace. [Upgrading](https://anything-that-has-blood.github.io/bloodline/upgrading#from-0-1-to-0-2) lists the old and new names.
- The packages can be installed from GitHub.

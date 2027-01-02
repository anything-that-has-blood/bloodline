## packages/jobs/jobs.blood 567c772e6c
The job queue in the app's own database (`bl_jobs`): adding, leasing, running, retrying and setting aside jobs.
- At least once. Every write after the lease is guarded by `id = ? AND lease_id = ?`, so a worker that lost its lease changes nothing.
- Order in `run_batch`: lease a batch, then per job check `Stop`, renew the lease and count the attempt, run the handler, delete or reschedule (`run_one`). After a database error, the jobs that have not started are given back. Attempts are counted before the handler runs.
- PostgreSQL leases with `FOR UPDATE SKIP LOCKED`. SQLite selects and marks in one write transaction and names the index `bl_jobs_next`, so the `DUE` conditions and that index belong together.
- Times are wall-clock milliseconds. A payload that does not decode is failed at once, without retries. Jobs of different types need different queues.
- Tests: `tests/jobs/jobs_tests.blood`; `scripts/jobs.sh` kills workers on SQLite and PostgreSQL.

## packages/jobs/workers.blood 16245359aa
Runs job workers on threads next to a server and tells them to stop.
- `Stop` only asks: a cancelled task could no longer use the database, so workers are not cancelled. `asked` is also true when the scope is cancelled.
- `with_workers` asks for the stop in a `defer`, also when the body fails, and waits for every worker.
- Tests: `tests/jobs/jobs_tests.blood`, and the SIGTERM part of `scripts/jobs.sh`.

## packages/jobs/cron.blood 8e06a69d00
Recurring jobs: adds a job when the time planned in `bl_jobs_cron` has come.
- Times are UTC; parsing and matching are in Blood's `schedule` package.
- The first sight of a name only plans it. A changed expression plans anew and adds nothing in that call, unless a run is due: that one is added first.
- `start_run` moves `next_ms` with a compare on the old value and adds the job in the same transaction, so one process adds each run. The next time is computed from now, so missed runs collapse into one.
- Called by `work_until` before each batch. Tests: `tests/jobs/jobs_tests.blood`.

## packages/bus/bus.blood 71b8e4b44a
The message type, `send`, and the `Listener` service.
- `send` ignores the caller's transaction; `send_on_commit` in `database.blood` follows it. An empty topic is refused, because the start row of a receiver uses it.
- `heard` runs on the receiver thread, one message at a time.

## packages/bus/database.blood 9f30d030bf
The transport over the table `bl_bus`, read by polling.
- The first `read` inserts a row with an empty topic and starts after its id. That topic is never passed on.
- PostgreSQL ids can commit out of order: skipped ids are kept as gaps for 10 s (at most 1,000) and asked for again. SQLite needs no gaps.
- The place moves on only after all reads succeeded, so a failed read is repeated. Rows are kept 5 minutes; each receiver deletes older ones once a minute.
- Without AUTOINCREMENT on SQLite, ids would restart when the table is empty.
- Tests: `tests/bus/bus_tests.blood` (SQLite); `scripts/bus.sh` for late commits, restarts and kills.

## packages/bus/transport.blood c663652a96
The `Transport` service, its errors, and the in-process transport.
- `read` belongs to the one receiver of a process; the first call only marks the start.
- `Queue.Memory` accepts and drops messages until the first `take`, and is full at 10,000.
- Tests: `tests/bus/bus_tests.blood`.

## packages/bus/receive.blood 0647dc6edb
The receiver loop, and `with_receiver`, which runs it next to a server.
- The transport's place has moved before `heard` is called, so a message is not repeated.
- After a failure it waits 1 s, and logs only when the state changes. Its `Stop` works like that of `bl.jobs`.
- Tests: `tests/bus/bus_tests.blood`.

## packages/bus/live.blood 353f5e3b66
`bl.Live` over the bus, and the listener that passes messages to `http.SseHub`.
- `send` logs a failure and returns 0. The numbers count only this process.
- Replaces `bl.server.Sender`, so a program without a server can send too.

## packages/cache/cache.blood b8d89a4de8
`get_or`, `forget` and `clear` over the `Cache` service; values are JSON text.
- `finish` runs in a `defer`, so a failed load frees the key. A value of another type is forgotten and loaded without being kept.
- Load number 0 means that nothing will be kept. A nested `get_or` for the same key waits for itself until `wait_ms`.
- Tests: `packages/cache/cache_tests.blood`.

## packages/cache/memory.blood fa6e0d8425
The cache in process memory, behind one mutex.
- Only the load whose number is still in `loads` may store its value; `forget`, `clear` and a takeover remove or replace that number.
- `bytes` must change with every insert and remove through `keep` and `remove`. Waiting threads poll every 2 ms, outside of the mutex.
- When full, expired entries go first, then the least recently used, with a tenth of the limit extra. Uses the monotonic clock and hashes keys with a secret.
- Tests: `packages/cache/cache_tests.blood`.

## packages/idempotency/idempotency.blood 2201911a3e
Runs a request once per user and `Idempotency-Key`, and replays the stored response.
- `once`: one upsert claims the key; it succeeds only for a new or expired row. An empty `response` means still running. `NOT EXISTS` keeps PostgreSQL from locking the row, so a repeated request does not wait for the disk.
- `once_in_tx`: one commit for the handler and the finished row. On PostgreSQL an advisory lock that does not wait reserves the key, and comes in one batch with the lookup; SQLite allows one writer. A status from 400 rolls back; a 4xx is then stored in a statement of its own.
- The id is a hash of the length of `who`, `who` and the key. The fingerprint covers method, path, query and body, not headers.
- Statuses from 500, 429, live and deferred responses release the key. All others are stored, without `Set-Cookie`.
- `store` and `release` are guarded by the lease id. If the claim fails, the handler does not run (503).
- Tests: `tests/idempotency/once_tests.blood`; `scripts/idempotency.sh`.

## packages/metrics/metrics.blood 1a989dac67
Request and query metrics for Prometheus, and the page that shows them.
- `Meters` is linear and closed by its owner; `began` and `ended` must be paired or the gauge drifts.
- Unknown methods become `_OTHER`. `route` must be a pattern: each value of a label stays for the life of the process.
- `bl.otel.Live` reports to the same `Meters`. Without a token the page is a 404.
- Tests: `packages/metrics/metrics_tests.blood`.

## packages/metrics/queries.blood 18fa5a9656
Wraps `sql.Db` and times each statement.
- `operation_of` returns one of a fixed set of words, which bounds the label; it checks the character boundary before slicing.
- `begin`, `commit` and savepoints are forwarded and not timed.
- Tests: `packages/metrics/metrics_tests.blood`.

## packages/otel/telemetry.blood 52b688d33b
Reads the `OTEL_*` variables and holds everything that waits to be sent.
- Each kind of data has its own address and headers, resolved as if it were traces, so one header is never sent to another address.
- Without an address for traces the sampler is 0 and `trust_parent` is off. At most 8,192 spans and 8,192 lines wait.
- Blood sets `service.name` to `unknown_service` if no variable names it. That is dropped, so the name of the app applies.
- `Telemetry` is closed by its owner after `run` has returned. Tests: `packages/otel/spans_tests.blood`.

## packages/otel/spans.blood f72fbf24b0
Spans for requests and steps, the `Tracer` service with `Live` and `Off`.
- A `bl.Span` without an id means not recorded; everything below it is skipped, but requests and queries are still counted.
- `requests` replaces `bl.trace` and `bl.metrics.requests`, so do not nest them. The client's `traceparent` is read only with `trust_parent`.
- `record` finishes the span in a `defer` and marks it as failed unless the body returned. Tests: `packages/otel/spans_tests.blood`.

## packages/otel/queries.blood bbb5bda8fe
Wraps `sql.Db` for one request: a step per statement, and the metrics of `bl.metrics.Queries`.
- Provide it per request, with the span of the request; do not add `bl.metrics.Queries` as well, or statements count twice.
- A step is named by the first word of its statement, or `BATCH` and `SCRIPT`.
- Records the text of a statement, never its parameters.

## packages/otel/calls.blood fdd30345f0
Wraps `http.Client` for one request: a step per call, and the header `traceparent`.
- Overrides `open` and `execute_all`; every other call of `http` goes through these two.
- The address is rebuilt from its parsed parts, without user, password and query. Tests: `packages/otel/spans_tests.blood`.

## packages/otel/logs.blood 261ce92cc1
Wraps `bl.Log` and keeps each line for the collector.
- The line is written to the inner log first. Lines that start with `otel: ` are not kept, or a missing collector would feed itself.
- Trace ids are added only if they have the form OpenTelemetry accepts. Tests: `packages/otel/spans_tests.blood`.

## packages/otel/meters.blood 56d94b64e6
Metrics as OTLP JSON, with the OpenTelemetry names.
- `NAMES` and `LABELS` map the names of `bl.metrics`; a renamed metric there has to change here.
- Snapshots are cumulative, so bucket counts are differences. Values that are not finite are left out. Tests: `packages/otel/spans_tests.blood`.

## packages/otel/export.blood bf664e990d
The thread that sends traces, logs and metrics, and `run`, which holds it.
- One loop sends all three in this order, every 200 ms at most, and looks at `stop` at its start and between the kinds.
- The round after `stop` uses `hurried` settings: short timeouts and no retries. Failures are logged at most once a minute per kind.
- `post` is used for logs and metrics, because Blood's `otel.http` sends JSON only for traces.
- Spans of a failed request count as `dropped` in the processor as well, so the loop reads that number before and after each flush. Covered by `spans_tests.blood`.

## packages/profile/profile.blood 3837f21d74
The layer that records a request with the right key, and the `Profiler` service.
- `mark` is a variable of `requests`: its address is the end of the stack that is copied, so callers above are not recorded.
- One recording per process, held as the address of its block in a mutex. `begin` and `end` run on the same thread.
- Without a key nothing is recorded and `/_profile` is a 404. Tests: `packages/profile/profile_tests.blood`; `tests/profile/main.blood` for real recordings.

## packages/profile/sampler.blood 37bda4b95e
Samples one thread from another, with `thread_suspend` on macOS and `SIGPROF` on Linux.
- While the thread stands still, nothing may allocate or lock: only copies into the shared block. The stack is walked afterwards.
- The offsets of the block, `siginfo_t` and the registers are numbers in this file; `Layout` differs for each system and processor.
- The signal carries the block's address, and 0 means a foreign signal. macOS on x86-64 is not supported.
- Covered only by `tests/profile/main.blood`.

## packages/profile/symbols.blood 85df138218
Turns addresses into names, from the symbol table of the running program.
- Reads outside of the file give 0, so a damaged file gives no names and no trap. The load offset comes from the symbol `bl_profile_on_signal`.
- `readable` depends on how the compiler mangles names. Tests: `packages/profile/profile_tests.blood`.

## packages/profile/store.blood 2b86f5b5b0
Writes recordings as files and serves them.
- A file has two lines: the entry for the list, then the speedscope document. Ids begin with the time, so names sort by age.
- `is_id` guards every path. The page, style and script need no key; the list and the recordings do. Tests: `packages/profile/profile_tests.blood`.

## packages/profile/viewer.blood e81c8fc674
The page, style and script of the viewer, as three constants.
- They are separate responses because `bl.secure_headers` refuses inline code. All text from recordings goes in as `textContent`.
- The key is kept in `sessionStorage` and sent as a header. `kind` lists the namespaces that count as packages.

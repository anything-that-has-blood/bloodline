# Server, and later, supervisor, log and bench of core

## packages/server/server.blood e3f3ca7e73
Adapts `http` requests and responses to `bl.Web`, and holds `serve` and `serve_on`.
- `serve` runs handlers on the event loop with the default limits of `http`, except for `MOST_HEADERS`; the other servers bind through `bind` in live.blood.
- Request order: `read_request`, then `bl.Web.respond`, then `write_response`. Non-UTF-8 bodies go to `Req.data`, or are a 400 if the content type is missing or says text.
- `refuse_unread` answers without the application, so it adds the log line (`trace=untraced`) and the secure headers itself.
- With `Readiness`, signals are read in the tick (`leave`); without it, by `http.serve_on_signals`.
- Header bytes that are not UTF-8 become U+FFFD; `http` drops header values that could split a response.
- Tests: server_tests.blood, graceful_tests.blood, readiness_tests.blood.
- A body that is not UTF-8 goes to the app as `data`, unless its type is missing or says text; then it is a 400 that the app never sees, logged with `trace=untraced`.
- Invalid bytes in path, query and headers become U+FFFD.
- `read_request`, `read_head` and `write_response` are shared with `workers.blood`; `method_name` and `parse_headers` with `api.blood`.
- `content-type` is set apart from the other headers. `http` drops values with control characters.
- Tests: `server_tests.blood`.

## packages/server/workers.blood 5264b15cb4
`serve_workers_on`: the event loop does the network, a pool of threads runs `Worker.respond`.
- Order: open signals, create the pool, bind, fork the pool, run the server, close the pool, join the threads. Signals come first because Linux threads inherit the mask.
- Route ids are ranges: health check and catch-all from 1, inline from `INLINE_ID`, limits from `LIMIT_ID`. `timeout_of` and `handle` depend on them.
- `WorkerRoutes` runs on the event loop, `WorkerAdapter` on worker threads. All METHODS are registered per path, because `http` picks the path first.
- `http` sets `RequestMeta.start_ns` when the head is complete, before the body is read. `TimedLane` replaces it for the worker, so that a slow upload does not count. `on_send` still has the first one, and can close a connection after a slow upload.
- Live and later responses are a 501. Tests: workers_tests.blood, which also defines the helpers `send`, `get`, `serving` and `nap` that other test files use.

## packages/server/route_limits.blood 1e99a985e1
Body limits and timeouts for single paths.
- Each `RouteLimit` takes one id per method from `LIMIT_ID`, also when it is skipped, so that the id gives the index into `timeouts`.
- The last entry of `timeouts` is for all other routes.
- `largest_body` is the global limit of `http`; a request without a route needs a check of its own (`LiveAdapter.handle`).
- Tests: timeouts_tests.blood for workers, live_tests.blood for live servers.

## packages/server/timeouts.blood 423342fa7e
`TimedLane` wraps `http.WorkerLane` and answers overdue requests with a 503.
- Only the event loop uses its state. Overdue requests are found in `drain_into`, which runs on every turn of the loop.
- An answered request stays in `pending` until its worker is done, and nothing else is accepted on that connection until then.
- `drain_into` removes finished requests before it looks for overdue ones, so none is answered twice.
- `WorkerRoutes.on_send` closes the connection after the 503. `http` discards the late result.
- Tests: timeouts_tests.blood.

## packages/server/readiness.blood e993977a3e
Health check that answers 503 for a while after SIGTERM, before the server stops.
- `leave` consumes the signals; SIGINT, a second signal and a lost parent stop at once.
- `run_server` chooses between `LeavingTicker` and the signals of `http`; the live and the worker servers use it.
- `probe` compares the exact path, for GET and HEAD only. Tests: readiness_tests.blood.

## packages/server/graceful.blood 31b869ee9a
Holds SIGINT and SIGTERM around code that starts threads before a server.
- It matters on Linux, where threads inherit the signal mask. Watchers can be nested with that of the server.
- If the signals cannot be held, the body still runs. Tests: graceful_tests.blood.

## packages/server/processes.blood 8999b82e42
Supervisor that runs the program several times on one port and restarts children.
- A child is recognised by `BLOODLINE_PROCESS` and by `/./` in its own name, so programs it starts are not children.
- The parent holds the standard input of each child; a readable stdin means the parent is gone (`orphaned`).
- `up` turns true once the parent could connect to the port. Before that, a normal exit code ends the program, and every crash counts as early, however long the child lived.
- Order of `watch`: signal, ended children, stopping, starts, `listens`. Children have their own process group, which `IoChild.abort` kills.
- The parent writes to standard error, not `bl.Log`. Tests: processes_tests.blood with shell scripts; scripts/processes.sh with tests/processes/crashy.blood.

## packages/server/live.blood 4bce832bd0
`Limits`, the live and later servers, and the shared `bind` and `cannot_listen`.
- `serve_live_on` is `serve_later_on` with `bl.Later.Off`. Both drain for 1 second, workers for 5.
- A live response subscribes first, then pushes `bl-open`, so nothing that is published in between is lost.
- `http` unsubscribes a connection when it closes. Without `Limits.routes`, no routes are registered.
- `queue_at_cap` of `http` is on in every server: over the limit, connections wait in the listen queue. Otherwise `http` accepts and closes them, and clients that connect again at once keep the event loop busy.
- `pull` reads promises through `bl.Later.collect`; the tick of 1 second finds the overdue ones.
- Tests: live_tests.blood, later_tests.blood.

## packages/server/api.blood d4707585ab
Runs services with `@derive(http.Api)` inside Bloodline, by writing the request as HTTP text and dispatching it again.
- `to_wire` leaves out transfer headers and lines with breaks, and adds the length of the whole body.
- Errors of `http` that are not JSON become `bl.Fail`; JSON errors of the service pass unchanged.
- A `QUERY` without a content type is a 400. Tests: api_tests.blood.
- The request is written out as HTTP text and parsed again by `http`. Headers about the transfer are replaced by a `content-length`.
- Error answers that are not `application/json` count as `http`'s own and become a `bl.Fail`; JSON answers pass through. `refuse` relies on this.
- A 422 whose body names no field becomes a 400.
- `http` keeps the parameters of an endpoint in `EndpointContract.params`; `typescript` reads them for the types, and refuses required query parameters and wildcards.
- Tests: `api_tests.blood`. Example: `examples/api/api.blood`.

## packages/server/bench.blood 69f6eeaad8
Benchmarks of `read_head` and `write_response`; part of the test batch, not of the package.

## packages/core/later.blood 8ee0bd979c
Promises for answers that come later.
- Ids are random `u64` numbers as text, because `http` identifies an open response by a number.
- Pieces are stored from last to first and popped. `PIECE` fits the queue limits of `http`.
- Every `collect` of a piece extends the patience. Abandoned promises are only dropped in `promise`, a minute after they expire.
- `collect` is called by `LiveAdapter.pull`. Tests: core/later_tests.blood, server/later_tests.blood.

## packages/core/supervisor.blood a583b6c0f1
Runs a job again after it ends, with a wait that doubles.
- A run counts as failed on `.Err`; a trap ends the process. Order of checks: restart rule, `max_restarts`, `max_runs`, sleep.
- After a successful run, `Permanent` still waits `backoff_ms`.
- Waits are clamped to a day. Tests: supervisor_tests.blood, in virtual time.

## packages/core/log.blood cba430038b
The service `bl.Log` and its layers.
- Failures to write are dropped on purpose. `Log.File` opens and closes the file for each line.
- `Log.For` and `Log.Standard` also implement `std.Log`; their spans are not recorded.
- `Log.For` only fills in a missing trace. Tests: log_tests.blood.

## packages/core/log_format.blood 743cd81af0
Text, template and JSON formats of log lines.
- `one_line` replaces CR and LF in the text formats; JSON escapes them. Field values are JSON encoded in all formats.
- Templates are filled word by word; a word with only empty values is left out, and values are never read as a template.
- JSON field names that clash with those of the line get a `_`. Tests: log_tests.blood.

## packages/core/bench.blood d524d301dc
Benchmarks of the router, the layers and error bodies; docs/pages/limits.md quotes their results.

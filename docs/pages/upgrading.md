title: Upgrading
lead: Migrate an application to a newer version of Bloodline. The [changelog](changelog) lists everything that changed.

## From 0.24.0 to 0.24.1

Change `tag` to `"v0.24.1"` for all Bloodline packages, and run `blood pkg lock`. No code has to change, and the tables stay the same.

- Connections over the [limit](operations#connection-limit) now wait instead of being closed. If you relied on a closed connection to detect an overloaded server, set a timeout in the client or the proxy.

## From 0.23 to 0.24

Change `tag` to `"v0.24.0"` for all Bloodline packages, and run `blood pkg lock`. No code has to change, and the tables stay the same.

- `serve_workers_on` admits 1,000 requests at once instead of 256. If your handlers are slow, more requests now wait for up to `queue_timeout_ms` before they receive a `503`. To keep the old limit, set [`max_in_flight: 256`](workers#load-shedding).
- For handlers that change the database, replace `bl.idempotency.once` with [`once_in_tx`](idempotency#with-or-without-a-transaction). Both use the same table and respect the keys of each other.

## From 0.22 to 0.23

This version needs Blood 0.0.30. [Install it](start), change `toolchain` in `package.blood` or `workspace.blood` to `"0.0.30"` and `tag` to `"v0.23.0"` for all Bloodline packages, and run `blood pkg lock`. The API of Bloodline and the tables stay the same.

Blood's own packages changed. If your application uses them directly:

- `metrics`: `registry.register` replaces `register_gauge`, `register_histogram_vec` and the other methods for single types.
- `jwt`: `Validation.audience` is a policy, such as `.Contains("my-api")`, and `require_aud` was removed.

## From 0.22.0 to 0.22.1

Change `tag` to `"v0.22.1"` for all Bloodline packages, and run `blood pkg lock`. No code has to change, and the tables stay the same.

- A request can have 100 headers instead of 32. With `bl.server.Limits`, the field [`headers`](operations#configurable-limits) changes this.

## From 0.21 to 0.22

This version needs Blood 0.0.28. [Install it](start), change `toolchain` in `package.blood` or `workspace.blood` to `"0.0.28"` and `tag` to `"v0.22.0"` for all Bloodline packages, and run `blood pkg lock`. The tables stay the same.

Blood 0.0.28 changes manifests and the wiring of `main`:

- Every `Grant` names the source of its package. For Blood's own packages, add `source: .Blood`, as in [Getting started](start).
- SQLite needs the capability `.Random`, both in the `Dep` of `sql.sqlite` and in the grant for `bsqlite`. See [Installation](database#installation). `sql.sqlite.Memory` and the other layers need `std.sys.Random`, so tests provide `std.sys.Random.Live` before them.
- PostgreSQL, [`bl.auth`](login) and [`bl.otel`](tracing) need `tls.Tls`, and PostgreSQL and [`bl.jwt`](jwt) need `crypto.Crypto`. Provide them around the content of `main`, and list them in the `needs` of your own layers. `tls.Unaudited` and `crypto.Unaudited` are the implementations that were used before:

```text
pub fn main() needs { std.sys.Host } {
    provide { tls.Unaudited, crypto.Unaudited } {
        // what was in main
    }
}
```

- Add `tls` and `crypto` to `deps` for this, and remove the grant with `via: ["http", "tls"]`. See [TLS and Cryptography](database#tls-and-cryptography).

## From 0.20 to 0.21

Change `tag` to `"v0.21.0"` for all Bloodline packages, and run `blood pkg lock`.

- [`bl.auth`](login) has a new migration, which converts the stored email addresses to lower case. Run your [migrations](migrations) before you start the new version. If you compare these addresses with a table of your own, use lower case there too.
- [`Update.add`](orm-writes#updating-rows) only compiles for columns with numbers. For an optional column, write `add(c.visits.filled(), 1)`. It fails if the field cannot hold the sum.
- An [update or delete](orm-writes#deleting-rows) of `bl.orm` whose conditions are true whatever a row contains needs `everything()`. An update that changes a column twice fails with `sql.Error.Usage`.
- [`children`](orm-queries) fails with `sql.Error.Usage` for a row whose id is not in the list. Before, it left the row out.
- An `Option` field cannot be the primary key of a [model](orm#defining-models), and a generic struct cannot be a model. Neither compiles any more.
- `bl.Sessions.save` can fail with `Unauthorized`. In a [session store of your own](sessions#session-stores), fail in the same way if the session no longer exists.
- [`bl.server.typescript`](typescript) takes the types of path parameters from the service, so the types in the generated client can change. It fails for operations that require a query parameter or have a wildcard in their path. Call these with your own client.

## From 0.19 to 0.20

Change `tag` to `"v0.20.0"` for all Bloodline packages, and run `blood pkg lock`. The tables stay the same.

- [`bl.jobs`](jobs#installation) needs more capabilities, because it now logs. Change them in `package.blood`:

```text package.blood
caps: [.Clock, .Fs, .Net, .Random, .Scheduler, .Stdio]
```

- [`bl.jobs.work` and `bl.jobs.work_until`](jobs#workers) need `bl.Log`. Provide it where you call them, which is often in a `bl.jobs.Worker` layer. `bl.Log.Stderr` needs `std.sys.Stdio`, so add that to the `needs` of the layer:

```text
provide { sql.pg.Pooled(pool), bl.Log.Stderr } {
    bl.jobs.work_until<Mail>(stop, bl.jobs.WorkOptions {}, []) { job => deliver(job) }
}
```

- [`bl.Sessions.File`](sessions#session-stores) needs `bl.Log`. Provide the log before it: `provide { bl.Log.Stderr, bl.Sessions.File, App }`, and `bl.Log.Off` in tests.
- `bl.Sessions.load` can fail. Call it with `?`, and add `fails { bl.Fail }` to `load` in a [session store of your own](sessions#session-stores).

## From 0.19.1 to 0.19.2

Change `tag` to `"v0.19.2"` for all Bloodline packages, and run `blood pkg lock`. No code has to change, and the tables stay the same.

- [`bl.serve_file`](files#content-types) sends the type of more files, which were `application/octet-stream` before. A `with_header("content-type", ...)` for them is no longer necessary.

## From 0.19.0 to 0.19.1

Change `tag` to `"v0.19.2"` for all Bloodline packages, and run `blood pkg lock`. No code has to change, and the tables stay the same.

- [`bl.jobs`](jobs#retries): jobs that crashed their worker in their last attempt are marked as failed the next time a worker leases them. List them with `bl.jobs.failed`, and return them to the queue with `bl.jobs.retry` after you have corrected the handler.
- [`bl.auth`](login#sessions): once a day, the first response to a logged-in user sets the session cookie again and has `Cache-Control: no-store`.

## From 0.18 to 0.19

Version 0.19 requires Blood 0.0.26. Install it as described in [Getting started](start#installing-blood), change `tag` to `"v0.19.2"` for all Bloodline packages, and run `blood pkg lock`. Do not use an earlier version of Bloodline with Blood 0.0.26 and PostgreSQL: with `bl.db.DeadlineNet`, queries on reused connections fail with `Timeout`.

- Blood now requires a `Dep` for every package that your code uses, also for those that it only used through another one. `blood check` names what is missing.
- If you use [`bl.otel`](tracing), replace its entry in `grants` with the three entries from [Tracing](tracing). Blood moved the export to a package of its own, `otel.http`.
- If you call `bl.otel.run` directly within `bl.server.graceful`, move it to a function that takes the telemetry as a parameter, as `serve` in [Tracing](tracing#quick-start). Otherwise the compiler refuses the call with `call_aliases`.
- `bl.otel.open` fails if the address of the collector contains a user name, a query or a fragment.

## From 0.17 to 0.18

Version 0.18 records all [migrations](migrations) in one table. Change `tag` to `"v0.18.0"` for all Bloodline packages, and run `blood pkg lock`.

Rename what your application uses:

| Until 0.17 | From 0.18 |
|---|---|
| `bl.db.status` | `bl.db.info` |
| `bl.db.require` | `bl.db.validate` |
| `bl.db.rollback` | `bl.db.undo` |
| `bl.db.MigrationStatus` | `bl.db.MigrationInfo` |
| `migrate status` | `migrate info` |
| `migrate down` | `migrate undo` |

If you match on the errors `.Failed`, `.NoSql` or `.Pending`, `version` is now an `Option<i64>`. The names of your SQL files can stay.

Existing databases need no work. The first migration that runs creates the table `bl_migrations` and copies the history from the tables `<owner>_migrations`. The old tables stay, so instances with version 0.17 can keep running during the deployment. After all instances run 0.18, you can drop them with a migration:

```text
DROP TABLE notes_migrations;
```

An owner can no longer be named `bl`.

## From 0.16 to 0.17

Change `tag` to `"v0.17.0"` for all Bloodline packages, and run `blood pkg lock`.

[`bl.auth`](login) now uses [`bl.orm`](orm). If your application uses `bl.auth`, add this next to it in `package.blood`:

```text package.blood
Dep {
    name: "bl.orm"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.17.0"
        path: "packages/orm"
    }
    caps: [.Clock]
}
```

The tables, functions and sessions of `bl.auth` stay the same. No code has to change, and nobody is logged out.

## From 0.15 to 0.16

Change `tag` to `"v0.16.0"` for all Bloodline packages, and run `blood pkg lock`.

[`bl.serve_file`](files#caching) now sends `Cache-Control: no-cache`. If your application sets this header for files with `with_default_header`, use `with_header` instead, because the default no longer applies. The `ETag` of every file changes once, so browsers download each file again after the update.

## From 0.14 to 0.15

Version 0.15 adds [`bl.cache`](cache), a separate package that keeps the results of slow queries in memory. Change `tag` to `"v0.15.0"` for all Bloodline packages, and run `blood pkg lock`. No code has to change.

## From 0.13 to 0.14

Version 0.14 separates [`bl.bus`](bus) from the database. Change `tag` to `"v0.14.0"` for all Bloodline packages, and run `blood pkg lock`. Only applications that use `bl.bus` have to change. The table stays the same.

- Provide `bl.bus.Database` after the database, where you call `bl.bus.receive` and where you provide `bl.bus.Live`.
- Inside a transaction, replace `bl.bus.send` with `bl.bus.send_on_commit`. `bl.bus.send` now sends immediately, even if the transaction is rolled back later.
- Both can fail with `bl.bus.TransportError`. Add it to `fails` where you call them.

## From 0.12 to 0.13

Version 0.13 changes how [migrations](migrations) are written. Existing databases stay as they are, and nothing runs twice. Change `tag` to `"v0.13.0"` for all Bloodline packages, and run `blood pkg lock`.

- In your own migrations, replace `sql.Migration` with `bl.db.Migration`, and `up: "..."` with `up: .Both("...")`. Do not change the SQL itself.
- `bl.db.migrate` now fails with `bl.db.MigrationError`. Add it to `fails` where you call it, next to `sql.Error`.
- While processes of 0.12 and 0.13 run side by side, do not apply a migration with `transaction: false`. A process of 0.12 that waits to migrate can block it.
- If you compare with `sql.Error.MigrationMismatch`, use `bl.db.MigrationError.Changed`.

## From 0.11 to 0.12

Version 0.12 adds [`bl.bus`](bus), a separate package that sends messages to every process. Change `tag` to `"v0.12.0"` for all Bloodline packages, and run `blood pkg lock`. No code has to change.

- To run an application with live updates as [multiple processes](processes), replace `bl.server.Sender` with [`bl.bus.Live`](bus#live-updates-across-processes).

## From 0.10 to 0.11

Version 0.11 adds [`bl.idempotency`](idempotency), a separate package that runs repeated requests once. Change `tag` to `"v0.11.0"` for all Bloodline packages, and run `blood pkg lock`. No code has to change.

## From 0.9 to 0.10

Version 0.10 adds [request timeouts](workers#request-timeouts) and [limits per route](operations#limits-per-route). Change `tag` to `"v0.10.0"` for all Bloodline packages, and run `blood pkg lock`. No code has to change: timeouts are off until you set `Workers.timeout_ms`.

- If you raised `Limits.body` for uploads, set it for their path in `Limits.routes` instead, and lower it for all others.

## From 0.8 to 0.9

Version 0.9 adds trace ids, fields and formats to [`bl.Log`](logging). Change `tag` to `"v0.9.0"` for all Bloodline packages, and run `blood pkg lock`. Calls of `bl.Log.line`, `warn` and the others stay as they are, and so does the access log.

- To have the trace id on all lines of a request, provide `bl.Log.For(req.span())` inside of `bl.trace` or `bl.otel.requests`. If you add `trace=` to the text of your own lines, remove it: `bl.otel.Logs` no longer reads it from there.
- If you provide `bl.Log.Standard` for `bl.db.Watch`, replace it with `bl.Log.For` where you provide `Watch`.
- If you have a layer of your own for `bl.Log`, its function is now `fn write(level: std.log.Level, text: str, fields: [std.log.Field], at: bl.Span)`.
- If a program reads the lines of `Span.record`, `trace=` is now at their end.

## From 0.7 to 0.8

Version 0.8 adds levels to [`bl.Log`](logging). Change `tag` to `"v0.8.0"` for all Bloodline packages, and run `blood pkg lock`. Calls of `bl.Log.line` stay as they are.

- If a program reads your access log, expect `ERROR ` in front of the lines with status `500` or higher.
- If you have a layer of your own for `bl.Log`, replace `fn line(text: str)` with `fn write(level: std.log.Level, text: str)`. The service can now be shared by threads, so everything that the layer holds must be shareable too.
- To see the warnings of [`bl.db.Watch`](diagnostics) in the same log, provide `bl.Log.Standard`.

## From 0.6 to 0.7

Version 0.7 adds [`bl.otel`](tracing), which sends traces, metrics and logs to OpenTelemetry. Change `tag` to `"v0.7.0"` for all Bloodline packages, and run `blood pkg lock`. No other code has to change unless you use `bl.tracing`.

### bl.tracing Is Now bl.otel

- In the manifest, change the name to `bl.otel` and the path to `packages/otel`, also in `grants`.
- `requests`, `step`, `root`, `resume`, `header_of`, `Queries` and `Off` have the same arguments. Replace `bl.tracing` with `bl.otel`.
- In `main`, replace the batch and `OtlpHttpConfig.from_env` with `bl.otel.open`, `Live(batch, options)` with `Live(telemetry)`, and `with_export(batch, config)` with `run(telemetry)`.
- Metrics and logs are sent as well. If your receiver only accepts traces, set `OTEL_METRICS_EXPORTER` and `OTEL_LOGS_EXPORTER` to `none`. Remove `bl.metrics.requests` and `bl.metrics.Queries`, because `bl.otel` counts too.

## From 0.5 to 0.6

Version 0.6 adds [request profiling](profiling), [metrics](metrics), [tracing](tracing), [CORS](layers#cors), [API tokens](tokens), [JSON Web Tokens](jwt), and [forms and uploads](uploads).

Install Blood 0.0.25 as described in [Getting started](start#installing-blood), change `tag` to `"v0.6.0"` for all Bloodline packages, and run `blood pkg lock`.

### Migrate the Login Tables

Applications that use `bl.auth` need a new table. `bl.db.migrate([bl.auth.migrations()])` creates it. Run it before the new version starts, because `bl.auth.delete_user` uses the table. Existing accounts and sessions do not change.

### Changes in Behavior

- **Binary request bodies**: a body that is not valid UTF-8 now reaches your application in `req.data`, and `req.body` is empty. Before, the response was always a `400`. Bodies whose content type is missing or indicates text are still rejected.
- **Large responses**: with `serve_workers_on`, a response of more than 16 MiB is now a `500` instead of a closed connection. Set [`max_response`](workers#response-size) to raise the limit.

## From 0.4 to 0.5

Version 0.5 adds a [login without accounts](login#without-accounts) to `bl.auth`, for applications that have accounts and sessions of their own. No code has to change.

Change `tag` to `"v0.5.2"` for all Bloodline packages, and run `blood pkg lock`. Version 0.5 requires Blood 0.0.23, as version 0.4 does.

### Graceful Shutdown on Linux

In versions 0.4.0 and 0.5.0, an application that serves from [`bl.db.share`](database#worker-threads) can terminate immediately on `SIGTERM`, and requests in flight are lost. After you update to 0.5.1, wrap `bl.db.share` in [`bl.server.graceful`](operations#threads-of-your-own). The update alone does not change this. Applications that do not start threads before the server are not affected.

### One Pool for Each Thread

With [worker threads](workers) and one `sql.pg.Pool` for all of them, memory grows slowly under load. Version 0.5.2 adds `bl.db.PerThread`, which gives [each thread its own pool](database#a-pool-for-each-thread). The update alone does not change this: hold the pools in `PerThread` in `main`, and provide `sql.pg.Pooled(pools.values[bl.db.PerThread.mine(pools)])` in your `Worker` layer. Applications that use SQLite or do not use worker threads are not affected.

## From 0.3 to 0.4

Version 0.4 adds [authentication](login), [database support](database) with [migrations](migrations), [deadlines and a circuit breaker](resilience) and [query diagnostics](diagnostics), [background jobs](jobs), [deferred responses](later), [rate limiting](ratelimit) and an [MCP server](mcp). Most applications only need to change their manifest.

### Update the Manifest

Change `tag` to `"v0.4.0"` for all Bloodline packages, and run `blood pkg lock`. Version 0.4 requires Blood 0.0.23, as version 0.3 does.

### Changes in Behavior

- **Live updates**: every live response now starts with an event named `bl-open`, and has the header `content-encoding: identity` unless you set another one. Remove your own first event if you sent one to get past a proxy. A client that handles all events in the same way has to ignore this one.
- **Worker threads**: `bl.server.Workers` has the new field `inline` and is no longer `Copy`. If you pass the same value to more than one call, write `workers.clone()`.

## From 0.2 to 0.3

Version 0.3 adds [settings](settings), [multiple processes](processes), [worker threads](workers), [live updates](live) and [readiness checks](operations#readiness), and handles requests faster. Most applications only need to change their manifest.

### Update Blood

Version 0.3 requires Blood 0.0.23. Install it as described in [Getting started](start#installing-blood).

### Update the Manifest

The packages moved to a new directory, and `bl.server` needs one more capability:

- Change `tag` to `"v0.3.0"` for both packages.
- Change `path: "core"` to `path: "packages/core"`, and `path: "server"` to `path: "packages/server"`.
- Add `.Env` to the `caps` of `bl.server`. A server process reads from its environment whether it is one of [multiple processes](processes).
- If your workspace has a package that depends on your application, add `.Env` to the `caps` of that dependency as well.

Then run `blood pkg lock`.

### Update the Code

These changes are only necessary if your application uses the feature:

- **Annotated APIs**: the generated names moved to `Http`. `TasksApi.App` is now `TasksApi.Http.App`, and the same applies to `Client` and `contract`.
- **Request headers**: `req.headers` was removed. Read a header with `req.header(name)` and add one with `with_header`. The header lines as sent are in `req.raw_headers`.
- **Functions that call `serve` or `serve_on`**: if they declare their own `needs`, add `std.sys.Env`. In a test, provide `std.sys.Env.Empty`.

### Declare the Router as a Constant

This change is optional, but recommended. A function that returns a router builds it again for every request, while a `const` is built at compile time:

```text
// before
priv fn router() -> bl.Router<Route> {
    bl.Router.new<Route>()
        .get("/tasks", .ListTasks)
}

// after
priv const ROUTES: bl.Router<Route> = bl.Router.new<Route>()
    .get("/tasks", .ListTasks)
```

Replace `router().resolve(req)?` with `ROUTES.resolve(req)?`.

### Changes in Behavior

- The server logs the reason if it cannot listen on a port.
- Static files that are not text, such as images and fonts, are served as they are. Range requests are measured in bytes.

## From 0.1 to 0.2

Version 0.2 is a rewrite with a new API. Handlers return a `Resp` and can `fail`, instead of returning a `Result`, and every name is in the `bl` namespace. Replace the old names first, then review the changes in behavior, which the compiler cannot detect.

> Upgrading logs out all users, because the session cookie and the session files have new names.

### Renamed and Removed APIs

| 0.1 | 0.2 |
|---|---|
| `core.middleware.Req`, `core.middleware.Resp` | `bl.Req`, `bl.Resp` |
| `core.errors.ApiFail` | `bl.Fail` |
| `ApiFail.Boom` | `Fail.Internal` |
| `return .Err(ApiFail.NotFound)` | `fail .NotFound` |
| `router_add(move r, "GET", path, x)` | `router.get(path, x)` |
| `router_match` and `dispatch` | `router.resolve(req)?` and a `match` |
| `with_trace(next, req, id)` | `bl.trace(req) { req => ... }` |
| `with_logging` | `bl.access_log`, which writes to `bl.Log` instead of `access.log` |
| `with_secure_headers` | `bl.secure_headers` |
| `with_recover(next, req)` | `bl.recover(try handle(req))` |
| `with_body_limit` | `bl.limit_body(req, max)?` |
| `with_session` | `bl.sessions(req) { req => ... }` |
| `SessionFs` | `bl.Sessions.File` |
| `Sessions.put`, `get`, `delete` | `create` and `save`, `load`, `destroy` |
| `set_session_cookie(resp, id)` | `resp.with_session(session)` |
| `csrf_token_for(id)` | `bl.csrf_token(session)` |
| `require_csrf(next, req)` | `bl.require_csrf(req)?` |
| `serve`, `serve_range` | `bl.serve_file`, for both |
| `core.lifecycle.Server` | `bl.Health` |
| `child_trace`, `record_span` | `span.child(n)`, `span.record(name)` |
| `Policy { max_attempts }` | `bl.RestartPolicy { max_runs }` |
| `Outcome.Stable` | `Outcome.Finished` or `Outcome.RunLimit` |
| `emit_service(ops)` | `bl.tsgen.client(name, ops)` |
| `with_request_id` | removed; `trace` sends `x-trace-id` |
| `recover_as` | removed; use `catch`, as in [Mapping Domain Errors](handlers#mapping-domain-errors) |
| `supervise_pair` | removed; it ran its children sequentially |
| `isolate`, `isolate_all` | removed; they had no timeout and therefore no effect |

### Changes in Routing and Parameters

- A trailing slash is significant. Version 0.1 documented this, but ignored the slash.
- `req.param` and `req.query` return an `Option`, instead of an empty string for a missing value.
- Path and query parameters are percent-decoded.
- A numeric parameter that is not a number returns a `422`. It was parsed as `0` before.

### Changes in Sessions

- The cookie is named `__Host-bl_session` instead of `bl_session`, and session files are named after a hash of the id.
- Sessions expire after 14 days.
- A cookie with an unknown session id is no longer treated as logged in.

### Changes in Static Files

- Unsafe paths return a `404` instead of a `400`.
- A malformed `Range` header is ignored, and a range that starts past the end of the file returns a `416`. Both returned a `400` before.

### Changes in Supervision

- `supervise` takes the job, the restart strategy, the policy and the function to run, in this order.

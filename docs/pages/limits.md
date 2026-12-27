title: Limitations
lead: Known limitations, missing features and performance measurements.

## Production Readiness

- **Blood is pre-alpha.** The compiler and the standard library change without notice. Bloodline is only tested with Blood 0.0.25, on Linux x86-64 and on macOS with Apple silicon.
- **The cryptography is not audited.** CSRF tokens, session file names and ETags use Blood's own implementations.
- **A trap terminates the process.** An out-of-bounds index in one handler stops the server for every client. Run [multiple processes](processes) to isolate traps and restart automatically.

## Missing Features

- **Interrupting a handler**: a [request timeout](workers#request-timeouts) answers the client, but the handler keeps running on its thread. A [deadline](resilience#deadlines) ends its waits for the network. `serve`, `serve_live_on` and `serve_later_on` have no request timeouts.
- **Concurrent handlers by default**: `serve` runs one handler at a time, so a handler that blocks also blocks all other requests. Use [worker threads](workers) for those.
- **Streaming uploads**: a request body is kept in memory until the handler returns. See [the limits of uploads](uploads#limits).
- **WebSockets and streaming**: responses are sent as a whole, except for [server-sent events](live) and [deferred responses](later).
- **HTTP/2 and HTTPS**: the server speaks HTTP/1.1. Use a reverse proxy for both.
- **Configurable limits for `serve`**: its [limits](operations#server-limits) are fixed. `serve_live_on`, `serve_later_on` and `serve_workers_on` accept [`bl.server.Limits`](operations#configurable-limits).
- **Wildcard routes**: a parameter always matches a single segment.
- **Session cleanup**: files of [expired sessions](sessions#expiration) remain on disk until their cookie is used again.

## Performance

These are medians from `blood bench`, which uses an optimized build, on Apple silicon:

| Operation | Median |
|---|---|
| Match a route with two parameters, with seven routes defined | 85 ns |
| Match a route with one parameter, with 100 routes defined | 150 ns |
| Reject a path that matches no route | 60 ns |
| Add secure headers and call `recover` | 55 ns |
| Build a `422` response | 70 ns |
| Run the [recommended stack](layers#recommended-stack) and the router, with the headers of a browser | 530 ns |
| Hash a 4 KB file for its `ETag` | 2.4 µs |

Run `blood bench` in the repository to measure them on your machine. Results vary between runs.

For whole requests, see [the comparison of `serve` and `serve_workers_on`](workers#when-to-use-workers). The [tasks example](tasks), which reads from SQLite, served about 50,000 `GET /tasks` requests per second over 32 persistent connections, with a single row in the table. The 32 client processes ran on the same machine and competed with the server for CPU time.

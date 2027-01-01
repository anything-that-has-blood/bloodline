# Bloodline

[![Checks](https://github.com/anything-that-has-blood/bloodline/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/anything-that-has-blood/bloodline/actions/workflows/check.yml)
[![Tests](https://img.shields.io/endpoint?url=https://anything-that-has-blood.github.io/bloodline/tests.json)](https://github.com/anything-that-has-blood/bloodline/actions/workflows/check.yml)
[![Coverage](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/anything-that-has-blood/bloodline/badges/coverage.json)](https://github.com/gothammm/bloodwork)
[![Blood 0.0.30](https://img.shields.io/badge/Blood-0.0.30-b81937)](https://github.com/anomalyco/blood)

A web framework for [Blood](https://github.com/anomalyco/blood) with typed errors, middleware and background jobs. It generates TypeScript clients, and works with PostgreSQL and SQLite.

```rust
namespace hello

pub layer App: bl.Web needs { bl.Log } {
    fn respond(req: bl.Req) -> bl.Resp {
        bl.access_log(req) { req =>
            bl.recover(try handle(req))
        }
    }
}

priv fn handle(req: bl.Req) -> bl.Resp fails { bl.Fail } {
    let name = req.query("name") ?? "world"
    bl.Resp.text(200, "Hello, ${name}!")
}

pub fn main() needs { std.sys.Host } fails { std.sys.IoError, http.RouteConflict } {
    provide { bl.Log.Stderr, App } {
        bl.server.serve(8080)?
    }
}

test "greets by name" {
    provide { bl.Log.Off, App } {
        let resp = bl.Web.respond(bl.Req.get("/?name=Ada"))
        assert resp.status == 200
        assert resp.body == "Hello, Ada!"
    }
}
```

**[Get started](https://anything-that-has-blood.github.io/bloodline/start)** · [Documentation](https://anything-that-has-blood.github.io/bloodline/) · [Changelog](CHANGELOG.md) · [Roadmap](ROADMAP.md)

## Packages

| Package | Contents |
|---|---|
| [`core`](https://anything-that-has-blood.github.io/bloodline/overview) | requests, responses, routing, layers, sessions and files |
| [`server`](https://anything-that-has-blood.github.io/bloodline/processes) | HTTP, with multiple processes and worker threads |
| [`settings`](https://anything-that-has-blood.github.io/bloodline/settings) | settings from the environment and `.env` files |
| [`db`](https://anything-that-has-blood.github.io/bloodline/database) | deadlines, a circuit breaker and warnings for any `sql.Db` |
| [`orm`](https://anything-that-has-blood.github.io/bloodline/orm) | typed queries, joins, writes and hooks |
| [`migrate`](https://anything-that-has-blood.github.io/bloodline/migrations) | migrations from SQL files |
| [`jobs`](https://anything-that-has-blood.github.io/bloodline/jobs) | background jobs in the database of the app |
| [`auth`](https://anything-that-has-blood.github.io/bloodline/login) | login with Google, GitHub and other OpenID Connect providers |
| [`jwt`](https://anything-that-has-blood.github.io/bloodline/jwt) | JSON Web Tokens of another service |
| [`ratelimit`](https://anything-that-has-blood.github.io/bloodline/ratelimit) | limits on how often a visitor can call a route |
| [`idempotency`](https://anything-that-has-blood.github.io/bloodline/idempotency) | runs a repeated request only once |
| [`bus`](https://anything-that-has-blood.github.io/bloodline/bus) | messages between processes, and live updates |
| [`cache`](https://anything-that-has-blood.github.io/bloodline/cache) | results of slow queries in memory |
| [`metrics`](https://anything-that-has-blood.github.io/bloodline/metrics) | counts and times for Prometheus |
| [`otel`](https://anything-that-has-blood.github.io/bloodline/tracing) | traces, metrics and logs for OpenTelemetry |
| [`profile`](https://anything-that-has-blood.github.io/bloodline/profiling) | flame graphs of single requests |
| [`mcp`](https://anything-that-has-blood.github.io/bloodline/mcp) | tools for AI agents, with the Model Context Protocol |

## Examples

- [JSON API](examples/api): annotated endpoints, typed errors and a TypeScript client
- [Tasks](examples/tasks): SQLite, sessions, CSRF protection and tests for the whole app
- [Login](examples/login): accounts with Google and GitHub login
- [Samples of the documentation](examples/guide)

## Status

Blood is pre-alpha, and so is Bloodline: both change without a compatibility promise. Bloodline is tested on Blood 0.0.30, on Linux x86-64 and macOS with Apple silicon. See [Limitations](https://anything-that-has-blood.github.io/bloodline/limits).

## Development

[Install Blood 0.0.30](https://anything-that-has-blood.github.io/bloodline/start), then run in this folder:

```sh
blood pkg fetch        # download the locked packages
blood test             # run the tests
sh scripts/check.sh    # run the checks of CI
```

[Notes about the code](docs/code/README.md) describe each source file, and how to build the documentation and measure coverage.

## License

[MIT](LICENSE)

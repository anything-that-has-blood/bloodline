title: Tracing
lead: Record requests, their queries and their jobs as traces, and send them to any collector that supports OpenTelemetry.

`bl.tracing` uses Blood's `otel` package. A trace shows the steps of one request on a time axis, also across several services. To see which functions take the time inside a step, use [request profiling](profiling).

Available from version 0.6.0.

## Installation

`bl.tracing` is a separate package, and `otel` is part of Blood:

```text package.blood
Dep {
    name: "bl.tracing"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.6.0"
        path: "packages/tracing"
    }
    caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio]
}
Dep { name: "otel", source: .Blood, caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler] }
```

Add one more entry to the `grants` from [Getting started](start), which lets `bl.tracing` use `otel`:

```text package.blood
Grant { via: ["bl.tracing", "otel"], caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler] }
```

## Quick Start

Wrap your handler in `bl.tracing.requests`, and provide `bl.tracing.Queries` for each request to record its SQL statements:

```blood tracing-app
```

In `main`, create a batch for the finished spans, and run the server in `bl.tracing.with_export`, which sends them from a thread of its own:

```blood tracing-serve
```

To try it, run Jaeger, and open `http://127.0.0.1:16686` after a few requests:

```text
docker run --rm -p 4318:4318 -p 16686:16686 jaegertracing/all-in-one
OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4318 ./app
```

`otel.OtlpHttpConfig.from_env` reads the standard variables of OpenTelemetry, such as `OTEL_EXPORTER_OTLP_ENDPOINT` and `OTEL_EXPORTER_OTLP_HEADERS`.

## Requests

`bl.tracing.requests` replaces the [`trace`](layers#trace) layer. It sets `req.trace_id` for the access log, and returns it in the `x-trace-id` header, so you can look up the trace of a request that a user reports.

The second argument is the pattern of the route, from `ROUTES.pattern(req)`. It names the trace, such as `GET /tasks/{id}`. A trace is marked as failed if the status is `500` or higher.

## Steps

`bl.tracing.step` records a part of your own work. Its first argument is the span that the step belongs to: `req.span()`, or the span of an outer step:

```text
bl.tracing.step(req.span(), "build report") { report =>
    let rows = bl.tracing.step(report, "load rows") { _ => load_rows()? }
    render(rows)
}
```

A step is marked as failed if its body fails. `bl.tracing.root` records work that no request started, such as a recurring job.

## Jobs and Other Services

`bl.tracing.header_of(span)` returns the value of the W3C header `traceparent`. Send it with calls to other services, or store it in a [job](jobs), and continue the trace in the worker with `resume`:

```text
Mail.Welcome { user, trace: bl.tracing.header_of(req.span()) }

.Welcome { user, trace } => bl.tracing.resume(trace, "send welcome mail") { _ => deliver(user)? }
```

If the request was not recorded, the header is empty, and `resume` does not record the job either.

## Options

Set the options in `bl.tracing.Options`, the second argument of `Live`:

| Option | Default | Effect |
|---|---|---|
| `sample` | `1.0` | The share of requests that is recorded. `0.1` records one in ten. |
| `trust_parent` | `false` | Whether to continue the trace that a client names in `traceparent`. |

> Set `trust_parent` only if all clients are services of your own. The header also decides whether a request is recorded, so other clients could make you record all of theirs.

## What Is Recorded

- The method, the path, the route and the status of a request. Query strings, headers and bodies are not recorded.
- The text of a SQL statement, without its parameters. Values that your application writes into the text itself are part of it.
- The name and the time of each step.

## Failures

Tracing never fails a request. If the collector is not available, spans are dropped, and `bl.Log` gets a line about it at most once a minute. The batch holds up to 2,048 spans, and new ones are dropped while it is full. On shutdown, the last spans are sent within 3 seconds.

## Testing

Provide `bl.tracing.Off`, which records nothing. To test the spans themselves, provide `bl.tracing.Live` and read them with `batch.drain_all()`.

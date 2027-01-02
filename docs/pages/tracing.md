title: OpenTelemetry
lead: Send traces, metrics and logs of an application to any collector that supports OpenTelemetry.

`bl.otel` records requests, SQL statements, calls to other services and your own steps as traces, and sends them together with the metrics of [`bl.metrics`](metrics) and the lines of `bl.Log`. It works with the OpenTelemetry Collector, Jaeger, Grafana and other receivers of OTLP over HTTP.

- To see which functions take the time inside a step, use [request profiling](profiling).
- If you only use Prometheus, [`bl.metrics`](metrics) is enough.

Available from version 0.7.0. It replaces `bl.tracing` of version 0.6, see [Upgrading](upgrading#from-0-6-to-0-7).

## Installation

`bl.otel` is a separate package:

```text package.blood
Dep {
    name: "bl.otel"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.24.1"
        path: "packages/otel"
    }
    caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio]
}
```

Add these entries to the `grants` from [Getting started](start). They let it use Blood's `otel` and `otel.http`. If your manifest has a `Dep` for one of these packages, leave out the entry whose `via` ends with it, because Blood refuses both together:

```text package.blood
Grant { source: .Blood, via: ["bl.otel", "otel"], caps: [.Clock, .Env, .Random] }
Grant { source: .Blood, via: ["bl.otel", "otel.http"], caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio] }
Grant { source: .Blood, via: ["bl.otel", "otel.http", "log"], caps: [.Clock, .Env, .Fs, .Stdio] }
```

`bl.otel.run` needs an [implementation of TLS](database#tls-and-cryptography), also if the address of the collector starts with `http://`. Use `tls.Disabled` in this case.

## Quick Start

In `main`, open the telemetry, provide `bl.otel.Live` and `bl.otel.Logs`, and run the server in `bl.otel.run`, which sends the data from a thread of its own:

```blood otel-serve
```

Wrap your handler in `bl.otel.requests`. For each request, provide `bl.otel.Queries`, `bl.otel.Calls` and `bl.Log.For`, or only those that you need:

```blood otel-app
```

To try it, run Grafana with storage for traces, metrics and logs, and open `http://127.0.0.1:3000` after a few requests:

```text
docker run --rm -p 127.0.0.1:3000:3000 -p 127.0.0.1:4318:4318 grafana/otel-lgtm
OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4318 ./app
```

A receiver that only accepts traces, such as Jaeger, also needs `OTEL_METRICS_EXPORTER=none` and `OTEL_LOGS_EXPORTER=none`.

## Configuration

`bl.otel.open(service)` reads the standard environment variables. If no address is set, nothing is sent, so the application also runs without a collector:

| Variable | Effect |
|---|---|
| `OTEL_EXPORTER_OTLP_ENDPOINT` | address of the collector, such as `http://127.0.0.1:4318` |
| `OTEL_EXPORTER_OTLP_HEADERS` | headers for each request, such as `api-key=...` |
| `OTEL_EXPORTER_OTLP_TIMEOUT` | timeout in milliseconds, 10,000 by default |
| `OTEL_TRACES_EXPORTER`, `OTEL_METRICS_EXPORTER`, `OTEL_LOGS_EXPORTER` | `none` turns this kind of data off |
| `OTEL_SERVICE_NAME`, `OTEL_RESOURCE_ATTRIBUTES` | name and attributes of the service |
| `OTEL_TRACES_SAMPLER_ARG` | share of requests that is recorded as traces, such as `0.1` |
| `OTEL_METRIC_EXPORT_INTERVAL` | time between two exports of the metrics in milliseconds, 60,000 by default |
| `OTEL_SDK_DISABLED` | `true` turns everything off |

The variables that start with `OTEL_EXPORTER_OTLP_` also exist for each kind of data, such as `OTEL_EXPORTER_OTLP_TRACES_ENDPOINT`. That one is the complete address, including the path.

The second argument of `open` has the options of your code:

| Option | Default | Effect |
|---|---|---|
| `sample` | `1.0` | share of requests that is recorded as traces, unless the variable is set |
| `trust_parent` | `false` | whether to continue the trace that a client names in `traceparent` |

> Set `trust_parent` only if all clients are services of your own. The header also decides whether a request is recorded, so other clients could make you record all of theirs.

## Requests

`bl.otel.requests` replaces the [`trace`](layers#trace) layer and `bl.metrics.requests`. It sets `req.trace_id` for the access log, and returns it in the `x-trace-id` header, so you can look up the trace of a request that a user reports.

The second argument is the pattern of the route, from `ROUTES.pattern(req)`. It names the trace, such as `GET /tasks/{id}`. A trace is marked as failed if the status is `500` or higher.

## Steps

`bl.otel.step` records a part of your own work. Its first argument is the span that the step belongs to: `req.span()`, or the span of an outer step:

```text
bl.otel.step(req.span(), "build report") { report =>
    let rows = bl.otel.step(report, "load rows") { _ => load_rows()? }
    render(rows)
}
```

A step is marked as failed if its body fails. `bl.otel.root` records work that no request started, such as a recurring job.

## Calls to Other Services

`bl.otel.Calls` wraps the `http.Client` that is provided before it. Each call becomes a step, and carries the W3C header `traceparent`. A service that also uses `bl.otel`, or any other OpenTelemetry library, continues the trace, if it trusts the header.

A call is marked as failed if there is no response, or its status is `400` or higher.

> The header is sent to every address that you call through this client. It contains random ids only. Use a client without `Calls` for services that should not receive it.

## Jobs

`bl.otel.header_of(span)` returns the value of `traceparent`. Store it in a [job](jobs), and continue the trace in the worker with `resume`:

```text
Mail.Welcome { user, trace: bl.otel.header_of(req.span()) }

.Welcome { user, trace } => bl.otel.resume(trace, "send welcome mail") { _ => deliver(user)? }
```

If the request was not recorded, the header is empty, and `resume` does not record the job either.

## Metrics

The [built-in metrics](metrics#built-in-metrics) are sent with their OpenTelemetry names, such as `http.server.request.duration`. Every request is counted, also if it is not recorded as a trace. Create your own metrics in `telemetry.meters.registry`, as described in [Your own metrics](metrics#your-own-metrics).

`bl.metrics.show` still works, so Prometheus can read the same metrics.

## Logs

`bl.otel.Logs` wraps the `bl.Log` that is provided before it. Each line is written there as before, and is also sent with its [level](logging#levels). Provide [`bl.Log.For(req.span())`](logging#trace-ids) for each request, as above, so that its lines are linked to the trace. [Fields](logging#fields) are sent as attributes.

## Worker Threads

All threads can share `bl.otel.Live` and `bl.otel.Logs`. Provide them in `main`, and declare `bl.otel.Tracer`, `bl.metrics.Meter` and `bl.Log` in the `needs` of your [`Worker`](workers) layer.

With [multiple processes](processes), each process sends its own metrics, and has a `service.instance.id` of its own.

## What Is Recorded

- The method, the path, the route and the status of a request. Query strings, headers and bodies are not recorded.
- The text of a SQL statement, without its parameters. Values that your application writes into the text itself are part of it.
- The method, the address and the status of a call, without the query string and without a password in the address.
- The name and the time of each step.
- Log lines as they are, with their fields. Do not log secrets.

## Failures

Telemetry never fails or delays a request. If the collector is not available, the data is dropped, and `bl.Log` gets a line about it at most once a minute. Up to 8,192 spans and 8,192 log lines wait to be sent. If more arrive at once, they are dropped, and also reported.

On shutdown, the rest is sent within 3 seconds. A request to the collector that is already running is finished first, including its retries. If your service manager kills the process early, set `OTEL_EXPORTER_OTLP_TIMEOUT` to a lower value.

## Testing

Provide `bl.otel.Off`, which records nothing. To test the spans themselves, provide `bl.otel.Live` and read them with `telemetry.spans.drain_all()`.

## Limitations

- Metrics and logs are sent as JSON, which the OpenTelemetry protocol allows. A receiver that only accepts Protobuf needs a collector in between. Traces use Protobuf, or JSON if `OTEL_EXPORTER_OTLP_PROTOCOL` is `http/json`.
- gRPC is not supported.

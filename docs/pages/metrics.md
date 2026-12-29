title: Metrics
lead: Count and time requests and queries, and expose them with your own metrics on a page for Prometheus.

`bl.metrics` uses Blood's `metrics` package and the metric names of OpenTelemetry, so existing dashboards for HTTP servers can read them.

To send the metrics to an OpenTelemetry collector instead, use [`bl.otel`](tracing), which includes this package.

Available from version 0.6.0.

## Installation

`bl.metrics` is a separate package. `metrics` is part of Blood, and only needed for metrics of your own:

```text package.blood
Dep {
    name: "bl.metrics"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.17.0"
        path: "packages/metrics"
    }
    caps: [.Clock, .Fs, .Random, .Scheduler, .Stdio]
}
Dep { name: "metrics", source: .Blood }
```

## Quick Start

Wrap your handler in `bl.metrics.requests`, and return `bl.metrics.show` from a route:

```blood metrics-app
```

Create the metrics once in `main`, and provide `bl.metrics.Live`:

```blood metrics-serve
```

`bl.metrics.Queries` wraps the `sql.Db` that is provided before it. Leave it out if your application has no database.

Prometheus sends the token with this configuration:

```text prometheus.yml
scrape_configs:
  - job_name: notes
    authorization:
      credentials: <METRICS_TOKEN>
    static_configs:
      - targets: ["127.0.0.1:8080"]
```

## Built-in Metrics

| Metric | Type | Labels |
|---|---|---|
| `http_server_request_duration_seconds` | histogram | `http_request_method`, `http_route`, `http_response_status_code` |
| `http_server_active_requests` | gauge | none |
| `db_client_operation_duration_seconds` | histogram | `db_operation_name`: the first word of the statement, `BATCH`, `SCRIPT` or `OTHER` |

A histogram also counts, so there is no separate counter for requests. This query returns the requests per second for each route, and the second one the 95th percentile of their duration:

```text
sum by (http_route) (rate(http_server_request_duration_seconds_count[5m]))
histogram_quantile(0.95, sum by (http_route, le) (rate(http_server_request_duration_seconds_bucket[5m])))
```

The duration ends when your handler returns. It does not include the time to send the response, or how long a [live](live) or [deferred](later) response stays open.

## Routes as Labels

The second argument of `requests` is the route. `ROUTES.pattern(req)` returns its pattern, such as `/tasks/{id}`, or an empty string if no route matches.

> Do not pass `req.path`. Every value of a label becomes a time series that is kept until the process ends, so clients could fill the memory by requesting different paths.

## Your Own Metrics

Create them in `meters.registry`, as `notes_added_total` in the [Quick Start](metrics#quick-start). `metrics` has counters, gauges and histograms, each with or without labels. To use them in handlers, put them behind a service of your own, which you can replace in tests.

## Access

`bl.metrics.show` compares the token in constant time, and responds with a `401` if it is wrong. If the token in your settings is empty, it responds with a `404`, so a missing setting does not expose the page.

## Testing

Provide `bl.metrics.Off`, which counts nothing.

## Limitations

- The metrics are in the memory of one process, and start at zero when it restarts, which Prometheus expects. With [multiple processes](processes), each request to the page reaches one of them, so the numbers jump between processes. Use [worker threads](workers) instead, which share one set of metrics.

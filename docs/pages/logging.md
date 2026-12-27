title: Logging
lead: Write log lines with a level, fields and the trace id of the request, as text or JSON.

`bl.Log` is the log of an application. The access log, the server and the packages of Bloodline write to it, and so does your own code. A line has one of five levels, a text, and optionally fields and the request that it belongs to.

Levels are available from version 0.8.0, and fields, formats and `bl.Log.For` from version 0.9.0.

## Quick Start

Declare `bl.Log` in `needs`, and write to it. Provide `bl.Log.For` for each request:

```blood log-app
```

In `main`, provide where the lines go, in which format, and the least level:

```blood log-serve
```

```text
$ LOG_LEVEL=debug ./app
2026-12-27T16:25:30.897968Z DEBUG import started lines=3 trace=22cfe3b66c4e9e1f5dd24aceb1574267
2026-12-27T16:25:30.898007Z WARN import skipped empty lines skipped=1 trace=22cfe3b66c4e9e1f5dd24aceb1574267
2026-12-27T16:25:30.898014Z INFO POST /import -> 200 trace=22cfe3b66c4e9e1f5dd24aceb1574267
```

```text
$ LOG_FORMAT=json LOG_LEVEL=warn ./app
{"time":"2026-12-27T16:25:32.040039Z","level":"WARN","message":"import skipped empty lines","skipped":1,"trace_id":"d4845ad40f722f899ac745b6154e76ba","span_id":"1"}
```

## Levels

| Level | Function | Use |
|---|---|---|
| `Trace` | `bl.Log.write(.Trace, text, [], req.span())` | every step, for a short time |
| `Debug` | `bl.Log.debug(text)` | details that help to find a mistake |
| `Info` | `bl.Log.line(text)` | something that is as expected |
| `Warn` | `bl.Log.warn(text)` | something to look at, although the work was done |
| `Error` | `bl.Log.error(text)` | a failure |

Bloodline itself uses them as follows:

- The [access log](layers#access-log) writes a response with status `500` or higher as `Error`, and every other as `Info`. A `404` or a `401` is a mistake of the client, not of your application.
- Failed logins caused by a provider, data that [`bl.otel`](tracing) could not send, and the [query diagnostics](diagnostics) are `Warn`.

## Trace Ids

`bl.Log.For(span)` wraps the log that is provided before it, and gives each line of a request its trace id. With `req.span()` as argument, it works inside of [`bl.trace`](layers#trace) and of [`bl.otel.requests`](tracing#requests). The code that writes the lines does not change.

- [`bl.otel.Logs`](tracing#logs) sends the trace id with the line, so Grafana and others link it to its trace. This does not depend on the format.
- To find all lines of a request, search for the id that the client received in the header `x-trace-id`.
- Lines that belong to no request, such as `listening on ...`, have no trace id.

In a [step](tracing#steps), use the span of the step instead: `provide { bl.Log.For(step) } { ... }`.

## Fields

The second argument of each function is a list of fields. Use them for the values that you search for, and keep the text the same, so that equal events can be counted:

```text
bl.Log.warn("payment refused", [.Uint("user", user.id), .Str("reason", reason)])
```

The kinds are those of `std.log.Field`: `.Str`, `.Int`, `.Uint`, `.Float` and `.Bool`. In text, a `.Str` is in quotes. `bl.otel.Logs` sends fields as attributes, so you can filter by them.

## Formats

| Layer | Format |
|---|---|
| `bl.Log.Stderr`, `bl.Log.File` | text, fields and trace id, with the level in front unless it is `Info` |
| `bl.Log.StderrAs(format)`, `bl.Log.FileAs(format)` | `format`, a `bl.LogFormat` |

`bl.LogFormat.Template(text)` replaces these names in `text`:

| Name | Value |
|---|---|
| `{time}` | the time in UTC |
| `{level}` | `DEBUG`, `INFO`, `WARN` and so on |
| `{message}` | the text |
| `{fields}` | the fields, such as `user=42 reason="limit"` |
| `{trace}`, `{span}` | the ids of the request |

A word whose names are all empty is left out, so `trace={trace}` does not appear outside of a request. A name that does not exist stays as it is.

`bl.LogFormat.Json` writes one object per line, for programs that collect logs. Fields are members of the object. A field named `time`, `level`, `message`, `trace_id` or `span_id` gets a `_` at the end, because the object already has a member with that name.

## Choosing the Least Level

`bl.Log.AtLeast(level)` wraps the log that is provided before it, and drops everything below `level`. `bl.Log.level(name)` reads a level from a setting, and returns `None` for an unknown name. With `warn`, the access log only contains failures.

Without `AtLeast`, every line is written, including `Debug`.

## Destinations

- `bl.Log.Stderr` and `bl.Log.StderrAs` write to standard error, where your service manager can collect it.
- `bl.Log.File` and `bl.Log.FileAs` append to `bloodline.log` in the working directory.
- `bl.Log.Off` discards everything.
- [`bl.otel.Logs`](tracing#logs) also sends the lines to a collector, with their level, fields and trace.

For another destination, implement the only function of the service, `write`:

```text
pub layer Mine: bl.Log needs { std.sys.Stdio } {
    fn write(level: std.log.Level, text: str, fields: [std.log.Field], at: bl.Span) { ... }
}
```

The order in `provide` matters. `AtLeast` applies to all destinations that come before it:

```text
provide { bl.Log.Stderr, bl.otel.Logs(telemetry), bl.Log.AtLeast(.Info), App } { ... }
```

## Packages That Use std.Log

Blood has a log service of its own, `std.Log`, which discards everything by default. [`bl.db.Watch`](diagnostics) and packages that do not know Bloodline write to it. `bl.Log.For` passes these lines on to `bl.Log` as well:

```text
WARN bl.db: slow statement request="GET /notes" elapsed_ms=302 sql="SELECT id, body FROM notes ORDER BY id LIMIT 50" trace=22cfe3b66c4e9e1f5dd24aceb1574267
```

Outside of a request, provide `bl.Log.Standard` after the layers of `bl.Log`. Spans of `std.Log` are not passed on.

## Worker Threads

All [worker threads](workers) can share one log. Provide it in `main`, and declare `bl.Log` in the `needs` of your `Worker` layer. Provide `bl.Log.For` in `respond`.

## Behavior

- Each call writes exactly one line. Line breaks are replaced with spaces, so that user input cannot forge log entries.
- If writing fails, the request continues without an error.
- Lines are written as they are. Do not log secrets, tokens or passwords.

## Testing

Provide `bl.Log.File` with a disk in memory, and read the file:

```blood log-test
```

To discard the lines, provide `bl.Log.Off`.
